# The Settings window

Open it with **Settings…** in the menu bar panel, or in the menu (right-click the icon; ⌘,). It edits the profile you pick, saves as you go, and restarts MWM when you press **Apply and Restart**. The window is always 1080 pt wide and only changes in height (at least 520 pt); every page is laid out for that width, so a page never changes it. The profile files it writes are described in [Profiles](configuration-yaml.md).

## The welcome tour

The first time MWM runs on a Mac (no `~/.mwm` folder, and no `~/.mwm.yml` or Slate file to bring in), a window with five steps opens before anything else: **Welcome** (what MWM does and what the tour covers), **Your screens** (the displays it found, drawn where they sit, with **Detect screens** to look again), **Shortcuts to start** (a few of the shortcuts a new profile has), **Make your own** (the four actions) and **Profiles**, where you name your first profile. Pick a step on the left or use **Next** and **Back**. **Skip tour** closes it and creates nothing; **Open Settings** (on the last step) saves the starting shortcuts, with your screens named, as a profile with that name, makes it the running one and opens this window. It is shown once.

## The sidebar

| Group | Pages | What belongs there |
|---|---|---|
| **Keyboard** | Modifiers, Bindings | Your key groups (like hyper) and every shortcut |
| **Screens** | Displays, Slots | Your screens by name, and named areas of a screen |
| **Options** | General, Advanced, Other aliases | Settings, and any other named value |
| **Other** | Snapshots, Backup, Profiles | Things that are not part of a profile: every profile uses them |

Modifiers, Bindings, Displays, Slots and the pages under Options are saved in the profile you are editing. A number on a page is how many entries it holds (General and Advanced show none).

## The bottom bar

From left to right:

- **The profile button.** It names the profile being edited. Its menu lists every profile (a check on the one being edited, "running" on the one MWM is using) and **Manage profiles…**. When the profile being edited is not the running one, a **not applied** chip says so: MWM switches to it only when you press **Apply and Restart**. Closing the window with an unapplied choice asks first. (Choosing a profile from the menu bar's **Profiles** list is different: it asks, then switches and restarts right away.)
- **The saved state.** *Saved* when the file matches the form. Hover it to see the file.
- **Whether it is valid**, in the middle: errors and warnings, each one clickable to go to the entry it is about.
- **Apply and Restart**, **Save** (⌘S) and **Close** (⌘W). Changes are written as soon as they are valid, so Save only matters for a change that had errors; Apply and Restart saves, makes the chosen profile the running one and restarts MWM.

A page that opens another (a shortcut or a slot being edited) hides the header and bottom bar and has its own bar with **Save** and **Cancel**.

## Bindings

**Map | List** switches the view.

- **Map.** Groups (your modifier sets, and "Custom" for other combinations) are on the left, with **Manage** to open the Modifiers page. The keyboard is colored by what each key does; click a key to see it. **Key colors** under the keyboard explains the colors (move to slot, windows and apps, features, conflict, reserved by macOS, selected group); dashed keys are modifiers. Under it, a card shows *Press* (the keys) and *To* (what it does, with a preview for a slot), with **Edit**, **Remove**, **Add Shortcut** for a free key, a conflict note when two shortcuts share keys, and **New Shortcut**, which is always there.
- **List.** A searchable list with filters by group and action, and a **conflicts** button when keys are used twice.

### The shortcut page

- **Keys** (a card of its own, first): the keys, with **Record** (press them, Esc cancels) and **Pick on map**. A group that matches is saved as `${name}`.
- **Action.** Four cards for the most common actions, each with an icon and a line saying what it does: **Focus app**, **Move to slot**, **Throw to screen** and **Push**. **More actions** opens the rest as a list: Focus window, Resize, Nudge, Save snapshot, Restore snapshot, Window hints, Grid, Switch windows, Relaunch and **Advanced…** (the action as text). A shortcut that uses one of those shows its own card too.
- **The settings of the action** (a second card), with inputs at the right of each row:
  - *Focus app*: a search box over the installed apps, each with its icon. The last row, **Custom app name…**, turns into a text field for any name or command (an app macOS doesn't list opens on it). Clicking an app goes back to the list.
  - *Move to slot*: a search box and a filter (All slots, Presets, Custom, and **Manage slots…**) over the slots, each with a picture, and **Display**: a list with a radio button for each screen, then **Current screen**, and **Manage displays…** under it.
  - *Throw to screen*: **To display** (the list, plus **Next screen** and **Previous screen**), then **Window size** as three cards: *Fill the screen* (`resize`), *Keep its size* (`noresize`) or *Custom size* (`resize:<width>;<height>`, with fields for the two expressions).
  - *Push*: the direction, then **Style** as four cards: *Keep its size* (the default), *Centered*, *Full bar* and *Set thickness*, which adds the thickness with its unit (%, px or 1 of N). Then **Display** (the list, or Current screen), and the result as a small picture with what it writes.
- **Screens.** Move to slot, Throw to screen and Push pick their display from a short **list** with a radio button for each: every screen you named or that is connected, with its size and where it sits (left, right…), then **Current screen** (move and push) or **Next screen** / **Previous screen** (throw). A screen with no name yet is marked *new* and gets a name (the Displays page's suggestion) when the shortcut is saved, and a named screen that isn't connected is marked *not connected*. **Manage displays…** under the list opens the Displays page (asking first if an existing shortcut has unsaved changes).

## Slots

The gallery shows presets and your slots as cards, with a search box. A slot opens in an editor:

- **Name** and, for a new slot, **Mode**: *Simple* (fields) or *Advanced* (a formula).
- **The canvas** shows the slot on a screen. Drag it to move it and drag a handle to resize it; hold **⇧** to keep its proportions and **⌥** to move or resize off the grid. **Preview on** picks the screen shown (your connected displays, then common shapes like 16:9 and 21:9), and **Grid** (Off, 2, 3, 4, 6, 8, 12) sets the lines the slot snaps to.
- **Position, Size and Margins** are blocks with a row for each value: X and Y (with *Center across* and *Center down* switches), Width and Height (in **%** or **px**), and margins in pixels for each edge. Dragging is off while pixels, centering or margins are used.
- In **Advanced** mode, **Formula** (with a help button for the names you can use), **On this screen** (the result in pixels) and **Checks** replace the fields.
- The slot's state ("Name is free · Area is new") is shown in the bottom bar, left of Save.

## Displays

Your screens, one row for each connected screen, in the order they sit. Each row has the name shortcuts use (edit it in place), the screen and its size, how the name finds it (its model, a screen number, or any screen of a size) and what uses it. A screen with no name offers **Name it**, and **Detect Again** names every such screen at once.

- **One name for a screen.** A screen has a single row. If a file also has another name for the same screen (one that finds it by its model, another by its number, say), the other name is shown under it with **Merge into “name”**, which points every shortcut and slot at the screen's own name and removes the extra one. Nothing is merged until you press it.
- **Renaming** a screen changes the name in every shortcut, slot and alias that uses it, and says how many places it changed.
- A connected screen can't be removed. A name found by a screen number has **Use model**, which finds the screen by its model instead, since a number changes when you plug or unplug a screen.
- **Not connected** lists names with no screen on this Mac (from another computer, an import or an example) and how many shortcuts use each. Removing a name that something uses asks which screen they use instead: **Current screen** (the one you are on), which suits moves and pushes, or any other name (a throw needs one, since it has to go somewhere). **Remove unused** clears the names nothing uses.

## Options

**General** holds the everyday settings (startup, windows, window hints, keyboard layout, the file's location); **Advanced** lists every other setting with its default; **Other aliases** holds any other named value used as `${name}`.

## Snapshots, Backup and Profiles

- **Snapshots** saves where every window is and restores it. See [Configuration](configuration-yaml.md#snapshots).
- **Backup** syncs profiles and snapshots with a private GitHub gist (needs a token).
- **Profiles** lists them as cards, with the count and **Add profile** at the top right. **Add profile** asks where it comes from (the running one, a copy of any profile, or a file), then its name with a short summary of what it holds. Once it is made, MWM asks **Use “name” now?**: **Use and Restart** makes it the running profile, restarts MWM and opens Settings again on the Profiles page, where it shows as active; **Not now** keeps what is running. Each card has a big **Activate** button (the running profile shows an **Active** chip instead): it asks, then makes that profile the running one, restarts MWM and reopens Settings on the Profiles page. Next to it, three icon buttons: **Duplicate**, **Rename…** and **Delete** (dimmed for a profile that can't be deleted). To edit a profile without running it, pick it from the profile button in the bottom bar.

## The design system

The window is built from shared parts in `MWMTheme` (colors, spacing, type, radii) and `MWMComponents` (cards, list cards, name fields, option cards, save bar, chips). Hold **⌥** on **Settings…** in the menu (right-click the icon) to open **Design System…**, which shows them all.
