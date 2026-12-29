<img src="assets/icon.svg" width="96" alt="">

# Pacemark

A small black notch on the right edge of the Mac's screen. Hover it and it unfolds into the limits
of your AI subscriptions: how much is used, and whether the pace holds until the reset.

![The open notch](docs/open.png)

- **Claude** (session, week, Fable), **Antigravity** (session, week), **Codex** and **Vercel**
  (Token Pass 5-hour session and monthly allowance). A provider that is missing or signed out is not
  shown.
- The bar is what you used. The tick is where an even pace would be right now. White is fine, orange
  runs dry before the reset, red runs dry well before it.
- Unused limit resets are shown with their deadline, orange in the last day, and can be used from the
  notch, always after a confirmation.
- It leaves the screen to a video in full screen, and comes back a few seconds after the pause.
- English, or French on a French Mac.

## Install

Needs an Apple silicon Mac on macOS 15 or later, and the tools or keys of the providers you use:
`claude`, `agy`, `codex` (signed in), or a Vercel AI Gateway key for Token Pass. CLI tools are
looked up in `~/.local/bin`, `/opt/homebrew/bin` and `/usr/local/bin`. One installed elsewhere
(nvm, bun, volta) stays hidden until you link it: `ln -s "$(which claude)" ~/.local/bin/`.

For Vercel Token Pass, Pacemark looks for an AI Gateway API key in the macOS Keychain
(`Vercel AI Gateway` / `vercel-ai-gateway`, written by `vercel token-pass`), then in
`~/.config/opencode/opencode.json` (or `$XDG_CONFIG_HOME/opencode/opencode.json`), then in
`AI_GATEWAY_API_KEY`. Apps opened from Finder or `--at-login on` do not inherit shell exports from
`~/.zshrc`, so use the Keychain or OpenCode config (or `launchctl setenv AI_GATEWAY_API_KEY ...`).
On Token Pass Plus ($20/month), the API does not expose the monthly grant, so Pacemark assumes $20
(a prorated first or upgrade period reads high until the next billing cycle).

```sh
curl -fL https://github.com/AzaWoodyy/pacemark/releases/latest/download/Pacemark.zip -o /tmp/Pacemark.zip
ditto -xk /tmp/Pacemark.zip /Applications
/Applications/Pacemark.app/Contents/MacOS/pacemark --at-login on   # optional: opens with each session
open /Applications/Pacemark.app
```

The app is not notarised: downloaded with a browser instead, macOS blocks it until you allow it in
System Settings > Privacy & Security.

To build it yourself, with the Xcode Command Line Tools and [Blood](https://github.com/anomalyco/blood) 0.0.25:

```sh
./install.sh            # builds, copies to Applications, opens now and with each session
./install.sh --remove   # removes it, however it was installed
```

## Privacy

Pacemark spends no quota.

- The last reading of each provider stays in `~/Library/Application Support/Pacemark`. When a limit
  falls before its end, its pace counts only what is used after the fall.
- For Claude, Antigravity and Codex, Pacemark reads no token and sends nothing by itself: limits
  come from each provider's own command-line tool, which uses its own login.
- For Vercel Token Pass, when an AI Gateway API key is found (Keychain, OpenCode config, or
  `AI_GATEWAY_API_KEY`), Pacemark calls `GET https://ai-gateway.vercel.sh/v1/credits` with `curl`,
  passing the `Authorization` header over stdin so the key never appears in process arguments.
  Without a key, no request is sent and Vercel stays hidden.
- Pacemark asks when you open it and every 5 minutes, less often while the numbers do not move
  (15 minutes) or the provider is absent (1 hour), and not at all while the screen sleeps, is locked
  or plays a video in full screen.
- Claude's unused resets come from the HTTP cache of Claude Desktop, which holds the answer behind its
  own Settings > Usage page. Only that entry is read, for the account in `~/.claude.json`; the others
  are only looked at for their address. Without Claude Desktop they are not shown; when they are old, the footer says so.

## Using a reset

- **Codex**: Pacemark asks "Yes / No", then has `codex` use one. A retry never uses a second one.
- **Claude**: Pacemark opens the Settings > Usage page of Claude Desktop. The reset button is there, and
  Claude asks before it uses one.

## Develop

```sh
blood check && blood test
./build.sh && open build/Pacemark.app
blood build pacemark.shots.main -o build/shots && build/shots DIR   # the animation, frame by frame
```

## Files

| File | Role |
|---|---|
| `pace.blood` | Pace of a limit and its wording |
| `usage.blood` | Reads what each tool prints |
| `fetch.blood` | Runs the tools (`pacemark --fetch claude`) |
| `desktop.blood` | Claude's unused resets, from Claude Desktop's cache |
| `lang.blood` | English and French |
| `notch.blood` | State, shape, motion, drawing |
| `edge.blood`, `native/edge.m` | Screen edge, hover, background runs |
| `main.blood` | Program entry and event handling |

## Credits

Motion and Claude Desktop cache reading after [CodeNotch](https://github.com/vinzdg/codenotch), provider marks and pace formula after
[CodexBar](https://github.com/steipete/CodexBar). See `LICENSES.md`.

MIT. Not affiliated with Anthropic, Google, OpenAI or Vercel; their marks belong to them.
