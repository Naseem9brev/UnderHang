# UnderHang

UnderHang is a free, open-source macOS notch utility and a lightweight
alternative to MacNotch's paid Media and AI Coding modules.

It has exactly two modules:

- **Media** — system-wide Now Playing controls for real media sessions
- **AI Coding** — a Devin-backed session panel for creating and managing sessions

UnderHang is an agent app (`LSUIElement=YES`), so it lives in the notch/menu bar
area and does not show a Dock icon.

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

Or match CI from the command line:

```sh
xcodebuild -project UnderHang.xcodeproj -scheme UnderHang -configuration Debug build CODE_SIGNING_ALLOWED=NO
```

## Download & Install

Download the latest DMG from the GitHub Releases page, then drag `UnderHang.app` into Applications. The app is unsigned, so the first launch needs either right-click → **Open** once or:

```sh
xattr -dr com.apple.quarantine /Applications/UnderHang.app
```

## Setup

### Devin AI Coding

Enter your Devin API key and org ID in UnderHang Settings. They are stored in
the macOS Keychain and only leave your machine when the app talks to Devin over
HTTPS.

### Media permissions

UnderHang uses the system Now Playing APIs to read and control real media
sessions. macOS may ask for Accessibility so the notch overlay can track global
mouse and click interactions reliably.

### macOS 15.4+ MediaRemote helper

macOS 15.4 tightened access to the private MediaRemote path used by the Media
module. Before building from source, install CMake and vendor the helper
framework locally:

```sh
brew install cmake
./scripts/install-adapter.sh
xcodegen generate
```

This installs `vendor/MediaRemoteAdapter.framework`, which is embedded into
`Contents/Frameworks` at build time. The Perl entrypoint stays in
`Resources/mediaremote-adapter/`. See `Resources/mediaremote-adapter/README.md`
for the helper details.

## Packaging

Tagged releases are published as a drag-to-install DMG, with a zip alongside it for convenience. Unsigned builds can still trigger Gatekeeper on first launch, so use either:

```sh
xattr -dr com.apple.quarantine /Applications/UnderHang.app
```

or right-click the app in Finder and choose **Open** once. Signing and notarization would slot in later in the release workflow.

## Status

Implemented in this repo:

- notch shell and module switcher
- real Media/Now Playing module
- real Devin session module
- Keychain-backed credential storage

Still needing real-Mac / real-account verification:

- MediaRemote helper behavior on macOS 15.4+
- vendored framework install path and embed flow
- Devin v3 list-query serialization
- Devin Allow/Deny message semantics
- end-to-end media playback against real apps

See `docs/QA.md` for the full checklist.

## License

MIT — see `LICENSE`.
