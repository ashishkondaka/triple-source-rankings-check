# MacFold

A menu-bar agent that plays a foldable-phone unfold transition on your Mac
every time you open the lid.

The screen is covered before sleep, so on wake the desktop is hidden behind a
black surface. The moment the lid opens, that surface splits down the middle
and the two halves hinge away, uncovering your desktop underneath — crease
flash, edge highlight, shading and all.

## Status

Written and reviewed, but **not yet compiled on a Mac** — it was authored in a
Linux container with no Swift toolchain. Build it with `make app` and expect to
fix the odd compiler complaint on the first run.

## "System app or extension?"

A *system extension* is the wrong shape for this — those are DriverKit,
NetworkExtension, EndpointSecurity and friends, and none of them can draw on
screen. What this is instead:

- a normal `.app` with `LSUIElement`, so it lives in the menu bar with no Dock
  icon,
- registered as a login item so it starts with the session,
- drawing through a borderless, click-through window at
  `CGShieldingWindowLevel()` — above ordinary windows and full-screen apps.

That is as close to "system-wide" as an app can get without kernel-level
privileges, and it needs **no TCC permissions at all**: nothing is
screen-recorded and no accessibility access is requested. The transition is a
real reveal of the desktop, not a captured picture of it.

## Build and install

Requires macOS 13+ and Xcode command line tools (`xcode-select --install`).

```sh
make app        # builds build/MacFold.app
make preview    # builds, plays the transition once, quits
make install    # copies to /Applications and launches it
```

`UNIVERSAL=1 ./scripts/build_app.sh` builds an arm64 + x86_64 binary.

The app is ad-hoc signed. Built locally that's fine; if you copy the bundle to
another Mac, Gatekeeper will quarantine it (right-click → Open once, or
`xattr -dr com.apple.quarantine /Applications/MacFold.app`).

After launching, open the menu-bar item and turn on **Open at login**. If
`SMAppService` refuses (it wants a stable location and a bundle identity), use
the LaunchAgent instead:

```sh
cp scripts/com.macfold.MacFold.plist ~/Library/LaunchAgents/
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/com.macfold.MacFold.plist
```

## Menu options

| Item | What it does |
| --- | --- |
| Play transition now | Runs it on demand — useful for tuning |
| Remove overlay | Panic button: drops the overlay and clears pending triggers |
| Play on lid open | Master switch |
| Style | `Unfold open` (halves hinge outward) or `Crease flatten` (creased screen settles flat) |
| Speed | 0.8s / 1.15s / 1.6s |
| Only when the lid opens | Off = also plays on keyboard/power-button wakes |
| Cover screen on sleep | Off = no pre-cover, so the desktop flashes for a frame before the fold |
| Open at login | `SMAppService` login item |

## How lid detection works

`LidMonitor` subscribes to general interest on `IOPMrootDomain` and re-reads the
`AppleClamshellState` registry property whenever anything fires, rather than
decoding power-management message subtypes (those are C macros that Swift does
not import, and the numbering is not something to bet on). Wake notifications
from `NSWorkspace` are used as a second signal, and the property is re-read a
few times after a wake because it can lag the notification.

If the machine publishes no clamshell state at all, the menu says so and the
app falls back to plain wake events.

## Known behaviour

- **Locked screen.** The login window sits above every level an app can reach,
  so if your Mac locks on sleep the transition is held and plays the instant you
  unlock, not while the password field is up. If nothing unlocks within five
  minutes the overlay is dropped.
- **Failsafes.** A wake that turns out not to be a lid open drops the overlay
  after 12 seconds; a transition that somehow stalls is torn down 4 seconds past
  its duration. The overlay is click-through the whole time, so input still
  reaches whatever is underneath.
- **Multiple displays.** Every display gets its own window and its own crease,
  animated in sync.
- **External keyboard wakes in clamshell mode** count as lid-closed and are
  skipped by default.

## Tuning the animation

Everything lives in `Sources/MacFold/FoldScene.swift`:

- `angles(for:)` — the hinge sweep, including the small counter-flex before the
  halves swing open.
- `play(style:duration:)` — the opacity/shade/glow tracks and their key times.
- `layout(size:style:)` — perspective depth (`m34`), crease width, glow width,
  and which edge the panels hinge around.

## Uninstall

```sh
./scripts/uninstall.sh
```
