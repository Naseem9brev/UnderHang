# UnderHang QA checklist

Use this checklist on a real Mac with a real Devin account.

## Build and launch

- [ ] Install XcodeGen
  - `brew install xcodegen`
- [ ] Generate the project
  - `xcodegen generate`
- [ ] Build Debug successfully
  - `xcodebuild -project UnderHang.xcodeproj -scheme UnderHang -configuration Debug build CODE_SIGNING_ALLOWED=NO`
- [ ] Launch the app and confirm it appears only as an agent app
  - no Dock icon
  - menu-bar / notch only

## Shell and window behavior

- [ ] Verify the notch shell positions at the top-center of the active screen
- [ ] Verify the shell on a Mac with a physical notch
- [ ] Verify the shell on a Mac without a physical notch
- [ ] Verify collapsed → expanded transition
- [ ] Verify expanded → collapsed transition
- [ ] Verify click-away collapse
- [ ] Verify mouse-exit grace collapse
- [ ] Verify module switching between Media and AI Coding
- [ ] Verify Settings opens as a dedicated window

## Settings and Keychain

- [ ] Enter a Devin API key and org ID in Settings
- [ ] Confirm the values are stored in the Keychain
- [ ] Confirm reopening Settings shows the stored Devin values
- [ ] Clear the values and confirm the Keychain entries are removed
- [ ] Toggle launch at login and confirm SMAppService registration works
- [ ] Toggle module enable states and confirm the active module normalizes correctly

## Media module

Test Media against real playback sources:

- [ ] Spotify desktop app
- [ ] A second real source
  - browser playback, Apple Music, or another real Now Playing source

For each source:

- [ ] Now Playing metadata appears only from the real source
- [ ] Empty state shows `Nothing playing` when playback stops
- [ ] No stale track card remains after playback stops
- [ ] Play / pause works
- [ ] Next track works
- [ ] Previous track works
- [ ] Scrub seeks correctly when the track is seekable
- [ ] Shuffle toggle works
- [ ] Repeat toggle works
- [ ] Artwork and dominant accent update from the real track art
- [ ] Visualizer animates only while playback is active
- [ ] Hover-reveal transport controls obey the preference
- [ ] Visualizer style preference switches between bars and spectrum

### macOS 15.4+ MediaRemote path

- [ ] Run `brew install cmake`
- [ ] Run `./scripts/install-adapter.sh`
- [ ] Run `xcodegen generate`
- [ ] Confirm `vendor/MediaRemoteAdapter.framework` is created and embedded into `Contents/Frameworks`
- [ ] Confirm the Media module works on macOS 15.4+ with the vendored helper present
- [ ] Confirm the helper is referenced from `Resources/mediaremote-adapter/README.md`
- [ ] Confirm the app falls back to the labeled empty state if the helper is missing or not built

## Devin AI Coding module

Use a real Devin account and real sessions:

- [ ] Create a session from the composer
- [ ] Confirm the new session appears in the session list
- [ ] Confirm the session also appears in the real Devin desktop/web app
- [ ] Confirm list refresh updates the UI
- [ ] Confirm status transitions are reflected correctly
  - starting
  - working
  - waiting for you
  - waiting for approval
  - finished
  - suspended / expired
  - error
- [ ] Confirm Allow sends the approval message
- [ ] Confirm Deny sends the decline message
- [ ] Confirm Allow/Deny only appears for `waiting_for_approval`
- [ ] Confirm filter counts and filtering behave as expected
- [ ] Confirm repo picker uses repo suggestions when available
- [ ] Confirm free-text repo entry works when repo suggestions are unavailable
- [ ] Confirm no latest-message snippet is fabricated
- [ ] Confirm the empty state shows `No sessions yet. Create one above.`
- [ ] Confirm the credentials-missing state shows the Devin setup hint
- [ ] Confirm 401 / 403 shows the rejected-credentials state
- [ ] Confirm 429 shows the rate-limited state and backs off

### Explicit QA items from code

- [ ] Verify v3 `qs` list serialization against a real Devin account
- [ ] Verify Allow/Deny message semantics against a real Devin account

## No-mock / no-sample-data check

- [ ] Confirm no mock, sample, or placeholder data appears in either Debug or Release builds
- [ ] Confirm the shell only shows real Now Playing state or the labeled empty state
- [ ] Confirm the AI Coding module only shows real Devin responses or the labeled empty/error states
