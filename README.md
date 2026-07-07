# UnderHang

UnderHang is a free, open-source macOS notch utility.

It is a lightweight alternative to the paid Media and AI Coding modules in MacNotch, with exactly two modules:

- **Media** — system-wide Now Playing controls for real media sessions
- **AI Coding** — a Devin-backed session panel for creating and managing coding sessions

UnderHang is an agent app (`LSUIElement=YES`), so it lives in the menu bar/notch area and does not show a Dock icon.

## Requirements

- macOS 14 or later
- Xcode 16 or later, or `xcodebuild`
- XcodeGen

## Build and run from source

```sh
brew install xcodegen
xcodegen generate
open UnderHang.xcodeproj
```

Or build from the command line, matching CI:

```sh
xcodegen generate
xcodebuild -project UnderHang.xcodeproj -scheme UnderHang -configuration Debug build CODE_SIGNING_ALLOWED=NO
```

## Setup

### Devin AI Coding

Open UnderHang Settings and enter:

- Devin API key
- Devin org ID

UnderHang stores both values in the macOS Keychain. They never leave your machine except when the app talks to Devin over HTTPS for the sessions API.

### Media permissions

UnderHang uses the system Now Playing APIs to read and control real media sessions. Depending on your Mac and privacy settings, macOS may ask for Accessibility so the notch overlay can track global mouse/click interactions reliably.

### macOS 15.4+ MediaRemote helper

macOS 15.4 tightened access to the private MediaRemote path used by the Media module. On those systems, UnderHang expects the vendored `mediaremote-adapter` helper bundle.

See:

- `Resources/mediaremote-adapter/README.md`

Until that helper is checked in, Media on 15.4+ falls back to the explicit empty state.

## Packaging

Unsigned release builds can be distributed as a zipped `.app` bundle.

Gatekeeper may block the app the first time you open it. Use either of these:

```sh
xattr -dr com.apple.quarantine UnderHang.app
```

or right-click the app in Finder and choose **Open** once.

Signing and notarization would slot in later in the release workflow, before the zip step.

## Status

What is currently implemented in the repo:

- notch shell and module switcher
- real Media/Now Playing module
- real Devin session module
- Keychain-backed Devin credential storage

What still needs a real Mac and a real Devin account to verify:

- MediaRemote helper behavior on macOS 15.4+
- Devin v3 list-query serialization
- Devin Allow/Deny message semantics
- end-to-end media playback against real apps

See `docs/QA.md` for the full checklist.

## License

MIT — see `LICENSE`.
