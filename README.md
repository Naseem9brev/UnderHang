<div align="center">

# 🌙 UnderHang

**Your Mac's notch, finally useful.**

*From skipping a track to spinning up Devin agents — all without leaving the notch.*

[![macOS](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

</div>

---

## What is UnderHang?

UnderHang is a free, open-source macOS notch utility that turns the dead space around your MacBook's notch into a live command center. It's a lightweight alternative to the paid Media and AI Coding modules in MacNotch, with exactly two modules:

- **Media** — system-wide Now Playing controls for real media sessions
- **AI Coding** — a Devin-backed session panel for creating and managing coding sessions

UnderHang is an agent app (`LSUIElement=YES`), so it lives in the menu bar/notch area and never shows a Dock icon.

## ✨ Features

- **🎵 Media controls** — Play, pause, and skip any real media session via the system Now Playing APIs, with track info at a glance
- **🤖 Devin session panel** — Create, monitor, and manage Devin coding sessions without leaving whatever you're working on
- **🪄 Notch shell & module switcher** — Stays out of the way until you need it, then expands into an interactive panel
- **🔐 Keychain-backed credentials** — Your Devin API key and org ID are stored in the macOS Keychain and only leave your machine over HTTPS to the Devin sessions API
- **⚡ Lightweight & native** — Pure Swift, no Electron, no Dock icon

## 🎯 Use Cases

- **Stay in flow** — Change the song mid-coding without touching another window
- **Delegate and keep moving** — Kick off a Devin session on a bug fix, then check its progress from the notch while you work on something else
- **Meeting multitasking** — Quietly control audio during calls without alt-tabbing
- **One-glance status** — See what's playing and what your agents are doing in a single hover

## 🚀 Build and Run

Requires macOS 14+, Xcode 16+ (or `xcodebuild`), and XcodeGen.

```sh
brew install xcodegen
git clone https://github.com/Naseem9brev/UnderHang.git
cd UnderHang
xcodegen generate
open UnderHang.xcodeproj   # then ⌘R to build & run
```

Or build from the command line, matching CI:

```sh
xcodebuild -project UnderHang.xcodeproj -scheme UnderHang -configuration Debug build CODE_SIGNING_ALLOWED=NO
```

## ⚙️ Setup

### Devin AI Coding

Open UnderHang Settings and enter your **Devin API key** and **Devin org ID**. Both are stored in the macOS Keychain.

### Media permissions

UnderHang uses the system Now Playing APIs to read and control real media sessions. macOS may ask for Accessibility so the notch overlay can track global mouse/click interactions reliably.

### macOS 15.4+ MediaRemote helper

macOS 15.4 tightened access to the private MediaRemote path used by the Media module. On those systems, UnderHang expects the vendored `mediaremote-adapter` helper bundle — see `Resources/mediaremote-adapter/README.md`. Until that helper is checked in, Media on 15.4+ falls back to the explicit empty state.

## 📦 Packaging

Unsigned release builds can be distributed as a zipped `.app` bundle. Gatekeeper may block the app on first launch — either:

```sh
xattr -dr com.apple.quarantine UnderHang.app
```

or right-click the app in Finder and choose **Open** once. Signing and notarization would slot in later in the release workflow.

## 🚧 Status

Implemented: notch shell and module switcher, real Media/Now Playing module, real Devin session module, Keychain-backed credential storage.

Still needs verification on a real Mac with a real Devin account: MediaRemote helper on macOS 15.4+, Devin v3 list-query serialization, Allow/Deny message semantics, and end-to-end media playback. See `docs/QA.md` for the full checklist.

## 📄 License

MIT — see [LICENSE](LICENSE).
