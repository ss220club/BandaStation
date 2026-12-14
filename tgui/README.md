# tgui

## Introduction

tgui is a robust user interface framework of /tg/station.

tgui is very different from most UIs you will encounter in BYOND programming. It
is heavily reliant on Javascript and web technologies as opposed to DM. If you
are familiar with NanoUI (a library which can be found on almost every other
SS13 codebase), tgui should be fairly easy to pick up.

## Learn tgui

People come to tgui from different backgrounds and with different learning
styles. Whether you prefer a more theoretical or a practical approach, we hope
you’ll find this section helpful.

### Practical Tutorial

If you are completely new to frontend and prefer to **learn by doing**, start
with our [practical tutorial](docs/tutorial-and-examples.md).

### Guides

This project uses React. Take your time to read the guide:

- [React guide](https://react.dev/learn)

If you were already familiar with an older, Ractive-based tgui and want to
translate concepts between old and new tgui, read this
[interface conversion guide](docs/converting-old-tgui-interfaces.md).

### Other Documentation

- [Component Reference](https://tgstation.github.io/tgui-core/?path=/docs/components-animatednumber--docs) - UI building blocks
- [Tgui Core](https://github.com/tgstation/tgui-core) - The component library for tgui.
- [Using TGUI and Byond API for custom HTML popups](docs/tgui-for-custom-html-popups.md)
- [Chat Embedded Components](docs/chat-embedded-components.md)
- [Writing Tests](docs/writing-tests.md)
- [Browser Preview and Development Workflow](docs/preview.md) - Develop full
  interfaces with fixture data without joining a game.

## Pre-requisites

The [build scripts](../tools/build/README.md) set up Bun and install dependencies.
For direct commands, use the Bun version from [dependencies.sh](../dependencies.sh).

## Usage

From the repository root, pass the target to `tools/build/build.bat` on Windows
or `tools/build/build.sh` on Linux. For interactive Windows sessions, the
`bin/tgui-build.cmd`, `bin/tgui-preview.cmd` and `bin/tgui-dev.cmd` shortcuts
keep the window open on errors.

| Target | What it does |
| --- | --- |
| `tgui` | Build production bundles with Rspack. |
| `tgui-lint` | Run Biome lint and the TypeScript compiler without applying fixes. |
| `tgui-tsc` | Run TypeScript checks alone. |
| `tgui-test` | Run the [Bun tests](docs/writing-tests.md). |
| `tgui-preview` | Build tgfont and serve [browser previews](docs/preview.md) with fixture data. |
| `tgui-dev` | Watch for changes and update the BYOND cache. Use `--reload` for one refresh or `--debug` for logging. |
| `tgui-analyze` | Run the bundle analyzer. |
| `tgui-clean` | Remove bundles, temporary files, generated fonts and installed dependencies in both workspaces. |

With dependencies installed, run `bun tgui:build`, `bun tgui:tsc`, `bun tgui:test`,
`bun tgui:preview`, `bun tgui:dev` and `bun tgui:analyze` from [tgui/](package.json).
Direct preview requires a built tgfont. Run `bun tgfont:build` from
[tgui/packages/tgfont/](packages/tgfont/package.json) and `bun tgui:lint` from
the [repository root](../package.json). The latter runs only Biome.

## Important Memo

Before submitting a TGUI PR, run the production build, lint, type checks and tests
from the repository root. Choose the command for your platform.

```powershell
tools/build/build.bat tgui tgui-lint tgui-test
```

```sh
tools/build/build.sh tgui tgui-lint tgui-test
```

See the [agent verification guide](../.AGENTS/VERIFICATION.md) for additional
checks by change type.

## Troubleshooting

**Development server isn't attaching to the game**

Make sure that you have a tgui window open before you run the dev server. Then,
once it's running, you may need to press F5 to refresh the page.

**Development server is crashing**

Make sure path to your working directory does not contain spaces, special
unicode characters, exclamation marks or any other special symbols. If so, move
codebase to a location which does not contain these characters.

**Development server doesn't find my BYOND cache!**

This happens if your Documents folder in Windows has a custom location, for
example in `E:\Libraries\Documents`. Development server tries its best to find
this non-standard location (searches for a Windows Registry key), but it can
fail. You have to run the dev server with an additional environmental variable,
with a full path to BYOND cache.

```
BYOND_CACHE="E:/Libraries/Documents/BYOND/cache"
```

## Dev Server Tools

When developing with `tgui-dev-server`, you will have access to certain
development only features.

**Debug Logs.** When running the server via `bin/tgui-dev.cmd --debug`, it will
print debug logs and time spent on rendering. Use this information to optimize
your code, and try to keep re-renders below 16ms.

**Kitchen Sink.** Press `F12` or click the green bug to open the KitchenSink
interface. This interface is a playground to test various tgui components.

**Layout Debugger.** Press `F11` to toggle the _layout debugger_. It will show
outlines of all tgui elements, which makes it easy to understand how everything
comes together, and can reveal certain layout bugs which are not normally
visible.

## Browser Developer Tools

WebView2 is chromium based, so you can access the dev tools much easier than its
predecessor. Simply go to debug tab in your stat panel and click "Allow Browser
Inspection". You can then f12 to open the standard chrome dev tools.

## Project Structure

- `/packages` - Each folder here represents a self-contained Bun module.
- `/packages/common` - Helper functions that are used throughout all packages.
- `/packages/tgui/index.tsx` - Application entry point.
- `/packages/tgui/interfaces` - Actual in-game interfaces.
- `/packages/tgui/layouts` - Root level UI components, that affect the final
  look and feel of the browser window. These hold various window elements, like
  the titlebar and resize handlers, and control the UI theme.
- `/packages/tgui/routes.tsx` - This is where tgui decides which interface to
  pull and render.
- `/packages/tgui/styles/main.scss` - CSS entry point.
- `/packages/tgui/styles/base.scss` - Sass helpers for `em()` and `rem()`.
- `/packages/tgui/styles/functions.scss` - Viewport scaling via `vp()`.
- `tgui-core/styles/all-atomic.scss` - Reusable CSS classes imported by `main.scss`.
- `/packages/tgui/styles/interfaces` - Custom stylesheets for your interfaces.
  Add stylesheets here if you really need a fine control over your UI styles.
- `/packages/tgui/styles/layouts` - Layout-related styles.
- `/packages/tgui/styles/themes` - Contains themes that you can use in tgui.
  Import the theme directly or via a shared stylesheet in `/packages/tgui/index.tsx`.

## License

Source code is covered by /tg/station's parent license - **AGPL-3.0** (see the
main [README](../README.md)), unless otherwise indicated.

Some files are annotated with a copyright header, which explicitly states the
copyright holder and license of the file. Most of the core tgui source code is
available under the **MIT** license.

The Authors retain all copyright to their respective work here submitted.
