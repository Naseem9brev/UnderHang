# MacNotch — Research Notes

Source of truth for this document: direct observation of **https://macnotch.io** (home page, interactive
module previews, and the full-resolution feature images it links) captured on 2026-07-07, plus the three
reference screenshots supplied in the build brief (collapsed Media strip, expanded Media panel, expanded
AI Coding panel). Nothing here is invented — every value is either quoted from the site copy or measured off
the reference imagery. Where a value is an estimate read off a screenshot rather than a published number it is
marked *(measured, ±)*.

MacNotch is a paid ($22.99 one-time / $3.99/mo, Setapp) macOS 14+ utility. We are cloning **only** its **Media**
module and its **AI Coding (Beta)** module UX, and reimplementing the AI Coding module against the Devin API.

---

## 1. Product framing (quoted from macnotch.io)

- Tagline: *"Your notch, your productivity hub."*
- *"At home in the notch when you have one; the same dashboard on any display."* → the overlay works on Macs
  **with or without a physical notch**, and on external displays.
- System line under the download button: **"macOS 14+ · Apple Silicon & Intel · Physical notch optional ·
  Multiple displays."**
- The app is modular: *"MacNotch is modular. Keep only the modules you want active in Settings."* Modules are
  chosen/toggled in Settings; the notch shows a switcher row for the active ones.

Full module list shown on the site (for context — we only build the two in bold): Dashboard, **Media**, Calendar,
Todo, Notes, Pomodoro, Day Progress, Screen Time, Notifications, **AI Coding (Beta)**, Code hosting, Translation,
Live Activities, Drop Actions, Shelf, Window snap, Bluetooth, System Monitor.

---

## 2. Overall notch shell — collapsed vs expanded

### Collapsed strip (from the site's "Collapsed views → Media" preview and reference screenshot #1's resting state)
- A **pure-black rounded pill** hugging the top-center of the screen, shaped like the hardware notch: top edge
  flush with the top of the screen (square top corners), **bottom corners generously rounded** so it reads as an
  extension of / stand-in for the notch.
- In the Media collapsed state the strip shows, hugging the two inner sides of the notch:
  - **Left of the notch:** a small rounded **album-art thumbnail**.
  - **Right of the notch:** a compact **animated visualizer** (a few thin vertical bars) tinted in the artwork's
    accent color (observed amber/orange bars in the site preview, olive/khaki in the reference where the artwork
    was green).
- The strip is otherwise minimal — no text in the fully-collapsed state; identity is carried by art + visualizer.
- **Hover-reveal:** site Media copy states *"Optional hover-reveal prev/play/next in the collapsed strip when
  enabled in settings."* So on hover the collapsed strip can surface prev/play/next transport controls; this is a
  setting, off by default.

### Expanded panel (reference screenshots #2 Media, #3 AI Coding, and the site feature images)
- The strip **grows downward** into a large rounded-rectangle panel. Top corners stay square-ish (still anchored to
  the screen top / notch); **all outer corners of the expanded body are rounded** with a large radius.
- Background is near-black but **tinted by a soft gradient pulled from the current content** (Media: a vertical
  gradient in the album-art's dominant hue fading to black — clearly green in reference #2; AI Coding: neutral
  near-black). This "album art + gradients" treatment is called out explicitly in the Media feature copy.
- Directly **below the expanded panel** floats a **module switcher**: a centered horizontal row of small **circular
  dark buttons** (~5 icons in the references: a grid/Dashboard glyph, a media glyph, a list glyph, a calendar glyph,
  a timer glyph). The active module's panel is what's shown above.
- Expansion/collapse is a smooth height+opacity animation (spring-like settle; see §6).

---

## 3. Media module (the clone target)

### Feature copy (quoted verbatim from macnotch.io › Features › Media)
> "Album art and gradients; reliable Apple Music artwork in the notch. Full transport for Spotify, Apple Music,
> Plex, NetEase, VOX, and VLC via **macOS Now Playing** where supported, plus browsers and system audio. Bars or
> spectrum visualization. Optional hover-reveal prev/play/next in the collapsed strip when enabled in settings."

Key takeaways for our build:
- Data comes from **macOS Now Playing** (system-level), NOT the Spotify Web API. This is the whole point — no OAuth,
  no paid API. Same source system apps use, so it covers Spotify, Apple Music, browsers, etc. (see §5 for how).
- **Bars/spectrum visualization** is a first-class visual element, not decoration only.
- Hover-reveal transport on the collapsed strip is an explicit, setting-gated behavior.

### Expanded Media layout (measured off reference screenshot #2 and media-feature.jpg)
Reading top-to-bottom, left-to-right:
1. **Album art** — rounded-corner square, top-left of the panel *(measured ~64–72 pt)*.
2. **Track title** — large, bold, white, single line, truncates with ellipsis (e.g. "LIFE IS GOOD").
3. **Artist · album** subtitle — smaller, secondary/greyed white (e.g. "Forrest Frank · CHILD OF GOD").
4. **Track counter** small text at left (e.g. "1/17") and a **scrub/progress bar** spanning the width with elapsed
   time at the left end (e.g. "1:09") and total duration at the right end (e.g. "2:48").
5. **Transport row**, centered: **shuffle · previous · play/pause (large, center) · next · repeat**. Play/pause is
   the visually dominant control.
6. **Visualizer**: a full-width band of thin vertical bars (spectrum/waveform) rendered *behind/around* the
   transport row, tinted to the artwork accent (olive/green in the reference).
7. **Expand/collapse chevron** (diagonal double-arrow) at the panel's bottom-right corner.

### Controls inventory (Media)
play/pause · next · previous · scrub (seek) · shuffle · repeat · (hover-reveal prev/play/next on collapsed strip) ·
album art · title · artist·album · elapsed/total time · track index · spectrum visualizer.

---

## 4. AI Coding (Beta) module (UX we clone; data source we swap to Devin)

### Feature copy (quoted verbatim from macnotch.io › Features › AI Coding (Beta))
> "Beta: Claude Code and Cursor Agent sessions in one list, with live status, recent messages, and quick
> Allow / Deny when the CLI is waiting. Expandable height for the session list. Expect ongoing improvements."

MacNotch watches **local** Claude Code / Cursor Agent sessions. **We replace that data source with the Devin API**
(create + monitor real Devin sessions) while keeping the exact UX below.

### Expanded AI Coding layout (measured off reference screenshot #3 and demo-21.jpg)
- **Header row:** module title "AI Coding" with a small live status dot + "N active" count on the left; on the
  right an **agent filter** control ("Agents ▾").
- **Session list** (left/main column): each row = a small **agent avatar/icon** + **session title** + a colored
  **status label** (e.g. "Working" in an accent color) on the title line, and a **most-recent-message snippet**
  on a second, dimmer line (e.g. "Here is what was wrong and what we changed"). Rows are compact, stacked, and the
  list **scrolls**; the panel height is **expandable** (drag/handle) per the copy.
- **Agent filter popover** (right, opened from "Agents ▾"): a titled "Filter by agent" panel listing
  "All agents · N sessions", then one entry per agent, each with a colored square icon, agent name, and its session
  count; the current filter has a check. (In MacNotch these are Claude Code / Cursor / Cowork; **for us the filter
  is by Devin session state / repo — see design-spec.**)
- **Allow / Deny**: when a session needs input, quick **Allow / Deny** buttons are surfaced inline on that row.
  (For Devin this maps to `waiting_for_approval` → surface Allow/Deny actions.)
- Same floating **module switcher** row below the panel as Media.

### Controls inventory (AI Coding)
session list (scroll) · per-row agent icon + title + status + snippet · agent/status filter popover ·
Allow / Deny on waiting rows · expandable panel height · (our additions per brief: a compact **composer** to create
a new session — repo picker + prompt + send).

---

## 5. How notch apps read/control system Now Playing (technical basis for Subagent 3)

Cited from primary sources found on 2026-07-07:

- **Boring Notch — TheBoredTeam/boring.notch** (https://github.com/TheBoredTeam/boring.notch): open-source
  MIT notch app, the closest technical reference. Its README states it *"targets macOS 14 Sonoma or later, supports
  Apple Silicon and Intel, and is designed to work on MacBooks with or without a physical notch, adapting its
  sizing and positioning dynamically based on the detected display configuration"* — exactly our shell requirement.
  It reads media via the private **MediaRemote** framework and controls playback the same way. Its collapsed notch
  doubles as a **music controller + visualizer**, matching MacNotch's Media module.

- **The macOS 15.4 MediaRemote lockdown (critical constraint).** Multiple sources
  (Boring Notch README "Notable Projects", the folivora.ai/BetterTouchTool community thread
  "Now Playing is no longer working on MacOS 15.4", and the `media-remote` Rust crate docs on lib.rs) all report
  the same thing: **after macOS 15.4 Apple added entitlement verification in the `mediaremoted` daemon, so a normal
  third-party app can no longer call `MRMediaRemoteGetNowPlayingInfo` / send commands directly** — access is denied
  without a private Apple entitlement.
  - Workaround adopted by Boring Notch and documented by the `media-remote` crate: **`mediaremote-adapter`**
    (https://github.com/ungive/mediaremote-adapter). It exploits that **Apple-signed platform binaries
    (e.g. `/usr/bin/perl`, `com.apple.perl5`) are still permitted to load MediaRemote**. A tiny bundled Perl script
    drives the framework and streams Now Playing JSON / accepts commands; the Swift app talks to that helper. It
    does **not** require disabling SIP.
  - Practical implication for UnderHang (documented in design-spec §Media data source): on macOS **14.0–15.3** we
    can use MediaRemote directly; on **15.4+** we route through the `mediaremote-adapter` Perl helper. This is the
    industry-standard approach and keeps us dependency-light (a vendored Perl script + a thin Swift wrapper, not a
    heavyweight package).

- **NotchNook / Seam / Boring Notch (general notch-window technique):** all achieve the "notch-shaped overlay"
  the same way — a **borderless, non-activating `NSWindow`/`NSPanel`** pinned to the top-center of the active
  screen at a high window level (above normal windows, typically around the status/pop-up level), with
  `collectionBehavior` set so it shows on all Spaces and over full-screen apps, and a SwiftUI view drawing the
  black notch shape (square top corners + rounded bottom corners). On Macs with a real notch the window aligns to
  `NSScreen.safeAreaInsets` / `auxiliaryTopLeftArea`; on Macs without one it renders a synthetic notch of the same
  metrics. This is the approach Subagent 2 must implement.

Sources:
- https://github.com/TheBoredTeam/boring.notch (README, "Notable Projects" / MediaRemoteAdapter, macOS 14+ &
  no-physical-notch support)
- https://github.com/ungive/mediaremote-adapter ("Why this works": Apple platform binaries such as `/usr/bin/perl`
  are permitted to use MediaRemote)
- https://community.folivora.ai/t/now-playing-is-no-longer-working-on-macos-15-4/42802 (15.4 breakage report)
- https://lib.rs/crates/media-remote ("After macOS 15.4, Apple introduced entitlement verification in the
  mediaremoted daemon. Clients without the required entitlement are denied access to NowPlaying information.")

---

## 6. Visual language & animation cues observed

- **Corner radius:** the notch/panel bottom corners are large and continuous (iOS "squircle" feel) — read as
  ~20–24 pt on the collapsed strip and larger on the expanded body *(measured, ±)*. See design-spec for the exact
  values we standardize on.
- **Color:** panel body is essentially black (#000000 / near-black), text pure white for primary and ~60–70% white
  for secondary; accents (status dots, visualizer bars, agent icons) are **content-derived** or per-agent colors
  rather than one fixed brand color. The overall feel is dark, glassy, high-contrast.
- **Gradient/blur:** expanded panels carry a subtle top-down gradient in the current content's dominant color over
  black (very visible in Media reference #2). Behind the window there is system blur/vibrancy so it sits cleanly on
  any wallpaper.
- **Module switcher:** circular, uniform, dark-grey filled buttons with white SF-Symbol-style glyphs, evenly spaced,
  floating a few points below the panel; the active one is subtly highlighted.
- **Animation:** collapsed→expanded is a smooth, springy height reveal (content fades/scales in as height grows);
  hover on the collapsed strip is a quick reveal of transport controls. Marketing videos show gentle, damped
  spring motion — no harsh linear moves. See design-spec for concrete durations/curves.

---

## 7. What we are explicitly NOT cloning
Dashboard, Calendar, Todo, Notes, Pomodoro, Day Progress, Screen Time, Notifications, Code hosting, Translation,
Live Activities, Drop Actions, Shelf, Window snap, Bluetooth, System Monitor. Only **Media** and **AI Coding** ship,
plus a minimal **Settings** sheet (Devin credentials + general options). This is per the build brief.
