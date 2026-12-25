-- The modern UI's look: colours, and the drawing pieces every window is made of (panels, bars, icons, text with a
-- shadow, hit boxes). Everything is drawn in screen coordinates; sizes are design pixels times the window's scale s.
--
--   local T = dofile("lib/theme.lua")
--   T.Panel(x0, y0, x1, y1, s)
--   T.Bar("player.hp", x0, y0, x1, y1, s, fraction, T.color.hp, { text = "1200 / 1500" })

local API = hs.UI
local T = {}

-- ---------------------------------------------------------------- colours
-- { r, g, b, a } each, from the palette the player picked (lib/palettes.lua: the tokens and what each is for). Bars use
-- a colour and a darker shade of it for the gradient's bottom.
-- One table for every script (each dofile of this file makes a new copy of the rest): a palette is put into it in
-- place, every colour table keeping its identity, so windows that hold T.color.text and the like see the change at
-- once, without a restart.
-- The palettes themselves (pure data, which nothing changes) are loaded once for each folder's globals, like the
-- settings cache below: run again at every import they were half the pack's live heap (hundreds of copies).
local PALETTES = rawget(_G, "modern_palettes")
if not PALETTES then
  PALETTES = dofile("lib/palettes.lua")
  modern_palettes = PALETTES
end
modern_colors = modern_colors or {}
T.color = modern_colors
local C = T.color

-- Read the native palette on every draw that uses it so a kept window tracks edits.
local classColors = {}
function T.ClassColor(classId)
  local read = API.settings and API.settings.ClassColor
  if not read or not classId then return nil end
  local r, g, b = read(classId)
  if not r then return nil end
  local color = classColors[classId]
  if not color then
    color = { 0, 0, 0, 1 }
    classColors[classId] = color
  end
  color[1], color[2], color[3] = r, g, b
  return color
end

-- An empty options table, for the pieces called without one (none of them keeps or changes it).
local NO_OPTS = {}
T.NO_OPTS = NO_OPTS

-- ---------------------------------------------------------------- settings
-- Each folder has its own settings. An add-on's globals fall back to the pack's, so take only the cache
-- in this environment. The host moves ui.StateRevision on every changed setting, including mid-frame writes.
-- The tables are kept from frame to frame, each key stamped with the revision it was read at: a table made anew each
-- frame grew again as the windows asked for their keys, about 6 KB of garbage a frame. Past MAX_SETTING_KEYS keys
-- (a script asking for ever new ones) they start afresh.
local MAX_SETTING_KEYS = 1024
local settings = rawget(_G, "modern_settings")
if not settings then
  local _, owner = ui.StateRevision(true)
  settings = { owner = owner, values = {}, seen = {}, count = 0 }
  modern_settings = settings
end

-- (Kept until a setting, an option or another script action may have changed it: ui.StateRevision, which unlike the
-- frame count does not make every window drawn on each refresh of a cached HUD.)
function T.Setting(key)
  local revision, owner = ui.StateRevision(true)
  -- ui.base_window() runs the pack's closure with the covering add-on's settings.
  if owner ~= settings.owner then return ui.GetSetting(key) end
  local seen = settings.seen
  local at = seen[key]
  if at ~= revision then
    if at == nil then
      if settings.count >= MAX_SETTING_KEYS then
        seen = {}
        settings.seen, settings.values, settings.count = seen, {}, 0
      end
      settings.count = settings.count + 1
    end
    settings.values[key] = ui.GetSetting(key) or false -- (false: no value; nil is not kept in a table)
    seen[key] = revision
  end
  return settings.values[key] or nil
end

-- The colours of palette `id` (its base's, then its own).
local function paletteColors(id)
  local byId = {}
  for _, p in ipairs(PALETTES.list) do byId[p.id] = p end
  local function resolve(p, out)
    if not p then return out end
    if p.base then resolve(byId[p.base], out) end
    for k, v in pairs(p.colors or {}) do out[k] = v end
    return out
  end
  return resolve(byId[id] or byId[PALETTES.default], {})
end

-- The colour-vision mode's colours (lib/palettes.lua colourVision) for the client option colour_vision, nil for off
-- or a host without it.
local function colourVision()
  local settings = API and API.settings
  local v = settings and settings.Option and settings.Option("colour_vision")
  local mode = type(v) == "number" and PALETTES.colourVisionModes and PALETTES.colourVisionModes[v + 1]
  return mode and PALETTES.colourVision and PALETTES.colourVision[mode], v
end

local function applyPalette(id)
  local colors = paletteColors(id)
  local over, mode = colourVision()
  for k, v in pairs(over or {}) do
    if colors[k] then colors[k] = v end
  end
  for k, v in pairs(colors) do
    local c = C[k]
    if not c then c = {} C[k] = c end
    c[1], c[2], c[3], c[4] = v[1], v[2], v[3], v[4] or 1
  end
  modern_colour_vision = mode
  modern_palette = id
  modern_palette_gen = (modern_palette_gen or 0) + 1 -- what was worked out from the colours (lib/style.lua) is redone
end

-- The palette in use, the list to pick from, and picking one (saved as the setting `palette`; Options shows these
-- through the global ui_palette, which every pack's theme sets up the same way).
T.palettes = PALETTES
function T.Palette() return modern_palette end

-- Window-specific palettes use the same tokens and colour-vision overlay without changing the rest of the HUD.
modern_window_colors = modern_window_colors or {}
local windowColors = modern_window_colors
function T.WindowColors(id)
  if not id or id == "" or id == modern_palette then return nil end
  local entry = windowColors[id]
  if not entry then
    entry = { colors = {} }
    windowColors[id] = entry
  end
  if entry.generation ~= modern_palette_gen then
    local colors = paletteColors(id)
    local mode = type(modern_colour_vision) == "number" and PALETTES.colourVisionModes[modern_colour_vision + 1]
    local over = mode and PALETTES.colourVision[mode]
    for key, value in pairs(colors) do entry.colors[key] = over and over[key] or value end
    entry.generation = modern_palette_gen
  end
  return entry.colors
end

function T.SetPalette(id)
  ui.SetSetting("palette", id)
  applyPalette(id)
end
-- The colour-vision mode changed (Options): the palette's colours laid out again under it, when it differs from the
-- one applied.
function T.RefreshColourVision()
  local _, mode = colourVision()
  if mode ~= modern_colour_vision then applyPalette(modern_palette or PALETTES.default) end
end
if not modern_palette then applyPalette(ui.GetSetting("palette") or PALETTES.default) end
ui_palette = ui_palette or {
  list = function() return PALETTES.list end,
  current = function() return modern_palette end,
  set = function(id) T.SetPalette(id) end,
}

-- Testing: test.palette.cycle=<seconds> in ui/settings/modern.txt shows each palette in turn for that long (for
-- screenshots of every palette in one run); each change is logged.
function T.TestPaletteCycle()
  local every = tonumber(T.Setting("test.palette.cycle") or "")
  if not every or every <= 0 then return end
  local n = #PALETTES.list
  local id = PALETTES.list[math.floor(ui.GetTime() / every) % n + 1].id
  if id ~= modern_palette then
    applyPalette(id)
    ui.Log("modern ui: palette " .. id)
  end
end

local function unpack4(c, a) return c[1], c[2], c[3], (a or 1) * (c[4] or 1) end
T.rgba = unpack4

-- ---------------------------------------------------------------- depth (the Depth UI pack's 3D look)
-- The painters below are Modern's; depth lights them: plates and bars get a drop shadow, a shaded lower body and a
-- lit upper body, a gloss band, a bright bevel hairline along the top edge and a dark one along the bottom; wells
-- sink instead. One shared number tunes it for every script: depth_ui_params.k (0 is flat Modern, 1 this pack's
-- look, 1.4 strong). Set it from any script (or the console) to taste.
depth_ui_params = depth_ui_params or { k = 1.0 }
local DEPTH = depth_ui_params

local function depthClamp(v) if v < 0 then return 0 elseif v > 1 then return 1 end return v end

-- A palette colour lit (t > 0, toward white) or shaded (t < 0, toward black), its alpha scaled by am.
local function lift(c, t, am)
  local r, g, b = c[1], c[2], c[3]
  if t >= 0 then
    r = r + (1 - r) * t; g = g + (1 - g) * t; b = b + (1 - b) * t
  else
    r = r * (1 + t); g = g * (1 + t); b = b * (1 + t)
  end
  return r, g, b, depthClamp((c[4] or 1) * (am or 1))
end

T.Lift = lift
function T.DepthK() return DEPTH.k end

-- A vertical light ramp over a rounded tile: one gradient fill from alpha aTop at ya to aBot at yb. The gradient
-- primitive cannot round its corners, so a band that touches the tile's top (or bottom) edge is inset there
-- enough that its ends stay inside the rounded shoulders. (The old `steps` argument is ignored.)
local function ramp(x0, y0, x1, y1, rad, s, ya, yb, cr, cg, cb, aTop, aBot)
  if yb - ya < 0.5 then return end
  if aTop <= 0.002 and aBot <= 0.002 then return end
  local top, bot = ya <= y0 + 0.5, yb >= y1 - 0.5
  local inset = (top or bot) and rad * 0.3 or 0
  ui.DrawRectGradient(x0 + inset, top and ya + inset * 0.5 or ya, x1 - inset, bot and yb - inset * 0.5 or yb,
    cr, cg, cb, aTop, cr, cg, cb, aBot)
end

-- (exposed for hud.lua's dialog face)
T.Ramp = ramp

-- The options tables T.Plate and T.Button hand T.Glaze, reused so a draw allocates nothing.
local plateGlaze, buttonGlaze = {}, {}

-- The lit top sheen and shaded bottom laid over a tile that paints its own picture (a hot button's icon stays
-- visible under it). opts: gloss (white alpha at the top edge, fading out over `fade` of the height, default
-- 0.27), shade (black alpha at the bottom edge, ramping up over the bottom 30%), hi (top hairline), hiSoft (a
-- fainter second line under it, the glassy lip), lo (bottom hairline), all 0..1. Used by T.Plate and the hotbar.
function T.Glaze(x0, y0, x1, y1, rad, s, opts)
  opts = opts or NO_OPTS
  local h = math.max(1, y1 - y0)
  local gloss, shade = opts.gloss or 0, opts.shade or 0
  if gloss > 0 then
    local fade = math.max(math.min(h * (opts.fade or 0.27), 64 * s), 2 * s)
    ramp(x0, y0, x1, y1, rad, s, y0, y0 + fade, 1, 1, 1, gloss, 0)
  end
  if shade > 0 then
    local band = math.max(h * 0.30, 2 * s)
    ramp(x0, y0, x1, y1, rad, s, y1 - band, y1, 0, 0, 0, 0, shade)
  end
  local t = math.max(0.7 * s, 0.7)
  if (opts.hi or 0) > 0 then
    ui.DrawLine(x0 + rad, y0 + 0.5 * s, x1 - rad, y0 + 0.5 * s, 1, 1, 1, opts.hi, t)
    if (opts.hiSoft or 0) > 0 then
      ui.DrawLine(x0 + rad, y0 + 1.7 * s, x1 - rad, y0 + 1.7 * s, 1, 1, 1, opts.hiSoft, t)
    end
  end
  if (opts.lo or 0) > 0 then ui.DrawLine(x0 + rad, y1 - 0.5 * s, x1 - rad, y1 - 0.5 * s, 0, 0, 0, opts.lo, t) end
end

-- A raised plate for text tiles (the Actions window's buttons, the Discipline Window's slots): a drop shadow, a
-- dark slate body lit by a smooth sheen at the top (no hard band), shaded at the bottom, with a bright thin lip
-- and bevel hairlines. base is a palette colour; opts: colors (the palette to take shadow from), alpha, hovered
-- (lightens the sheen and lip), pressed (sinks a pixel and inverts the bevel).
-- Returns the press offset dy (0 unless pressed). With depth off (k = 0) it draws the plain fill at `fill`.
function T.Plate(x0, y0, x1, y1, rad, s, base, opts)
  opts = opts or NO_OPTS
  local c = opts.colors or T.color
  local k = depthClamp(DEPTH.k)
  local a = opts.alpha or 1
  local pressed, hovered = opts.pressed, opts.hovered
  local dy = (pressed and 1 or 0) * s
  if k > 0 then
    local shc = c.shadow or T.color.shadow
    local sh = ((shc and shc[4]) or 0.35) * k * a
    if not pressed then
      ui.DrawRectFilled(x0, y0 + 2 * s, x1, y1 + 3 * s, 0, 0, 0, 0.50 * sh, rad + s)
      ui.DrawRectFilled(x0 + 0.5 * s, y0 + s, x1 - 0.5 * s, y1 + 1.6 * s, 0, 0, 0, sh, rad)
    end
    local r, g, b, aa = lift(base, pressed and -0.42 or -0.18, a)
    ui.DrawRectFilled(x0, y0 + dy, x1, y1 + dy, r, g, b, aa, rad)
    local gl = plateGlaze
    gl.gloss = (pressed and 0.04 or (hovered and 0.28 or 0.24)) * k * a
    gl.fade = 0.27
    gl.shade = (pressed and 0.04 or 0.10) * k * a
    gl.hi = (pressed and 0.06 or (hovered and 0.66 or 0.55)) * k * a
    gl.hiSoft = (pressed and 0 or 0.15) * k * a
    gl.lo = 0.32 * a
    T.Glaze(x0, y0 + dy, x1, y1 + dy, rad, s, gl)
    return dy
  end
  local fill = opts.fill or 0.05
  if pressed then fill = fill + 0.10 elseif hovered then fill = fill + 0.06 end
  ui.DrawRectFilled(x0, y0, x1, y1, base[1], base[2], base[3], fill, rad)
  return 0
end

-- The mouse's state, one for every script (each dofile of this file makes a new copy of the rest).
modern_mouse = modern_mouse or { rightTaken = false, rightPress = nil, pickedUp = false }
local mouse = modern_mouse

-- A right click a piece used for itself (a buff removed, a gem forgotten): the window's menu does not open.
function T.TakeRightClick() mouse.rightTaken = true end
function T.RightClickTaken() return mouse.rightTaken end
function T.ResetRightClick() mouse.rightTaken, mouse.altRightTaken = false, false end
-- An Alt right click a piece used for itself (a list row whose window takes it): not even Alt opens the frame menu.
function T.TakeAltRightClick() mouse.rightTaken, mouse.altRightTaken = true, true end
function T.AltRightClickTaken() return mouse.altRightTaken == true end

-- clicked = T.Hit(id, x0, y0, x1, y1 [, overlap])   -- an invisible button over a screen rectangle (then
-- ui.IsItemHovered, ...). overlap (default true) lets a later item lie over this one. A piece that lies over the
-- frame's own drag handle (a buff icon) passes false: ImGui hovers an overlapping item only once the frame before
-- hovered it too, so with true the first click on it would go to the frame.
-- (Hit boxes are ImGui items, placed relative to the current window.)
function T.Hit(id, x0, y0, x1, y1, overlap)
  ui.SetCursorScreenPos(x0, y0) -- includes both axes of a scrolling child
  if overlap ~= false then ui.SetNextItemAllowOverlap() end
  return ui.InvisibleButton(id, math.max(x1 - x0, 1), math.max(y1 - y0, 1))
end

-- ---------------------------------------------------------------- text
-- The EQ UI fonts (1..6: 10, 12, 13, 14, 16, 20 pixels at UI scale 1); the window's font scale applies.
T.font = { tiny = 2, small = 3, normal = 5, large = 6, huge = 6 }

-- A font argument: a T.font number, or { number, px } for that font's face at px design pixels (Hailstone's
-- player-chosen sizes).
local function pushFont(font)
  if type(font) == "table" then ui.PushFont(font[1], font[2]) else ui.PushFont(font or T.font.normal) end
end

function T.TextSize(text, font)
  pushFont(font)
  local w, h = ui.CalcTextSize(text)
  ui.PopFont()
  return w, h
end

-- Text with a soft shadow, readable over bars and the world. align: "left" (default), "center", "right" (x is
-- then the centre or the right edge); shadow: its colour (the palette's textShadow). Returns its width and height.
-- (T.Text in the font pushed now)
local function drawText(x, y, text, color, align, alpha, shadow)
  local w, h = ui.CalcTextSize(text)
  if align == "center" then x = x - w / 2 elseif align == "right" then x = x - w end
  x, y = math.floor(x + 0.5), math.floor(y + 0.5)
  local a = alpha or 1
  local sh = shadow or C.textShadow
  ui.DrawText(x + 1, y + 1, sh[1], sh[2], sh[3], sh[4] * a, text)
  local r, g, b, ca = unpack4(color or C.text, a)
  ui.DrawText(x, y, r, g, b, ca, text)
  return w, h
end

function T.Text(x, y, text, color, font, align, alpha, shadow)
  if not text or text == "" then return 0, 0 end
  pushFont(font)
  local w, h = drawText(x, y, text, color, align, alpha, shadow)
  ui.PopFont()
  return w, h
end

-- The text cut to `width` with "...": the longest start of it that fits with the dots, cut between characters (a
-- UTF-8 character is never split), at least its first character. Found by halving: a cut's width only grows with
-- its length.
local function continuation(b) return b ~= nil and b >= 0x80 and b < 0xC0 end
function T.Fit(text, width, font)
  pushFont(font)
  local w = ui.CalcTextSize(text)
  if w > width then
    local len = #text
    local first = 1 -- the end of the first character: the shortest cut
    while first < len and continuation(text:byte(first + 1)) do first = first + 1 end
    -- the longest n in first + 1 .. len - 1 whose cut (n back to a character's end) fits, else first
    local best, lo, hi = first, first + 1, len - 1
    while lo <= hi do
      local mid = (lo + hi) // 2
      local n = mid
      while n > first and continuation(text:byte(n + 1)) do n = n - 1 end
      if ui.CalcTextSize(text:sub(1, n) .. "...") <= width then
        best, lo = n, mid + 1
      else
        hi = mid - 1
      end
    end
    text = text:sub(1, best) .. "..."
  end
  ui.PopFont()
  return text
end

-- ---------------------------------------------------------------- panels
-- A rounded translucent panel with a soft shadow, a lighter top edge and a hairline border. opts: alpha, radius,
-- glow = { r, g, b, a } (an outer ring: auto attack, the target), glowWidth (the ring's width in design pixels,
-- default 1.5; wider adds a soft halo outside it), opaque (the dialogs' solid fill).
function T.Panel(x0, y0, x1, y1, s, opts)
  opts = opts or NO_OPTS
  local k = DEPTH.k
  local a = opts.alpha or 1
  local rad = (opts.radius or 7) * s
  local sh, ink = C.shadow, C.ink
  local h = y1 - y0
  -- Drop shadow: a wide soft pass below the plate, then a tighter dark one just under it (depth).
  ui.DrawRectFilled(x0 + 1 * s, y0 + 4 * s, x1 + 1 * s, y1 + 5 * s, 0, 0, 0, 0.55 * (sh[4] or 0.35) * k * a, rad + 2 * s)
  ui.DrawRectFilled(x0, y0 + 2 * s, x1, y1 + 3 * s, sh[1], sh[2], sh[3], 0.85 * (sh[4] or 0.35) * a, rad)
  local r, g, b, pa = unpack4(C.panel, a)
  if opts.opaque then pa = 0.97 * a end
  ui.DrawRectFilled(x0, y0, x1, y1, r, g, b, pa, rad)
  -- Gloss: the top of the plate lit by panelTop, fading smoothly into the panel body (no hard seam).
  local band = math.min(h * 0.42, 40 * s)
  if band > 1 and k > 0 then
    local tr, tg, tb, ta = unpack4(C.panelTop, 0.85 * a * depthClamp(k))
    ramp(x0, y0, x1, y1, rad, s, y0, y0 + band, tr, tg, tb, ta, 0, 12)
  end
  -- Bevel: a bright hairline inside the top edge, a dark one inside the bottom edge.
  ui.DrawLine(x0 + rad, y0 + 1.2 * s, x1 - rad, y0 + 1.2 * s, ink[1], ink[2], ink[3], 0.32 * k * a, 1)
  ui.DrawLine(x0 + rad, y1 - 1.2 * s, x1 - rad, y1 - 1.2 * s, 0, 0, 0, 0.55 * k * a, 1)
  -- Outline: a dark keyline, then the palette's hairline border.
  ui.DrawRect(x0, y0, x1, y1, 0, 0, 0, depthClamp(0.55 * k) * a, rad, 1)
  r, g, b, pa = unpack4(C.border, a)
  ui.DrawRect(x0, y0, x1, y1, r, g, b, pa, rad, 1)
  if opts.glow then
    r, g, b, pa = unpack4(opts.glow, a)
    local gw = (opts.glowWidth or 1.5) * s
    ui.DrawRect(x0 - gw, y0 - gw, x1 + gw, y1 + gw, r, g, b, pa, rad + gw, gw)
    if gw > 1.5 * s then
      local ho = gw * 2.5 -- a 2 * gw stroke flush outside the ring (strokes straddle their line)
      ui.DrawRect(x0 - ho, y0 - ho, x1 + ho, y1 + ho, r, g, b, pa * 0.3, rad + ho, gw * 2)
    end
  end
end

-- A sunken box: the chat's page and its input, and any field that should read as cut into the panel rather than
-- sitting on it. The opposite lighting to T.Panel/T.Plate: the body is a shade darker than the panel, a black
-- inner shadow falls from the top edge down the back wall (a second, tighter pass right under the lip), the lower
-- inside wall catches light, the bevels are inverted (dark hairline inside the top, lit one inside the bottom) and
-- a faint lit line hugs the bottom edge outside the opening. base is a palette colour; opts: alpha.
-- With depth off (k = 0) it draws the plain fill.
function T.Well(x0, y0, x1, y1, rad, s, base, opts)
  opts = opts or NO_OPTS
  local k = depthClamp(DEPTH.k)
  local a = opts.alpha or 1
  local h = y1 - y0
  if k <= 0 or h < 3 then
    local r, g, b, ba = unpack4(base, a)
    ui.DrawRectFilled(x0, y0, x1, y1, r, g, b, ba, rad)
    return
  end
  -- Body: the palette colour sunk a shade below the panel around it.
  local br, bg, bb, ba = lift(base, -0.32 * k, a)
  ui.DrawRectFilled(x0, y0, x1, y1, br, bg, bb, ba, rad)
  -- Inner shadow from the top edge, fading down the back wall; then a tighter pass tucked under the lip.
  local kh = math.max(math.min(h * 0.50, 30 * s), 2 * s)
  ramp(x0, y0, x1, y1, rad, s, y0, y0 + kh, 0, 0, 0, 0.55 * k * a, 0, 12)
  ramp(x0, y0, x1, y1, rad, s, y0, y0 + math.max(math.min(h * 0.16, 8 * s), 1.5 * s), 0, 0, 0, 0.28 * k * a, 0, 6)
  -- Light catching the lower inside wall.
  local lb = math.max(math.min(h * 0.28, 14 * s), 2 * s)
  ramp(x0, y0, x1, y1, rad, s, y1 - lb, y1, 1, 1, 1, 0, 0.09 * k * a, 10)
  -- Inverted bevels: dark hairline (and a fainter echo) inside the top edge, lit one inside the bottom edge.
  local t = math.max(0.7 * s, 0.7)
  ui.DrawLine(x0 + rad, y0 + 1.0 * s, x1 - rad, y0 + 1.0 * s, 0, 0, 0, 0.65 * k * a, t)
  ui.DrawLine(x0 + rad, y0 + 2.2 * s, x1 - rad, y0 + 2.2 * s, 0, 0, 0, 0.26 * k * a, t)
  ui.DrawLine(x0 + rad, y1 - 1.0 * s, x1 - rad, y1 - 1.0 * s, 1, 1, 1, 0.16 * k * a, t)
  -- Outer lip: the panel's edge below the opening catches a faint light; the keyline holds the shape.
  ui.DrawLine(x0 + rad, y1 + 0.8 * s, x1 - rad, y1 + 0.8 * s, 1, 1, 1, 0.10 * k * a, t)
  ui.DrawRect(x0, y0, x1, y1, 0, 0, 0, depthClamp(0.55 * k) * a, rad, 1)
  local kr, kg, kb, ka = unpack4(C.border, a)
  ui.DrawRect(x0, y0, x1, y1, kr, kg, kb, ka, rad, 1)
end

-- ---------------------------------------------------------------- bars
-- Displayed values ease toward the real one, and a lost part lingers as a pale "trail" before it drains, so a hit
-- is easy to read. Keyed by the bar's id.
local shown, trail, trailHold = {}, {}, {}

local function eased(key, target)
  local v, t0 = shown[key], trail[key]
  -- Settled: no clock read, so a cached HUD can keep the window while its bars stand still (docs/dev-ui.md).
  if v == target and t0 == target then return v, target end
  local now = ui.GetTime()
  if v == nil or math.abs(v - target) > 0.5 then v = target end
  local fps = ui.GetIO().fps
  local dt = math.min(fps > 0 and 1 / fps or 0.016, 0.1)
  v = v + (target - v) * math.min(1, dt * 14)
  if math.abs(v - target) < 0.001 then v = target end
  shown[key] = v
  local t = trail[key] or target
  if target >= t then
    t, trailHold[key] = target, nil
  else
    trailHold[key] = trailHold[key] or now + 0.45
    if now > trailHold[key] then t = math.max(target, t - dt * 0.6) end
  end
  trail[key] = t
  return v, t
end
-- A bar that now shows something else (the target's health after a switch) starts where it stands, with no trail.
function T.BarReset(key)
  shown[key], trail[key], trailHold[key] = nil, nil, nil
end

-- T.Bar(key, x0, y0, x1, y1, s, fraction, color, opts)   fraction nil: an empty track
-- opts: text (left, inside), right (right, inside), center, font, noTrail, radius, alpha, fillAlpha, track, trackAlpha
function T.Bar(key, x0, y0, x1, y1, s, fraction, color, opts)
  opts = opts or NO_OPTS
  local a = opts.alpha or 1
  local fa = a * (opts.fillAlpha or 1)
  local h = y1 - y0
  local rad = math.min(opts.radius and opts.radius * s or h / 2, h / 2, (x1 - x0) / 2)
  local track = opts.track or C.inset
  local k = DEPTH.k
  local ta = a * (opts.trackAlpha or 1)
  -- Recessed track: shaded inset body, an inner shadow over its top, a lit lip along its bottom edge (depth).
  ui.DrawRectFilled(x0 - 1 * s, y0 - 1 * s, x1 + 1 * s, y1 + 1 * s, C.ink[1], C.ink[2], C.ink[3], 0.10 * k * a, rad + 1 * s)
  local tr, tg, tb, taa = lift(track, -0.30, ta)
  ui.DrawRectFilled(x0, y0, x1, y1, tr, tg, tb, taa, rad)
  local depthBand = h * 0.6
  if depthBand >= 1 and k > 0 then
    for i = 1, 3 do
      ui.PushClipRect(x0, y0, x1, y0 + depthBand * i / 3, true)
      ui.DrawRectFilled(x0, y0, x1, y1, 0, 0, 0, 0.11 * k * ta, rad)
      ui.PopClipRect()
    end
  end
  if fraction then
    fraction = math.max(0, math.min(1, fraction))
    local v, t = eased(key, fraction)
    if opts.noTrail then v, t = fraction, fraction end
    local w = x1 - x0
    if t > v + 0.002 then
      ui.DrawRectFilled(x0, y0, x0 + math.max(w * t, rad * 2), y1, 1, 0.92, 0.85, 0.55 * fa, rad)
    end
    if v > 0.001 then
      local fx = x0 + math.max(w * v, math.min(rad * 2, w))
      local r, g, b = color[1], color[2], color[3]
      local pad = math.min(1 * s, h * 0.2)
      -- The fill sits inside the track: a shaded body, a soft sheen fading down from the top (not a hard band),
      -- a dark bevel line along its bottom edge (depth).
      ui.DrawRectFilled(x0 + pad, y0 + pad, fx - pad, y1 - pad, r * 0.72, g * 0.72, b * 0.72, fa, rad)
      if fx - x0 > 2 * pad then
        if k > 0 then
          local fy0, fy1 = y0 + pad, y1 - pad
          ramp(x0 + pad, fy0, fx - pad, fy1, rad, s, fy0, fy0 + math.max((fy1 - fy0) * 0.55, 2 * s),
            1, 1, 1, 0.30 * fa * depthClamp(k), 0)
        end
        ui.DrawLine(x0 + rad, y1 - 1.6 * s, fx - rad, y1 - 1.6 * s, 0, 0, 0, 0.42 * k * fa, 1)
      end
    end
  end
  ui.DrawRect(x0, y0, x1, y1, 0, 0, 0, depthClamp(0.42 * k + 0.10) * a, rad, 1)
  ui.DrawLine(x0 + rad, y1 - 1.2 * s, x1 - rad, y1 - 1.2 * s, C.ink[1], C.ink[2], C.ink[3], 0.16 * k * a, 1)
  local font = opts.font or T.font.small
  if opts.text or opts.right or opts.center then
    ui.PushFont(font) -- (one push for the line's height and the texts)
    local _, th = ui.CalcTextSize("Ag")
    local ty = y0 + (h - th) / 2
    ui.PushClipRect(x0, y0, x1, y1, true)
    -- (in the palette's bar text colour, light on every palette: the fills are saturated)
    local tc, sh = opts.textColor or C.barText, C.barShadow
    local t, r, c = opts.text, opts.right, opts.center
    if t and t ~= "" then drawText(x0 + 6 * s, ty, t, tc, nil, a, sh) end
    if r and r ~= "" then drawText(x1 - 6 * s, ty, r, tc, "right", a, sh) end
    if c and c ~= "" then drawText((x0 + x1) / 2, ty, c, tc, "center", a, sh) end
    ui.PopClipRect()
    ui.PopFont()
  end
end

-- ---------------------------------------------------------------- icons
-- An icon tile: a dark rounded well, the icon, a ring in `ring` colour. Returns whether an icon was drawn.
function T.Icon(x0, y0, size, s, tex, u0, v0, u1, v1, ring, opts)
  opts = opts or NO_OPTS
  local x1, y1 = x0 + size, y0 + size
  local rad = (opts.radius or 5) * s
  local a = opts.alpha or 1
  ui.DrawRectFilled(x0, y0, x1, y1, C.inset[1], C.inset[2], C.inset[3], 0.85 * (opts.wellAlpha or 1), rad)
  if tex then
    local p = 1.5 * s
    ui.DrawImage(tex, x0 + p, y0 + p, x1 - p, y1 - p, u0, v0, u1, v1, 1, 1, 1, a)
  end
  -- Recess: an inner shadow over the top of the well and a lit lip along its bottom edge (depth).
  local k = DEPTH.k
  if k > 0 and size >= 4 then
    ui.PushClipRect(x0, y0, x1, y0 + size * 0.45, true)
    ui.DrawRectFilled(x0, y0, x1, y1, 0, 0, 0, 0.16 * depthClamp(k) * a, rad)
    ui.PopClipRect()
    ui.DrawLine(x0 + rad, y1 - 1 * s, x1 - rad, y1 - 1 * s, C.ink[1], C.ink[2], C.ink[3], 0.14 * k * a, 1)
  end
  if ring then
    ui.DrawRect(x0, y0, x1, y1, ring[1], ring[2], ring[3], (ring[4] or 1) * a, rad, 1.5 * s)
  else
    ui.DrawRect(x0, y0, x1, y1, C.ink[1], C.ink[2], C.ink[3], 0.10, rad, 1)
  end
  return tex ~= nil
end

-- Hover and press feedback over a tile or button rectangle (after its hit box).
function T.HoverFx(x0, y0, x1, y1, s, radius)
  local rad = (radius or 5) * s
  if ui.IsItemActive() then
    ui.DrawRectFilled(x0, y0, x1, y1, 0, 0, 0, 0.25, rad)
  elseif ui.IsItemHovered() then
    ui.DrawRectFilled(x0, y0, x1, y1, C.ink[1], C.ink[2], C.ink[3], 0.08, rad)
    ui.DrawRect(x0, y0, x1, y1, C.accent[1], C.accent[2], C.accent[3], 0.9, rad, 1.5 * s)
  end
end

-- A small rounded button with a label; returns clicked. opts: enabled (default true), primary, danger (the danger
-- colour, for what cannot be undone), width, and colors for a window-specific palette.
function T.Button(id, x0, y0, x1, y1, s, label, opts)
  opts = opts or NO_OPTS
  local colors = opts.colors or C
  local enabled = opts.enabled ~= false
  local clicked = T.Hit(id, x0, y0, x1, y1)
  local hovered, active = ui.IsItemHovered(), ui.IsItemActive()
  local lit, pressed = enabled and hovered, enabled and active
  local rad = 5 * s
  local h = y1 - y0
  local k = DEPTH.k
  local tinted = opts.primary or opts.danger
  local base = (opts.danger and colors.danger) or (opts.primary and colors.accent) or (colors.frame or colors.ink)
  local ink = colors.ink
  local fade = enabled and 1 or 0.45
  local dy = (pressed and 1 or 0) * s
  local by0, by1 = y0 + dy, y1 + dy
  -- A raised plate: drop shadow, shaded lower body, lit upper body, gloss across the top, bevel hairlines; the
  -- pressed button sinks a pixel and its bevel inverts (depth).
  if not pressed then
    local sha = (colors.shadow[4] or 0.35) * k * fade
    ui.DrawRectFilled(x0, y0 + 3 * s, x1, y1 + 4 * s, 0, 0, 0, 0.55 * sha, rad + 2 * s)
    ui.DrawRectFilled(x0 + 0.5 * s, y0 + 1.5 * s, x1 - 0.5 * s, y1 + 2.5 * s, 0, 0, 0, sha, rad)
  end
  local function plate(t, a)
    local r, g, b, aa = lift(base, t, a * fade)
    ui.DrawRectFilled(x0, by0, x1, by1, r, g, b, aa, rad)
  end
  plate(pressed and -0.45 or -0.20, 1)
  if k > 0 then
    local gl = buttonGlaze
    gl.gloss = (pressed and 0.03 or (lit and 0.28 or 0.22)) * k * fade
    gl.fade = 0.28
    gl.shade = (pressed and 0.05 or 0.10) * k * fade
    gl.lo = 0
    T.Glaze(x0, by0, x1, by1, rad, s, gl)
  end
  local pad = rad * 0.8
  if not pressed then
    ui.DrawLine(x0 + pad, by0 + 1.2 * s, x1 - pad, by0 + 1.2 * s, ink[1], ink[2], ink[3], (enabled and 0.52 or 0.14) * k, 1)
    ui.DrawLine(x0 + pad, by0 + 2.4 * s, x1 - pad, by0 + 2.4 * s, ink[1], ink[2], ink[3], (enabled and 0.15 or 0) * k, 1)
    ui.DrawLine(x0 + pad, by1 - 1.2 * s, x1 - pad, by1 - 1.2 * s, 0, 0, 0, 0.50 * k, 1)
  else
    ui.PushClipRect(x0, by0, x1, by0 + h * 0.45, true)
    ui.DrawRectFilled(x0, by0 - 1 * s, x1, by0 + 2 * s, 0, 0, 0, 0.30 * k, rad)
    ui.PopClipRect()
    ui.DrawLine(x0 + pad, by1 - 1.2 * s, x1 - pad, by1 - 1.2 * s, 0, 0, 0, 0.50 * k, 1)
  end
  if not enabled then
    local ir, ig, ib, ia = unpack4(colors.inset, 0.55)
    ui.DrawRectFilled(x0, by0, x1, by1, ir, ig, ib, ia, rad)
  end
  if lit and not pressed then
    local ac = colors.accent
    ui.DrawRect(x0, by0, x1, by1, ac[1], ac[2], ac[3], 0.85, rad, 1.5 * s)
  else
    ui.DrawRect(x0, by0, x1, by1, 0, 0, 0, depthClamp(0.5 * k + 0.12), rad, 1)
  end
  ui.PushFont(T.font.small) -- (one push for the line's height and the label)
  local _, th = ui.CalcTextSize("Ag")
  if label and label ~= "" then
    local tc = enabled and ((tinted and (colors.onAccent or colors.text)) or colors.text) or colors.faint
    drawText((x0 + x1) / 2, y0 + (h - th) / 2 + dy, label, tc, "center", nil, (not tinted) and colors.textShadow or nil)
  end
  ui.PopFont()
  if opts.tooltip and hovered then ui.SetTooltip(opts.tooltip) end
  return clicked and enabled
end

-- ---------------------------------------------------------------- formats
-- A hotbar tile has room for one unit.
function T.CooldownText(ms)
  if ms < 1000 then return nil end
  local hour = 3600000
  -- Every unit rounds up, so a label never shows less time than is left: 3h until two hours remain, then 120m.
  if ms > 2 * hour then return ((ms + hour - 1) // hour) .. "h" end
  local sec = (ms + 999) // 1000
  if sec >= 60 then return ((sec + 59) // 60) .. "m" end
  return tostring(sec)
end

function T.Duration(ms)
  if not ms or ms < 0 or ms >= 100 * 3600000 then return "" end -- permanent, or long enough to be (an aura)
  local sec = math.floor(ms / 1000)
  if sec >= 3600 then return string.format("%dh", sec // 3600) end
  if sec >= 60 then return string.format("%dm", sec // 60) end
  return sec .. "s"
end

function T.LongDuration(ms)
  if not ms or ms < 0 then return "Permanent" end
  local sec = math.floor(ms / 1000)
  if sec >= 3600 then return string.format("%dh %02dm", sec // 3600, (sec % 3600) // 60) end
  if sec >= 60 then return string.format("%dm %02ds", sec // 60, sec % 60) end
  return sec .. "s"
end

-- 1234567 -> "1,234,567"
function T.Thousands(n)
  local s = tostring(math.floor(tonumber(n) or 0))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""):gsub("^%-,", "-"))
end

-- ---------------------------------------------------------------- mouse
-- The right button on a slot, as the game takes it (__ProcessMouseEvents): "rightdown"; after 500 ms "rightheld"
-- (the item or spell display opens); on release "rightupheld" (it closes) or, for a quick click, "rightup".
-- outside: released off the slot. (The same phases classic's lib/sidl.lua delivers.)
function T.RightPressFrame(key, onClick, hovered)
  local press = mouse.rightPress
  if not press then return end
  if press.key ~= key then
    if ui.GetTime() - press.seen > 0.25 then -- its slot is no longer drawn
      mouse.rightPress = nil
      press.onClick(press.held and "rightupheld" or "rightup", true)
    end
    return
  end
  press.onClick, press.seen = onClick, ui.GetTime()
  if ui.IsMouseDown(ui.Mouse.Right) then
    if not press.held and ui.GetTime() - press.start > 0.5 then
      press.held = true
      onClick("rightheld")
    end
  else
    mouse.rightPress = nil
    onClick(press.held and "rightupheld" or "rightup", not hovered)
  end
end

function T.RightPressStart(key, onClick)
  mouse.rightPress = { key = key, onClick = onClick, start = ui.GetTime(), seen = ui.GetTime(), held = false }
  onClick("rightdown")
end

-- Dragging the item just drawn puts the hotbutton it makes on the cursor (hs.PickUp), once per press; that press's
-- click is then not a click.
function T.DragFrom(window, id, row)
  if not ui.IsMouseDown(ui.Mouse.Left) and not ui.IsMouseReleased(ui.Mouse.Left) then mouse.pickedUp = false end
  if window and id and not mouse.pickedUp and ui.IsItemActive() and ui.IsMouseDragging(ui.Mouse.Left)
      and not API.cursor.HoldingButton() then
    mouse.pickedUp = API.cursor.PickUp(window, id, row)
  end
  return mouse.pickedUp
end

return T
