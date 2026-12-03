# Roadmap

What is planned but not built yet. Move an item out when it ships.

## Next: four fixes, one commit each

Done in this order, because the first needs the confirm popup that now works and the second feeds the third. (The alerts fix has shipped: sheet alerts kept nothing alive, so their buttons had no target.)

### 1. Switching profiles from the menu bar (change)

**Problem.** Choosing a profile in the menu bar's Profiles list only opens Settings on it, "not applied".

**Plan.**
- Choosing another profile asks first: "Switch to *desk* and restart MWM?" with **Switch and Restart** and **Cancel**.
- On confirm: check the profile loads without errors (otherwise say why and stay), make it the active one, restart MWM.
- Settings, when it is open, follows. Choosing the running profile does nothing.
- Tests: the confirm and the cancel paths, and that nothing restarts in tests.

### 2. The Displays page (rework)

**Problems.** Some rows show a role (a model, size and `#n`) and others a bare reference (a number, a size). Renaming a display leaves every shortcut that uses the old name pointing at nothing. A profile can hold displays left by other files (an imported Slate setup, an example) that don't exist on this Mac.

**Plan.**
- One list, one meaning. Connected displays first, each with its name (or **Name it**). Names whose display isn't connected go under **Not connected**, with how many shortcuts use them. Old references (numbers, sizes) are offered as **Convert to a display** instead of living in a second table.
- Renaming changes every place the name is used (shortcuts' screens, `${name}` in aliases, slots and custom actions), and says how many it changed.
- Removing a name that is in use asks first and says where it is used.
- The validator already warns about unknown names; show those on this page too.
- Tests: rename across bindings, aliases and slots; remove in use; convert a number; a profile with leftover displays.

### 3. A display picker for shortcuts (change)

**Problem.** The screen choice on Move to slot is a plain drop-down labeled "On screen".

**Plan.**
- The label becomes **Display**, and the choice is a row of small cards, one for each connected or named display (a monitor icon with its name and size), plus **Current** (the screen you are on). The same picker serves Throw to screen and Push.
- Sketch a few alternatives first (cards, a mini map of the arrangement, icons in a segmented control), then build the one chosen.
- Builds on 2: it lists the same names, and a display with no name still gets one when the shortcut is saved.

### 4. A welcome on first launch (new)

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
