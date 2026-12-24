# Jauge

A small black notch on the right edge of the Mac's screen. Hover it and it unfolds into the limits
of your AI subscriptions: how much is used, and whether the pace holds until the reset.

![The open notch](docs/open.png)

- **Claude** (session, week, Fable), **Antigravity** (session, week) and **Codex**. A provider that
  is missing or signed out is not shown.
- The bar is what you used. The tick is where an even pace would be right now. White is fine, orange
  runs dry before the reset, red runs dry well before it.
- Unused limit resets are shown with their deadline, orange in the last day, and can be used from the
  notch, always after a confirmation.
- English, or French on a French Mac.

## Install

Needs an Apple silicon Mac on macOS 15 or later, Xcode, [Blood](https://github.com/anomalyco/blood)
0.0.22, and the tools of the providers you use, signed in: `claude`, `agy`, `codex`.

```sh
./install.sh            # builds, copies to Applications, opens now and with each session
./install.sh --remove   # undoes it
```

## Privacy

Jauge sends nothing anywhere by itself, reads no token, and spends no quota.

- Limits come from each provider's own command-line tool, which uses its own login. Jauge asks every
  5 minutes, and when you open it.
- Claude's unused resets come from the HTTP cache of Claude Desktop, which holds the answer behind its
  own Settings > Usage page. Only that entry is read, for the account in `~/.claude.json`. Without
  Claude Desktop they are not shown; when they are old, the footer says so.

## Using a reset

- **Codex**: Jauge asks "Yes / No", then has `codex` use one. A retry never uses a second one.
- **Claude**: the only official way is the `/limit-reset` dialog of Claude Code. Jauge opens it in the
  Terminal, and it asks there.

## Develop

```sh
blood check && blood test
./build.sh && open build/Jauge.app
blood build jauge.shots.main -o shots && ./shots DIR   # the animation, frame by frame
```

## Files

| File | Role |
|---|---|
| `pace.blood` | Pace of a limit and its wording |
| `usage.blood` | Reads what each tool prints |
| `fetch.blood` | Runs the tools (`jauge --fetch claude`) |
| `desktop.blood` | Claude's unused resets, from Claude Desktop's cache |
| `limit-reset.command` | Opens Claude Code's reset dialog |
| `lang.blood` | English and French |
| `notch.blood` | State, shape, motion, drawing |
| `edge.blood`, `native/edge.m` | Screen edge, hover, background runs |
| `main.blood` | Program entry and event handling |

## Credits

Motion and Claude Desktop cache reading after [CodeNotch](https://github.com/vinzdg/codenotch), provider marks and pace formula after
[CodexBar](https://github.com/steipete/CodexBar). See `LICENSES.md`.

MIT. Not affiliated with Anthropic, Google or OpenAI; their marks belong to them.
