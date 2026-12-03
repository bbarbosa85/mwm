# Roadmap

What is planned but not built yet. Move an item out when it ships.

## Next: two fixes, one commit each

(Done: the alerts that answer, the menu bar profile switch, and the Displays page.)

### 1. A display picker for shortcuts (change)

**Problem.** The screen choice on Move to slot is a plain drop-down labeled "On screen".

**Plan.**
- The label becomes **Display**, and the choice is a row of small cards, one for each connected or named display (a monitor icon with its name and size), plus **Current** (the screen you are on). The same picker serves Throw to screen and Push.
- Sketch a few alternatives first (cards, a mini map of the arrangement, icons in a segmented control), then build the one chosen.
- Builds on the reworked Displays page: it lists the same names, and a display with no name still gets one when the shortcut is saved.

### 2. A welcome on first launch (new)

**Problem.** After installing, nothing says MWM is running: it lives in the menu bar and opens no window.

**Plan.**
- The first time MWM opens with no profile, no `~/.mwm.yml` and no Slate file to bring in, show a welcome window: a few steps (it lives in the menu bar; allow Accessibility; the shortcuts that already work; where Settings is), with **Open Settings** and **Later**.
- Remember that it was shown, and never show it to someone who already has a setup.
- Tests with a temporary home folder: shown when empty, not shown with a profile or a file to import, not shown twice.

## Notarization

Releases are signed but not notarized, so macOS warns on first open. Needs a paid Apple developer membership; also a prerequisite for in-app updates (Sparkle). Until then, "Check for Updates" only tells you a new version exists and opens the download page.

## Smaller items

- A read-only list of the shortcuts macOS keeps, under Advanced.
- Animations for moving windows.
