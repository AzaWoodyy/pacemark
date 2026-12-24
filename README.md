# Jauge

A small black notch on the right edge of the Mac's screen. Hover it and it unfolds into the limits
of your AI subscriptions: how much is used, and whether the pace holds until the reset.

- **Claude** (session, week, Fable), **Antigravity** (session, week) and **Codex**. A provider that
  is missing or signed out is not shown.
- The bar is what you used. The tick is where an even pace would be right now. White is fine, orange
  runs dry before the reset, red runs dry well before it.
- Unused limit resets are shown with their deadline, orange in the last day, and can be used from the
  notch. Codex: Jauge asks "Oui / Non", then has `codex` use one; a retry never uses a second one.
  Claude: the only official way is the `/limit-reset` dialog of Claude Code, so Jauge opens it in the
  Terminal and it asks there.
- Claude's resets are read from the HTTP cache of Claude Desktop, which holds the answer of its own
  Settings > Usage page. Without Claude Desktop they are not shown; when they are old, the footer says so.
- Numbers come from each provider's own command-line tool (`claude`, `agy`, `codex`), which use their
  own login. Jauge reads no token and spends no quota. It asks every 5 minutes, and when you open it.

## Build

```sh
./build.sh && open build/Jauge.app   # needs Blood 0.0.22 and Xcode
blood check && blood test
```

`blood build jauge.shots.main -o shots && ./shots DIR` renders the animation frame by frame.

## Files

| File | Role |
|---|---|
| `pace.blood` | Pace of a limit and its wording |
| `usage.blood` | Reads what each tool prints |
| `fetch.blood` | Runs the tools (`jauge --fetch claude`) |
| `desktop.blood` | Claude's unused resets, from Claude Desktop's cache |
| `limit-reset.command` | Opens Claude Code's reset dialog |
| `notch.blood` | State, shape, motion, drawing |
| `edge.blood`, `native/edge.m` | Screen edge, hover, background runs |
| `main.blood` | Program entry and event handling |

## Credits

Motion and Claude Desktop cache reading after [CodeNotch](https://github.com/vinzdg/codenotch), provider marks and pace formula after
[CodexBar](https://github.com/steipete/CodexBar). See `LICENSES.md`.
