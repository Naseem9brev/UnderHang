# UnderHang

**Your Mac's notch, finally living its best life.** ⚡️

UnderHang is a free, open-source macOS notch utility that turns that black
rectangle at the top of your screen into command central. It's a lean, mean,
zero-cost alternative to MacNotch's paid Media and AI Coding modules — same
superpowers, none of the paywall.

Two modules. Zero clutter. All killer, no filler:

- **🎧 Media** — system-wide Now Playing controls for real media sessions. Play,
  pause, skip, and seek straight from the notch.
- **🤖 AI Coding** — a Devin-backed session panel for spinning up and babysitting
  your coding agents without ever leaving your desktop.

UnderHang runs as a true agent app (`LSUIElement=YES`), so it quietly haunts the
notch/menu bar area and never clutters your Dock. Out of sight, always on call.

## Requirements

- macOS 14 or later
- Xcode 16 or later, or `xcodebuild`
- XcodeGen

## Build and run from source

Three commands and you're airborne:

```sh
brew install xcodegen
xcodegen generate
open UnderHang.xcodeproj
```

Prefer to match CI from the command line? Say no more:

```sh
xcodebuild -project UnderHang.xcodeproj -scheme UnderHang -configuration Debug build CODE_SIGNING_ALLOWED=NO
```

## Download & Install

Grab the latest DMG from the GitHub Releases page, then drag `UnderHang.app`
into Applications. The app is unsigned, so the first launch needs either a
right-click → **Open**, or one quick incantation:

```sh
xattr -dr com.apple.quarantine /Applications/UnderHang.app
```

## Setup

### Devin AI Coding

Drop your Devin API key and org ID into UnderHang Settings. They're locked away
in the macOS Keychain and only ever leave your machine when the app talks to
Devin over HTTPS. Your secrets stay secret.

### Media permissions

UnderHang taps the system Now Playing APIs to read and control real media
sessions. macOS may ask for Accessibility so the notch overlay can reliably
track global mouse and click interactions.

### macOS 15.4+ MediaRemote helper

macOS 15.4 tightened access to the private MediaRemote path the Media module
relies on. Before building from source, install CMake and vendor the helper
framework locally:

```sh
brew install cmake
./scripts/install-adapter.sh
xcodegen generate
```

This installs `vendor/MediaRemoteAdapter.framework`, which gets embedded into
`Contents/Frameworks` at build time. The Perl entrypoint lives in
`Resources/mediaremote-adapter/`. See `Resources/mediaremote-adapter/README.md`
for the helper details.

## Packaging

Tagged releases ship as a drag-to-install DMG, with a zip alongside it for
convenience. Unsigned builds can still spook Gatekeeper on first launch, so use
either:

```sh
xattr -dr com.apple.quarantine /Applications/UnderHang.app
```

or right-click the app in Finder and choose **Open** once. Signing and
notarization will slot into the release workflow down the road.

## Status

Already shipping in this repo:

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

MIT — see `LICENSE`. Free as in freedom, free as in beer. 🍺
