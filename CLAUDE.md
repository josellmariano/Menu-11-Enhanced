# MSP Menu: notes for Claude Code

MSP Menu is a KDE Plasma 6 application launcher widget (plasmoid), written in QML. It's a
personal fork of [Menu 11 Enhanced](https://github.com/kurojs/Menu-11-Enhanced), which forks
Menu 11 Next and OnzeMenu. Owner: josellmariano. Target: **Plasma 6.6.7** on Ubuntu (Wayland),
KDE Frameworks 6, Qt 6.

The widget ID is `msp.menu` (see `metadata.json`), so it installs alongside the original
Menu 11 Enhanced (`menu.11.enhanced`) without clashing.

## Dev setup and test loop

The installed widget lives at `~/.local/share/plasma/plasmoids/msp.menu`. For development,
point that at this repo so edits are live after a Plasma restart:

```bash
rm -rf ~/.local/share/plasma/plasmoids/msp.menu
ln -s "$(pwd)" ~/.local/share/plasma/plasmoids/msp.menu
```

Then, after each change:

```bash
./scripts/reload.sh   # restarts plasmashell, waits, prints MSP Menu log lines
```

- Restarting Plasma is required for QML changes to load; it doesn't need a logout.
- `plasmashell` started from a terminal logs to stdout/stderr, not the journal, so
  `reload.sh` writes to `~/plasma-log.txt`. Use `grep -a` on it (the log contains binary bytes).
- Warnings like "ConfigGeneral does not have a property called cfg_…Default" are harmless noise
  from the settings page.
- There's no automated test suite. Verify by restarting Plasma, opening the menu, and checking
  the log for `msp.menu` errors. A QML error in any file the menu loads (e.g. `Footer.qml`) stops
  the whole menu from opening, so always check the log after a change.
- Temporary debug output: `console.log("MSPDEBUG …")`, then `grep -a MSPDEBUG ~/plasma-log.txt`.
  Remove these lines before committing.

## Layout of the code (`contents/ui`)

- `main.qml`: the PlasmoidItem. Root model (`rootModel`: row 2 = All applications, sorted and
  flat; rows after 2 = categories), favorites (`globalFavorites`, Kicker's KAStats favorites
  model), drag helper, and **folder storage and logic** (`folders`, `mergeInto`,
  `removeFromFolder`, `ungroupFolder`, `renameFolder`, `appInfo`, `launchApp`). The id `kicker`
  refers to this item and is used throughout the other files.
- `CompactRepresentation.qml`: the panel button; creates the popup with
  `Qt.createQmlObject("MenuRepresentation {}")` (hence "inline:1:1" in error messages).
- `MenuRepresentation.qml`: the popup (`PlasmaCore.Dialog`, id `root`; main item id `rootItem`).
  Search field, SwipeView pages (0 = pinned + app list, 1 = All apps, 2 = search results),
  footer, glass background, accent glow, folder panel, open animation, popup positioning.
- `ItemGridView.qml`: grid used for pinned apps, All apps and search. Drag and drop, live reorder
  preview, folder drop detection, custom hover highlight.
- `ItemGridDelegate.qml`: icon tile (pinned grid); also draws folder tiles.
- `AppListSection.qml`: the Apps list under the pinned grid: A to Z with letter headings, or
  two-pane categories (left list, right apps, thin divider).
- `FolderPanel.qml`: an open folder, shown over the menu next to its tile.
- `Footer.qml`: avatar, name, Home, System Settings, Lock, Log out, Sleep, Restart, Shut down.
- `ConfigGeneral.qml` + `contents/config/main.xml`: settings page and config schema.

## Plasma 6.6 pitfalls already solved (don't reintroduce)

- **Popup size loop / empty popup.** `PlasmaCore.Dialog` resizes its `mainItem`, overriding the
  item's own width/height bindings. Never bind the dialog's size to `rootItem.width/height`
  ("Maximum call stack size exceeded"), and don't give it a fixed size either ("trying to show an
  empty dialog"; the menu collapses to a thin bar). Both sizes come from config-derived
  `rootItem.menuWidth/menuHeight`.
- **`PlasmaCore.Types.SolidBackground` doesn't exist** in Plasma 6 (it's `undefined`). Use
  `PlasmaCore.Dialog.SolidBackground / StandardBackground / NoBackground`.
- **Drag freeze.** On Wayland, starting a drag can deactivate the popup; with
  `hideOnWindowDeactivate` it would hide mid-drag. It's bound to `!kicker.dragSource`, and
  `kicker.dragSource` is set before `dragHelper.startDrag()`.
- **Slow reorder.** Calling `favorites.moveRow()` on every mouse move rewrites saved favorites.
  Reordering only previews (delegate `Translate` transforms via `previewIndex/shownAt`); the
  model moves once, on drop. There's a 250 ms delay before icons make room
  (`reorderDelay`), so the pointer can reach an icon's middle to make a folder.
- **GridView rebuilds its built-in highlight** whenever `currentIndex` is -1 (e.g. between
  icons), so it can't animate. The hover highlight is a plain child Rectangle (`hl`) with a
  160 ms grace timer.
- **Glass.** Most Plasma styles draw popups opaque, but the standard popup background already
  asks KWin for blur. `applyGlass()` hides the theme frame item (opacity 0), which keeps the
  blur and shadow, and `glassTint` draws one even tint over the whole popup, reaching under
  `root.margins`. At 100% (Solid) the theme frame shows as normal.
- **Rounded corners.** `location` is always `PlasmaCore.Types.Floating`: popups attached to a
  panel square off that side. Position is computed separately in `popupPosition()`.
- **`Kirigami.Avatar` isn't available** (it's in kirigami-addons, not installed). The round avatar
  uses `MultiEffect` masking from `QtQuick.Effects`.
- **Hover passes through plain MouseAreas.** Overlays must set `hoverEnabled: true`, or the grid
  underneath takes hover and keyboard focus (see `FolderPanel.qml`).
- **Focus is fragile while a folder is open.** Shift+key in the menu's key handler moves focus to
  search, and other items grab focus too. While a folder is open, `searchField.appendText`,
  `backspace`, Enter and focus changes are all redirected to the folder (`typeText`,
  `backspaceText`, `commitName`, `focusName`), and the name field uses `persistentSelection`.
- **Pinned ids like `preferred://browser`.** Folder contents are stored as desktop file names
  resolved from the pinned item's `url` (`resolveAppId`), not raw pin ids. Folder keys are pin
  ids shortened with `shortId()` (strips `applications:`).

- **Folder changes not showing.** Tiles hold the folder object from `folderFor()`; a `var`
  property given the same object again doesn't notify. `saveFolders()` re-parses `folders`
  so every change hands out fresh objects. Keep changes going through `saveFolders()`.
- **Reading launcher model roles from JS.** Kicker models have no role-by-name getter. The Apps
  list uses a view-less `DelegateModel` (`appSection.appData(cat, row)`) to read `favoriteId`,
  `url`, `description`, `actionList` and so on.
- **Tooltip under a MouseArea.** A hover-enabled MouseArea on top of a `PlasmaCore.ToolTipArea`
  takes the hover and the tooltip never shows. Put the MouseArea inside the ToolTipArea.
- **Pinning from the Apps list.** A dragged list row acts as `kicker.dragSource` (it has a
  `favoriteId`). `ItemGridView.acceptsOutsideDrag()` decides whether the pinned grid takes it
  and opens a gap via the favorites model's `dropPlaceholderIndex`.

## Config keys added in MSP Menu (`main.xml`)

`backgroundOpacity` (0 glass to 100 solid), `glowStrength` (0 to 100), `glowUseAccent`,
`glowColor`, `appListMode` (0 = A to Z, 1 = categories), `pinnedFolders` (JSON:
`{ anchorKey: { name, apps: [desktop ids, anchor app first] } }`).

## Known limits and ideas

- Recent documents was replaced by the Apps list; its code is still in `MenuRepresentation.qml`
  but hidden (`visible: false`). It could become an option again.
- Unpinning a folder's anchor app through its right-click menu would hide the folder (the folder
  tile has no right-click menu, to avoid that). Apps inside a folder can't be dragged within or
  out of the panel yet; there's a "Move out of folder" button instead.
- Glass has no blur on styles or setups where KWin's Blur effect is off.
- Translation scripts in `translate/` still expect Plasma 5 `metadata.desktop` and don't work.
- Upstream PR with just the Plasma 6.6 sizing fix: https://github.com/kurojs/Menu-11-Enhanced/pull/1
- The owner may ask for a `.plasmoid` release: zip `metadata.json` and `contents/` (the zip's
  top level holds them), named e.g. `msp.menu-2.0.0.plasmoid`.

## Working with the owner

- Wording users see in the UI: lead with what the user gets, plain everyday words, no internal
  mechanics, only mention things they've already seen.
- They like to test each change before it's committed: install, restart Plasma, have them look,
  then commit with a clear message and push to `main`.
