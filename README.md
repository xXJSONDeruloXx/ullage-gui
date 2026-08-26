# Ullage GUI

Ullage GUI is a native macOS companion for [Ullage](https://github.com/xXJSONDeruloXx/ullage).
It coordinates Steam state and presents the safe setup path for Windows Steam
games on native macOS Steam.

The app is intentionally a companion, not a replacement Steam client:

* Steam remains responsible for downloads, the Play/Stop lifecycle, AppIDs,
  Steamworks, overlay, and Cloud.
* Ullage remains responsible for the launch mapping, Wine/GPTK boundary,
  prefix-scoped cleanup, and mapping repair.
* This app requests Steam state, installed games, setup plans, and diagnostics
  from the core command interface.

The app uses the versioned `ullagectl --json` interface in the sibling
`ullage` checkout. It does not scan Steam manifests, edit `appinfo.vdf`, or
invoke Ullage's implementation scripts itself. The command path can be
overridden with `ULLAGE_CLI` when launching the app.

## Run

```sh
make check
swift run UllageGUI
```

The default screen is a compact launcher-style list of installed and cached
not-installed Windows-capable games. Select a game to choose its runner and
prepare or repair its mapping. The Steam status pill exposes the global
Windows-depot toggle; the gear popover shows runtime checks and resolved paths.
If the CLI is not found or a prerequisite is incomplete, the UI shows the
structured error instead of presenting a false ready state.

## Design boundary

```text
Ullage GUI
  SwiftUI views + async command client + setup actions
                         |
                         v
              ullagectl --json (api_version: 1)
                         |
                         v
Ullage core
  Steam discovery + appinfo mapping + launchers
  Wine/GPTK/runtime state + repair/remove + diagnostics
```

The GUI displays Steam's configured depot mode separately from the active
session verification returned by the core. Mutating actions, including the
depot toggle, remain guarded by the core and surface stable error codes such as
`steam_running`, `runtime_incomplete`, and `no_usable_launch`.
