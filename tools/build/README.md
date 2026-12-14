# BandaStation build script

Run the entry point from the repository root. The default `build` target compiles DM, TGUI and tgfont. See [build.ts](build.ts) for the dependencies of each target and the [verification guide](../../.AGENTS/VERIFICATION.md) for agent checks.

| Task | Windows | Linux |
| --- | --- | --- |
| Build the game | `tools/build/build.bat build` | `tools/build/build.sh build` |
| List targets | `tools/build/build.bat --help` | `tools/build/build.sh --help` |
| Build and check TGUI | `tools/build/build.bat tgui tgui-lint tgui-test` | `tools/build/build.sh tgui tgui-lint tgui-test` |
| Run DM tests | `tools/build/build.bat dm-test` | `tools/build/build.sh dm-test` |

In VS Code, use `Ctrl+Shift+B` to build or `F5` to launch a debug configuration. On Windows, double-clicking [BUILD.cmd](../../BUILD.cmd) keeps the window open on errors. For automation, use the commands in the table so the process returns its exit code without waiting for a user. This version of Juke exits with code 1 after listing targets with `--help`.

## Incremental builds and tests

Juke compares timestamps for the inputs and outputs declared by each target. `Skipping ... (up to date)` means it reused the previous output. Check the log when verifying a new input or a removed file. Use `-DALL_MAPS` to include station maps and `-DALL_TEMPLATES` to generate and include `_maps/templates.dm` via [_basemap.dm](../../_maps/_basemap.dm).

`dm-test` and `autowiki` compile a unique `*.test.dme` next to `tgstation.dme` and clean up their own DME, DMB and RSC on success or failure. On Windows they use the console daemon `dd.exe` next to `dm.exe` to capture logs and exit status. They share `data/logs/ci`, which is cleared before running DreamDaemon. Run them sequentially in a checkout. For static analysis, select the main environment explicitly with `dreamchecker -e tgstation.dme` even if an interrupted run left another DME on disk.

## Dependencies

- Use the Bun version from [dependencies.sh](../../dependencies.sh). The [Windows bootstrap](../bootstrap/javascript.bat) sets up a private copy. The [Linux bootstrap](../bootstrap/javascript.sh) uses Bun on the path or installs it if missing.
- On Linux, unless using tgs4 or later you will need to compile rust-g on the server and obtain a .so file, for instructions see https://github.com/tgstation/rust-g

## Why?

We used to include compiled versions of the tgui JavaScript code in the Git repository so that the project could be compiled using BYOND only. These pre-compiled files tended to have merge conflicts for no good reason. Using a build script lets us avoid this problem, while keeping builds convenient for people who are not modifying tgui.

This build script is based on [Juke Build](https://github.com/stylemistake/juke-build) - follow the link to read the documentation for the project and understand how it works and how to contribute.

## Named byond versions

If you have byond installations in non-standard locations or want to use few versions at once for testing you can fill in `dm_versions.json` file in this directory.
Entries with "default" set to true will be used BEFORE byond installations in standard locations. Otherwise you need to pass `--dm-version={name}` to the build script to choose version you want to use.
Example dm_versions.json file:

```
[
  {
    "name": "515.1594",
    "path": "C:\\Repo\\ByondVersions\\515.1594_byond\\byond\\bin\\dm.exe",
    "default": false
  },
  {
    "name": "funny_version",
    "path": "D:\\Repo\\ByondVersions\\514.1589_byond\\byond\\bin\\dm.exe",
    "default": true
  }
]
```
