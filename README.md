# Ullage GUI

Ullage GUI is a native macOS companion for [Ullage](https://github.com/xXJSONDeruloXx/ullage).
It coordinates Steam state and presents the safe setup path for Windows Steam
games on native macOS Steam.

The app is intentionally a companion, not a replacement Steam client:

* Steam remains responsible for downloads, the Play/Stop lifecycle, AppIDs,
  Steamworks, overlay, and Cloud.
* Ullage remains responsible for the launch mapping, Wine/GPTK boundary,
  prefix-scoped cleanup, and mapping repair.
* This app observes Steam, scans installed games, shows setup plans, and
  coordinates an explicit graceful restart when a stopped-Steam transaction is
  required.

The current app is a usable UI shell with a testable state model. The adapter
boundary is ready to connect to the command-line tools in the sibling
`ullage` checkout without making the UI edit `appinfo.vdf` directly.

## Run

```sh
make check
swift run UllageGUI
```

The default screen uses a small in-memory sample library so the UI can be
reviewed before a host runtime has been configured. The Settings screen shows
the intended Steam and Ullage paths.

## Design boundary

```text
Ullage GUI
  Steam observer + library scanner + setup queue + restart coordinator
                         |
                         v
              versioned Ullage command adapter
                         |
                         v
Ullage core
  appinfo mapping + launchers + runtime/prefix state + repair/remove
```

The GUI must never treat the presence of `steam_dev.cfg` as proof that the
currently running Steam session is using Windows depots. It displays
configuration and active-session verification separately.
