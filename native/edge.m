// What Blood's window layer does not cover: keeping the panel on the right edge of the main screen,
// letting clicks through while the notch is closed, and waking the app on hover without polling.
//
// Closed, the panel ignores the mouse and a small sensor window the size of the visible notch
// watches for the pointer. Open, the panel takes the mouse and a timer watches for the pointer
// leaving the unfolded body. Every event is one byte in a pipe the app's event loop waits on.
// `edge.blood` says what each exported function does.
//
// While a video plays in full screen, the panel fades out and the sensor goes away.
#import <AppKit/AppKit.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <QuartzCore/CAMetalLayer.h>
#import <ServiceManagement/ServiceManagement.h>
#include <fcntl.h>
#include <unistd.h>

enum { EDGE_ENTER = 1, EDGE_LEAVE = 2, EDGE_BACK = 3, EDGE_DATA = 16, EDGE_SLOTS = 8 };

static int g_pipe[2] = { -1, -1 };
static NSPanel *g_sensor;
// Invisible, and on every space but the full-screen ones: not being on the current space tells one.
static NSPanel *g_desk;
static __weak NSWindow *g_panel;
static NSTimer *g_watch;
static NSSize g_size, g_rest, g_body;
static NSData *g_data[EDGE_SLOTS];
static bool g_busy[EDGE_SLOTS];
static bool g_hidden;

static void post(uint8_t event) {
    if (g_pipe[1] >= 0) (void)!write(g_pipe[1], &event, 1);
}

static NSScreen *main_screen(void) { return NSScreen.screens.firstObject; }

static NSRect on_edge(NSSize size) {
    NSRect s = main_screen().frame;
    return NSMakeRect(NSMaxX(s) - size.width, NSMidY(s) - size.height / 2, size.width, size.height);
}

static void place(void) {
    if (!main_screen()) return;
    [g_panel setFrame:on_edge(g_size) display:YES];
    [g_sensor setFrame:on_edge(g_rest) display:YES];
}

static void open_body(void);

@interface EdgeSensor : NSView
@end
@implementation EdgeSensor
- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    for (NSTrackingArea *a in self.trackingAreas.copy) [self removeTrackingArea:a];
    [self addTrackingArea:[[NSTrackingArea alloc]
        initWithRect:NSZeroRect
             options:NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways | NSTrackingInVisibleRect
               owner:self userInfo:nil]];
}
- (void)mouseEntered:(NSEvent *)event { (void)event; open_body(); }
@end

static void close_body(void) {
    [g_watch invalidate];
    g_watch = nil;
    g_panel.ignoresMouseEvents = YES;
    [g_sensor orderFrontRegardless];
    post(EDGE_LEAVE);
}

static void open_body(void) {
    if (g_watch || !g_panel) return;
    g_panel.ignoresMouseEvents = NO;
    [g_sensor orderOut:nil];
    __block int outside = 0;
    g_watch = [NSTimer scheduledTimerWithTimeInterval:0.05 repeats:YES block:^(NSTimer *t) {
        (void)t;
        // A little slack around the body, then a short grace, so brushing the border keeps it open.
        NSRect zone = NSInsetRect(on_edge(g_body), -10, -10);
        outside = NSPointInRect(NSEvent.mouseLocation, zone) ? 0 : outside + 1;
        if (outside >= 4) close_body();
    }];
    post(EDGE_ENTER);
}

// Whether an app that keeps the display awake, as players do until the pause, fills the main screen.
static bool video_fills_screen(void) {
    CFDictionaryRef by_pid = NULL;
    if (IOPMCopyAssertionsByProcess(&by_pid) != kIOReturnSuccess) return false;
    NSDictionary<NSNumber *, NSArray<NSDictionary *> *> *held = CFBridgingRelease(by_pid);
    NSMutableSet<NSNumber *> *players = [NSMutableSet new];
    for (NSNumber *pid in held) {
        for (NSDictionary *a in held[pid]) {
            NSString *type = a[(__bridge NSString *)kIOPMAssertionTypeKey];
            if ([type isEqual:(__bridge NSString *)kIOPMAssertionTypePreventUserIdleDisplaySleep]
                || [type isEqual:(__bridge NSString *)kIOPMAssertionTypeNoDisplaySleep]) [players addObject:pid];
        }
    }
    if (!players.count) return false;
    NSSize screen = main_screen().frame.size;
    for (NSDictionary *w in CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID))) {
        if (![players containsObject:w[(__bridge NSString *)kCGWindowOwnerPID]]) continue;
        CGRect r;
        // Beside a camera housing, a full-screen window starts below it.
        if (CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(__bridge NSString *)kCGWindowBounds], &r)
            && r.size.width >= screen.width && r.size.height >= screen.height - main_screen().safeAreaInsets.top - 1) return true;
    }
    return false;
}

static void set_hidden(bool hidden) {
    if (g_hidden == hidden) return;
    g_hidden = hidden;
    if (hidden && g_watch) close_body();
    // Not by collectionBehavior: macOS reads it once, a window already shown stays on its spaces.
    g_panel.animator.alphaValue = hidden ? 0 : 1;
    if (hidden) {
        [g_sensor orderOut:nil];
    } else {
        [g_sensor orderFrontRegardless];
        post(EDGE_BACK);
    }
}

// Runs when the space changes, then every two seconds in full screen only: nothing tells when a video
// starts. The notch waits for a few seconds without one, so that a pause to seek does not bring it back.
static void look_for_video(bool arrived) {
    static NSTimer *again;
    static int without;
    if (!g_panel) return;
    @autoreleasepool {
        bool full = !g_desk.onActiveSpace;
        if (full && video_fills_screen()) {
            without = 0;
            set_hidden(true);
        } else if (arrived || !full || ++without >= 3) {
            set_hidden(false);
        }
        if (full == (again != nil)) return;
        [again invalidate];
        again = full ? [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *t) { (void)t; look_for_video(false); }] : nil;
        again.tolerance = 0.5;
    }
}

int32_t pacemark_edge_away(void) {
    if (g_hidden || CGDisplayIsAsleep(CGMainDisplayID())) return 1;
    @autoreleasepool {
        NSDictionary *session = CFBridgingRelease(CGSessionCopyCurrentDictionary());
        // The second key is not documented; without it, a locked session counts as seen.
        return ![session[(__bridge NSString *)kCGSessionOnConsoleKey] boolValue]
            || [session[@"CGSSessionScreenIsLocked"] boolValue];
    }
}

int32_t pacemark_edge_events(void) {
    if (pipe(g_pipe) != 0) return -1;
    for (int i = 0; i < 2; i++) {
        fcntl(g_pipe[i], F_SETFL, O_NONBLOCK);
        fcntl(g_pipe[i], F_SETFD, FD_CLOEXEC);
    }
    // Each may come while the session is still locked: the app asks `away` before it reads.
    void (^back)(NSNotification *) = ^(NSNotification *n) { (void)n; post(EDGE_BACK); };
    for (NSString *name in @[ NSWorkspaceScreensDidWakeNotification, NSWorkspaceSessionDidBecomeActiveNotification ])
        [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:back];
    [NSDistributedNotificationCenter.defaultCenter addObserverForName:@"com.apple.screenIsUnlocked" object:nil
                                                                queue:NSOperationQueue.mainQueue usingBlock:back];
    // The window layer gives every app a main menu. This one never shows it, and AppKit would draw an
    // icon for each of its items: 1.4 MB. This runs before the app launches.
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationWillFinishLaunchingNotification
                                                    object:nil queue:nil
                                                usingBlock:^(NSNotification *n) { (void)n; NSApp.mainMenu = nil; }];
    return g_pipe[0];
}

int32_t pacemark_edge_next(void) {
    uint8_t event = 0;
    return read(g_pipe[0], &event, 1) == 1 ? event : 0;
}

// Bottom-left corner of a `w` by `h` panel centred on the right edge.
double pacemark_edge_x(double w) { return NSMaxX(main_screen().frame) - w; }
double pacemark_edge_y(double h) { return NSMidY(main_screen().frame) - h / 2; }

int32_t pacemark_edge_french(void) { return [NSLocale.preferredLanguages.firstObject hasPrefix:@"fr"]; }

int32_t pacemark_edge_at_login(int32_t on) {
    SMAppService *app = SMAppService.mainAppService;
    if (on) return app.status == SMAppServiceStatusEnabled || [app registerAndReturnError:nil];
    return app.status != SMAppServiceStatusEnabled || [app unregisterAndReturnError:nil];
}

int32_t pacemark_edge_still(void) { return NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion; }

static NSPanel *clear_panel(NSRect frame) {
    NSPanel *p = [[NSPanel alloc] initWithContentRect:frame
                                            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                              backing:NSBackingStoreBuffered
                                                defer:NO];
    p.releasedWhenClosed = NO;
    p.opaque = NO;
    p.hasShadow = NO;
    return p;
}

int32_t pacemark_edge_attach(double w, double h, double rest_w, double rest_h) {
    for (NSWindow *win in NSApp.windows) {
        if ([win isKindOfClass:NSPanel.class] && win.visible) g_panel = win;
    }
    if (!g_panel) return 0;
    g_size = NSMakeSize(w, h);
    g_rest = NSMakeSize(rest_w, rest_h);
    g_body = g_rest;
    g_panel.ignoresMouseEvents = YES;

    g_sensor = clear_panel(on_edge(g_rest));
    // The window server skips fully transparent windows; this sits behind the black notch anyway.
    g_sensor.backgroundColor = [NSColor colorWithWhite:0 alpha:0.02];
    g_sensor.level = g_panel.level;
    g_sensor.collectionBehavior = g_panel.collectionBehavior;
    g_sensor.contentView = [EdgeSensor new];
    place();
    [g_sensor orderFrontRegardless];
    // A tracking area only reports crossings: a pointer already resting on the notch enters nothing.
    if (NSPointInRect(NSEvent.mouseLocation, g_sensor.frame)) open_body();
    g_desk = clear_panel(NSMakeRect(0, 0, 1, 1));
    g_desk.alphaValue = 0;
    g_desk.ignoresMouseEvents = YES;
    g_desk.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenNone
        | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
    [g_desk orderFrontRegardless];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserverForName:NSWorkspaceActiveSpaceDidChangeNotification
                                                                object:nil queue:NSOperationQueue.mainQueue
                                                            usingBlock:^(NSNotification *n) { (void)n; look_for_video(true); }];
    // The window server takes a moment to place g_desk, which until then seems to be on every space.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ look_for_video(true); });
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidChangeScreenParametersNotification
                                                    object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *n) { (void)n; place(); }];
    return 1;
}

static CAMetalLayer *metal_layer(NSView *view) {
    if ([view.layer isKindOfClass:CAMetalLayer.class]) return (CAMetalLayer *)view.layer;
    for (NSView *v in view.subviews) {
        CAMetalLayer *found = metal_layer(v);
        if (found) return found;
    }
    return nil;
}

// Drawing takes three buffers the size of the panel, and the layer keeps them for good. Once the
// closed notch has been still for a while, this drops all but the one on screen: a size that changes
// and comes back empties the layer's pool. The next frame makes new ones.
static void trim_when_still(void) {
    static uint64_t latest;
    uint64_t mine = ++latest;
    if (g_watch) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        CAMetalLayer *layer = metal_layer(g_panel.contentView);
        if (mine != latest || g_watch || !layer) return;
        CGSize size = layer.drawableSize;
        layer.drawableSize = CGSizeMake(size.width, size.height + 1);
        layer.drawableSize = size;
    });
}

void pacemark_edge_fit(double body_w, double body_h, double rest_h) {
    g_body = NSMakeSize(body_w, body_h);
    trim_when_still();
    if (!g_sensor || g_rest.height == rest_h) return;
    g_rest.height = rest_h;
    [g_sensor setFrame:on_edge(g_rest) display:YES];
}

// Runs this program in the background with the space-separated `args`; one run per slot at a time.
// Returns 1 when it started.
int32_t pacemark_edge_run(uint64_t slot, const uint8_t *args, size_t len) {
    if (slot >= EDGE_SLOTS || g_busy[slot]) return 0;
    // The app's loop has no autorelease pool of its own, and a finished `NSTask` can keep its pipe:
    // without the pool and the close, each run would leave one descriptor open for good.
    @autoreleasepool {
        NSString *line = [[NSString alloc] initWithBytes:args length:len encoding:NSUTF8StringEncoding];
        NSTask *task = [NSTask new];
        task.executableURL = NSBundle.mainBundle.executableURL;
        task.arguments = [line componentsSeparatedByString:@" "];
        task.standardInput = NSFileHandle.fileHandleWithNullDevice;
        task.standardError = NSFileHandle.fileHandleWithNullDevice;
        NSPipe *out = [NSPipe pipe];
        task.standardOutput = out;
        if (![task launchAndReturnError:nil]) return 0;
        g_busy[slot] = true;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            NSData *data;
            @autoreleasepool {
                data = [out.fileHandleForReading readDataToEndOfFile];
                [out.fileHandleForReading closeFile];
                [task waitUntilExit];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                g_data[slot] = data;
                g_busy[slot] = false;
                post((uint8_t)(EDGE_DATA + slot));
            });
        });
        return 1;
    }
}

int32_t pacemark_edge_open(const uint8_t *link, size_t len) {
    NSURL *url = [NSURL URLWithString:[[NSString alloc] initWithBytes:link length:len encoding:NSUTF8StringEncoding]];
    return url && [NSWorkspace.sharedWorkspace openURL:url];
}

// Copies what the last run of `slot` printed into `into` and returns its length.
uint64_t pacemark_edge_take(uint64_t slot, uint8_t *into, size_t cap) {
    if (slot >= EDGE_SLOTS || !g_data[slot]) return 0;
    size_t n = MIN(g_data[slot].length, cap);
    memcpy(into, g_data[slot].bytes, n);
    g_data[slot] = nil;
    return n;
}
