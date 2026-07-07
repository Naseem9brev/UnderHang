# UnderHang — Design Spec

Concrete SwiftUI build values translated from `research/macnotch-notes.md`. These are the numbers Subagents 2–4
build against. Values marked *(measured, ±)* are read off the MacNotch reference imagery and rounded to sensible
point values; treat them as the target, tune ±2pt during implementation to match the references. Nothing here is
arbitrary — each maps to an observation in the notes.

> **No-mock rule (applies to every view below):** every value shown must come from real system Now Playing state
> or a real Devin API response, or from an explicit empty state. Do **not** hardcode a sample track, sample
> session, or sample artwork anywhere — not even during development. Build views to render `Optional`/empty inputs
> and show the labeled empty states defined here.

---

## 1. Design tokens

### Colors (`Color` extensions in `DesignSystem/Colors.swift`)
| Token | Value | Use |
|---|---|---|
| `notchBlack` | `#000000` | Notch shape + panel base fill |
| `panelBase` | `#0A0A0B` (near-black) | Expanded panel fill under the gradient |
| `surfaceElevated` | `#1C1C1E` | Module-switcher circles, list rows, controls |
| `surfaceElevatedHover` | `#2C2C2E` | Hover/pressed state of the above |
| `textPrimary` | `#FFFFFF` | Titles, primary glyphs |
| `textSecondary` | `rgba(255,255,255,0.65)` | Artist·album, snippets, timestamps |
| `textTertiary` | `rgba(255,255,255,0.40)` | Disabled / least-emphasis |
| `hairline` | `rgba(255,255,255,0.08)` | Dividers, row separators |
| accent (content-derived) | dominant color extracted from album art | Media gradient + visualizer bars |
| `statusWorking` | `#3B82F6` (blue) | Devin `working` |
| `statusWaitingUser` | `#F59E0B` (amber) | Devin `blocked` / waiting for user |
| `statusWaitingApproval` | `#EF4444` (red) | Devin `waiting_for_approval` (Allow/Deny) |
| `statusFinished` | `#22C55E` (green) | Devin `finished` |
| `statusExpired` | `rgba(255,255,255,0.40)` | `expired` / unknown |

Album-art gradient: vertical `LinearGradient` from `accent.opacity(0.35)` at top → `panelBase` at ~60% height.
Extract the dominant color from the artwork (downscale to 1×1 via CoreImage `CIAreaAverage`, or a small k-means);
fall back to `surfaceElevated` when there is no artwork.

### Typography (SF Pro / system font)
| Role | Font |
|---|---|
| Track title / module title | `.system(size: 15, weight: .semibold)` |
| Artist · album / session title | `.system(size: 13, weight: .medium)` |
| Snippet / timestamps / counts | `.system(size: 11, weight: .regular)` `textSecondary` |
| Status label | `.system(size: 11, weight: .semibold)` colored per status |
| Settings body | `.system(size: 13)` |

### Corner radius / spacing
| Token | Value |
|---|---|
| `notchCornerRadius` (collapsed bottom corners) | `12` |
| `panelCornerRadius` (expanded body) | `22` *(measured, ±)* |
| `artCornerRadius` | `10` |
| `rowCornerRadius` / control chips | `10` |
| `switcherButtonSize` | `30` (circle), icon `14` |
| outer panel padding | `14` |
| inter-element vertical spacing | `10` |
| list row vertical padding | `8`, horizontal `10` |
| switcher gap below panel | `10`, inter-button gap `10` |

### Notch geometry
| Token | Value |
|---|---|
| collapsed strip height | `32` |
| collapsed strip width (physical-notch Macs) | match `NSScreen` notch width (`safeAreaInsets.top` region / `auxiliaryTopLeftArea`); fallback synthetic width `210` |
| expanded panel width | `380` |
| expanded panel min height | `160` (Media), AI Coding list expandable `220 → 460` |
| top inset from screen top | `0` (flush); content starts below the physical notch height (`~32–38`) |

### Animation
| Interaction | Spec |
|---|---|
| collapse ↔ expand | `.spring(response: 0.42, dampingFraction: 0.82)` on height + `.opacity`/`.scale(0.98→1)` content fade |
| hover reveal (collapsed transport) | `.easeOut(duration: 0.18)` |
| module switch | `.easeInOut(duration: 0.22)` cross-fade |
| visualizer bar animation | per-bar `.easeInOut(duration: 0.28)` looping, staggered phase |

---

## 2. Notch shell (Subagent 2)

- **Window:** borderless, non-activating `NSPanel` (`.nonactivatingPanel`, `styleMask` borderless), `isOpaque=false`,
  `backgroundColor=.clear`, `hasShadow=false`, `level` = `.statusBar`+1 (or `CGWindowLevelForKey(.popUpMenuWindow)`),
  `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`. Pin to top-center of
  the screen that currently has the mouse / key window; reposition on `NSApplication.didChangeScreenParametersNotification`
  and screen changes. App is `LSUIElement` (agent, no Dock icon).
- **Shape:** custom `Shape` = rectangle with square top corners and `notchCornerRadius` bottom corners (collapsed) /
  `panelCornerRadius` for the expanded body. Physical-notch detection: `NSScreen.safeAreaInsets.top > 0` →
  align to real notch metrics; else render synthetic notch of the same size. Works on all displays.
- **States:** `collapsed` (hover target only, shows Media mini or nothing) ↔ `expanded` (full module panel +
  switcher). Expand on hover-into / click; collapse on mouse-exit after a short grace (~`0.35s`), or click-away.
- **Module switcher:** `HStack` of circular `surfaceElevated` buttons floating below the panel; SF Symbols glyphs;
  active button highlighted (`accent`/white ring). Only the two shipped modules (+ a settings gear) appear.
- **Settings sheet:** separate `Settings`-style window or a sheet on a small hidden window (agent apps can't use the
  standard menu bar Settings easily — use a dedicated `NSWindow`). Sections: **General** (launch at login via
  `SMAppService`, enable/disable each module, hover-reveal transport toggle, visualizer style bars/spectrum) and
  **Devin** (API key + org ID fields; key stored in Keychain, shown as `••••` after entry, never logged).
- **Empty shell state:** when both modules have nothing (nothing playing + no sessions + no credentials), the
  expanded panel shows a single centered muted line: **"Nothing playing · Add your Devin key in Settings."**

---

## 3. Media module (Subagent 3)

- **Data source:** `NowPlayingService` reading macOS system Now Playing.
  - macOS 14.0–15.3: private **MediaRemote** framework directly (`MRMediaRemoteGetNowPlayingInfo`,
    `MRMediaRemoteGetNowPlayingApplicationIsPlaying`, `MRMediaRemoteRegisterForNowPlayingNotifications`,
    `MRMediaRemoteSendCommand` for play/pause/next/prev/seek).
  - macOS 15.4+: route through the vendored **`mediaremote-adapter`** Perl helper (see notes §5) — it streams
    Now Playing JSON and accepts commands; access is denied to the framework directly on 15.4+. Detect the OS and
    pick the backend at runtime behind one `NowPlayingBackend` protocol.
  - Expose: `title`, `artist`, `album`, `artwork (Data?)`, `elapsed`, `duration`, `isPlaying`, `appBundleID`,
    plus `nowPlaying: NowPlayingInfo?` (nil = nothing playing).
- **Collapsed strip:** album-art thumbnail (left of notch) + animated visualizer bars (right of notch), tinted to
  the extracted accent. On hover (if the setting is on): reveal prev / play-pause / next over the strip.
- **Expanded panel:** art (top-left, `artCornerRadius`), title (`semibold 15`), artist·album (`medium 13`
  secondary), scrub bar with elapsed (left) + duration (right) + track counter, transport row
  (shuffle · prev · **play/pause** · next · repeat), full-width visualizer band behind the transport, expand/collapse
  chevron bottom-right. Gradient background from the art accent.
- **Empty state (nothing playing):** centered muted stack — SF Symbol `music.note` + **"Nothing playing"**.
  Never render a stale/last-known card once playback stops and Now Playing clears.
- **Verification requirement:** must reflect real playback from **Spotify** and at least one other source (a browser
  tab or Apple Music). No sample track ever.

---

## 4. AI Coding module — Devin integration (Subagent 4)

- **API:** base `https://api.devin.ai/v3/organizations/{org_id}/sessions`, `Authorization: Bearer <apiKey>`
  (both from Keychain/Settings). One `DevinAPIClient` (async/await, `URLSession`, `Codable` models). No mock client.
- **Composer (create session):** compact form in the expanded panel — **repo picker** (populate from the user's
  connected repos if a list endpoint exists; otherwise a free-text repo field), **prompt** text field, optional
  **title/tags**, **Send** → POST create session immediately; on success the new session appears in the list and is
  visible in the user's real Devin app.
- **Session list (monitor):** poll active sessions (e.g. every ~5s while expanded) and render rows:
  agent/avatar + title + **status label** + latest-message snippet. Status → color per the token table
  (`working`, `blocked`/waiting-for-user, `waiting_for_approval`, `finished`, `expired`). List scrolls; panel height
  expandable `220 → 460`.
- **Allow / Deny:** shown inline only when a session is `waiting_for_approval`; wire to the corresponding Devin
  action (send approval / denial message to the session). Optimistic UI, revert on failure.
- **Filter:** popover ("Filter by status/repo ▾") matching MacNotch's agent-filter UX — "All · N", then per bucket
  with counts and a check on the active filter.
- **Error/empty states (all real, labeled):**
  - No credentials → **"Add your Devin API key & org ID in Settings."**
  - Auth failure (401/403) → **"Devin credentials rejected — check your key & org ID."**
  - Rate limited (429) → **"Rate limited by Devin — retrying…"** with backoff.
  - No sessions → **"No sessions yet. Create one above."**
  Never render a placeholder/sample session.

---

## 5. Project layout (for Subagent 2 to scaffold)

Native SwiftUI macOS app, built with **XcodeGen** (`project.yml` → `.xcodeproj`) so the repo stays clean and CI can
regenerate + `xcodebuild`. No third-party Swift packages unless unavoidable (the only non-system helper is the
vendored `mediaremote-adapter` Perl script for 15.4+). Target macOS 14.0+.

```
UnderHang/
  project.yml                     # XcodeGen spec
  App/
    UnderHangApp.swift            # @main, LSUIElement agent
    AppDelegate.swift             # window/panel lifecycle
  Shell/
    NotchWindow.swift             # NSPanel subclass + positioning
    NotchShape.swift              # square-top / rounded-bottom Shape
    NotchRootView.swift           # collapsed↔expanded container + switcher
    ModuleSwitcher.swift
  Modules/
    Media/ (NowPlayingService, MediaRemoteBackend, AdapterBackend, MediaView, VisualizerView)
    AICoding/ (DevinAPIClient, DevinModels, SessionListView, ComposerView, SessionRow)
  Settings/ (SettingsWindow, GeneralSettingsView, DevinSettingsView, KeychainStore)
  DesignSystem/ (Colors, Typography, Metrics, NotchShape helpers)
  Resources/ (Info.plist with LSUIElement, entitlements, vendored mediaremote-adapter/)
  .github/workflows/build.yml     # macos-latest runner: brew install xcodegen; xcodegen; xcodebuild
```

CI on GitHub's `macos-latest` runner is how we get a **real compile/build check** without a local Mac; packaging
(signing/notarize or "open anyway" unsigned) is documented for release in Subagent 5.
