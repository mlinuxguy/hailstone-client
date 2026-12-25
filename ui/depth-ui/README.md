# Depth UI

An add-on interface for Hailstone: the built-in **Modern** interface with a more three-dimensional look.
Panels, bars, buttons, hotbar/HUD tiles and the shared dialog window body draw soft drop shadows, lit top
edges, a smooth gradient sheen that fades into the body, recessed tracks, a recessed chat page and input, and 1-pixel bevels.

Current version: **v1.0.4** — https://github.com/mlinuxguy/hailstone-depth-ui/releases/tag/v1.0.4

v1.0.4 is a performance pass suggested by gennro in review: each light ramp (`T.Ramp`) is now a single
`ui.DrawRectGradient` call instead of one clipped rounded fill per slice, and the option tables `T.Plate`,
`T.Button` and the hotbar/HUD/discipline tiles pass to `T.Glaze` are reused instead of allocated on every
draw. The look is unchanged apart from the ramp edges being square inside the rounded corners.

It is Lua-only. No C++ changes, no rebuild, and no files outside this folder are touched, so it is easy to
try and easy to remove. Everything here is GPLv2, like the rest of Hailstone, and derived from `ui/modern`
at the **v0.7.8-beta** release, so it runs on the released client and asks for no newer APIs (manifest
`min_client 0.7.8-beta`). When the next client release lands the pack will be re-merged with its `ui/modern`.

## Download

The pack is published as a Hailstone add-on: https://github.com/mlinuxguy/hailstone-depth-ui

Grab the ready-made zip from the v1.0.4 release page:

**https://github.com/mlinuxguy/hailstone-depth-ui/releases/tag/v1.0.4** -> `depth-ui-1.0.4.zip`

(The older `depth-ui-test-1` zip on this repo is the first test drop and does not have the gradient
restyle.)

## Install as an add-on (recommended)

1. Start Hailstone and open the **Add-ons** screen from the login screen.
2. Paste **https://github.com/mlinuxguy/hailstone-depth-ui** into the link box and press **Install**.
   (It also appears in the add-on store list.)
3. Log in and pick **Depth UI** under **Interface** (Manage Profiles -> User Interface in Modern).

## Install by hand

1. Locate your Hailstone install folder (the one holding `hailstone.exe`).
2. Unpack `depth-ui-1.0.4.zip` into the `ui` folder inside it, or unzip the release asset into the
   Hailstone **data** folder so that `<data>/ui-addons/depth-ui/ui/depth-ui/ui.ini` exists. From PowerShell
   for the manual route:

   ```powershell
   Expand-Archive -Path .\depth-ui-1.0.4.zip -DestinationPath "C:\path\to\Hailstone\ui"
   ```

   The resulting files must land at `<Hailstone>\ui\depth-ui\ui.ini`; if you get
   `<Hailstone>\ui\depth-ui\depth-ui\ui.ini`, move the inner folder up one level.

   (You can also copy the whole `depth-ui` folder from this repo into `<Hailstone>\ui\`.) You end up with:

   ```
   <Hailstone>/ui/depth-ui/ui.ini
   <Hailstone>/ui/depth-ui/lib/...
   ...
   ```

   Do not merge it into `ui/modern`; it is a separate pack and loads on its own.

## Select

1. Start Hailstone and log in.
2. Open **Interface** and pick **Depth UI** (Manage Profiles -> User Interface in Modern).
3. The interface reloads. If something still looks like old Modern, relog or reopen the windows.

## What to look at

- **Group, Self, Target and the other HUD panels:** drop shadows under the panel, a gradient sheen fading
  from the top edge into the body, lit/dark hairlines on the edges, recessed health/power bars with an
  inner shadow.
- **Hotbuttons / hotbar slots:** filled tiles are raised plates with a lighter slate body, a soft top
  sheen that fades out over the top quarter, a gentle bottom shade and a double top lip; empty slots read
  as sunken insets; hover brightens the rim and pressing sinks the tile a pixel.
- **Actions window and Discipline Window tiles:** the same raised plates, accent-coloured when lit, danger
  coloured when harmful or running down.
- **Dialog windows (Actions, Discipline, bags, ...):** the window body is opaque with a soft sheen fading
  from the top, a shaded fade at the bottom and bright/dark edge lines.
- **Chat window:** the message page and the "Click to chat here" input are sunken wells: a darker body, an
  inner shadow falling from the top edge, a touch of light on the lower inside wall and inverted bevels
  (dark line inside the top, lit line inside the bottom).
- **Buttons and bar fills:** a faded gloss sheen across the top, a bevel line near the bottom and a double
  top lip instead of a hard band.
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

Open **Add-ons**, choose Depth UI and **Remove**, or pick **Modern** and delete the `ui/depth-ui` folder.
Nothing else was modified.

## Files changed from Modern

- `ui.ini` - display name `Depth UI`
- `lib/theme.lua` - depth helpers (`lift`, `ramp`, `T.Lift`, `T.Ramp`, `T.DepthK`, `T.Glaze`, `T.Plate`, `T.Well`)
  and depth-aware panel, bar, well and button painters; `T.Glaze` takes `fade`/`hiSoft` for the graded
  sheen and lips
- `lib/style.lua` - button fill colour, `FrameBorderSize`/`PopupBorderSize` 1
- `lib/hotbar_tiles.lua` - raised hotbar tile painter with gradient sheen and raised/sunken states
- `lib/hudx_tiles.lua` - HUD/action slot tiles use `T.Plate`
- `lib/discipline_window.lua` - discipline tiles use `T.Plate`
- `lib/hud.lua` - dialog window body backdrop, gradient top sheen / bottom shade and edge lines
- `chat.lua` - the chat message page and input field drawn as recessed wells (`T.Well`)

## Feedback

Please report which window or control still looks flat (or looks wrong) with the window name, so the
remaining painters can be wired up. These surfaces are not depth-shaded yet: stock ImGui widgets
mentioned above, and any window that draws its own flat rectangles outside `lib/theme.lua`.
