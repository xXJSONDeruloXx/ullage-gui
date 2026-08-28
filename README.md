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

The app uses the versioned `ullagectl --json` interface. Packaged builds carry
the matching Ullage `bin` directory under app resources, so a fresh GUI
install does not depend on a developer checkout; `ULLAGE_CLI` can still
override the command path for development or testing. The GUI does not scan
Steam manifests, edit `appinfo.vdf`, or invoke Ullage's implementation scripts
itself.

## Run

```sh
make check
swift run UllageGUI
```

The default screen is a compact launcher-style list of installed and cached
not-installed Windows-capable games. Select a game to choose its runner and
prepare or repair its mapping. Prepare and repair use Ullage's managed Steam
session by default: the app can safely quit and relaunch Steam around a real
metadata change, then waits for Steam Helper and AppInfo readiness before
reporting the title ready.

The per-game Launch options sheet exposes the persisted compatibility profile
used by Ullage, including `WINEDEBUG`, `WINEMSYNC`, `WINEDLLPATH`,
`WINEDLLOVERRIDES`, Wine architecture and prefix settings, launch entry and
working directory, Steam transport/legacy DLL behavior, forwarder and
client-root paths, SandboxFS paths, logging, and native Cloud overrides. The
advanced sheet is opt-in; the normal path remains runner selection plus
Prepare/Repair. The Steam status pill exposes the global Windows-depot toggle;
the gear popover shows runtime checks and resolved paths. If the CLI is not
found or a prerequisite is incomplete, the UI shows the structured error
instead of presenting a false ready state.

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
`steam_running`, `steam_session`, `runtime_incomplete`, and
`no_usable_launch`. The GUI never edits AppInfo or recreates the lifecycle
logic itself; it passes structured options to `ullagectl --json`.
