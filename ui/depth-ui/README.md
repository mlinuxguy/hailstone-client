# Depth UI (test pack)

Depth UI is a copy of the built-in **Modern** interface with a more three-dimensional look: panels, bars,
buttons, hotbar/HUD tiles and the shared dialog window body draw soft drop shadows, lit top edges, gloss
bands, recessed tracks and 1-pixel bevels.

It is Lua-only. No C++ changes, no rebuild, and no files outside this folder are touched, so it is easy to
try and easy to remove. Everything here is GPLv2, like the rest of Hailstone, and derived from `ui/modern`
at the current `main`.

## Download

Grab the ready-made zip from the release page:

**https://github.com/mlinuxguy/hailstone-client/releases/tag/depth-ui-test-1** -> `depth-ui.zip`

The zip contains a single `depth-ui` folder. Unpack it straight into your Hailstone `ui` folder (see
below).

## Install

1. Locate your Hailstone install folder (the one holding `hailstone.exe`).
2. Unpack `depth-ui.zip` into the `ui` folder inside it. Right-click -> Extract All and point the
   destination at `<Hailstone>\ui`, or from PowerShell:

   ```powershell
   Expand-Archive -Path .\depth-ui.zip -DestinationPath "C:\path\to\Hailstone\ui"
   ```

   The resulting files must land at `<Hailstone>\ui\depth-ui\ui.ini`; if you get
   `<Hailstone>\ui\depth-ui\depth-ui\ui.ini`, move the inner folder up one level.

   (You can also copy the whole `depth-ui` folder from this repo into `<Hailstone>\ui\` instead of using
   the zip.) You end up with:

   ```
   <Hailstone>/ui/depth-ui/ui.ini
   <Hailstone>/ui/depth-ui/lib/...
   ...
   ```

   Do not merge it into `ui/modern`; it is a separate pack and loads on its own.

## Select

1. Start Hailstone and log in.
2. Open **Manage Profiles -> User Interface** and pick **Depth UI**.
3. The interface reloads. If something still looks like old Modern, relog or reopen the windows.

## What to look at

- **Group, Self, Target and the other HUD panels:** drop shadows under the panel, a gloss band along the
  top, lit/dark hairlines on the edges, recessed health/power bars with an inner shadow.
- **Hotbuttons / hotbar slots:** filled tiles are raised plates with a shadow, lit top half and gloss; empty
  slots read as sunken insets; hover brightens the rim and pressing sinks the tile a pixel.
- **Actions window and Discipline Window tiles:** the same raised plates, accent-coloured when lit, danger
  coloured when harmful or running down.
- **Dialog windows (Actions, Discipline, bags, ...):** the window body is opaque with a gloss band up top,
  a shaded band at the bottom and bright/dark edge lines.
- Stock ImGui controls (checkboxes, sliders, text fields, dropdowns, scrollbars) keep ImGui's own flat
  look; only buttons and frames pick up the pack's colours and border.

## Tuning the effect

Depth strength is the global `depth_ui_params.k` in `lib/theme.lua`, default `1.0`:

- `0` = flat Modern (the depth layer shrugs off)
- `0.45` = subtle
- `1.0` = default
- `1.4` = strong

Edit the default in `lib/theme.lua` (`depth_ui_params = depth_ui_params or { k = 1.0 }`) and reload.

## Remove

Pick **Modern** (or install a copy of the stock pack), then delete the `ui/depth-ui` folder. Nothing else
was modified.

## Files changed from Modern

- `ui.ini` - display name `Depth UI`
- `lib/theme.lua` - depth helpers (`lift`, `T.Lift`, `T.DepthK`, `T.Glaze`, `T.Plate`) and depth-aware
  panel, bar, well and button painters
- `lib/style.lua` - button fill colour, `FrameBorderSize`/`PopupBorderSize` 1
- `lib/hotbar_tiles.lua` - raised hotbar tile painter
- `lib/hudx_tiles.lua` - HUD/action slot tiles use `T.Plate`
- `lib/discipline_window.lua` - discipline tiles use `T.Plate`
- `lib/hud.lua` - dialog window body backdrop, gloss/shade bands and edge lines

## Feedback

Please report which window or control still looks flat (or looks wrong) with the window name, so the
remaining painters can be wired up. These surfaces are not depth-shaded yet: stock ImGui widgets
mentioned above, and any window that draws its own flat rectangles outside `lib/theme.lua`.
