-- The halo: one shape showing what to press, your stacks, your swing timer
-- and your mana.
local _, ns = ...
local Data = ns.Data

local Halo = {}
ns.Halo = Halo

local SIZE = 176                 -- pixels at scale 1; artwork is drawn on a 220-unit grid
local U = SIZE / 220
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local QUIET = 0.4                -- how faint the ring is while the call is only "Attack"
local FADE = 0.5                 -- seconds to fade down to that; coming back is instant
Halo.MIN_SCALE, Halo.MAX_SCALE = 0.2, 1.6
Halo.MIN_PART_SCALE, Halo.MAX_PART_SCALE = 0.5, 1.5
-- Icon size on the 220-unit grid. The disc is 144 across: the large icon
-- is a little wider, because the round mask's soft edge eats into it, and
-- the disc edge is drawn over its rim.
local ICON = { normal = 64, large = 148 }
-- Fixed colours for the swap flash; "seal" uses the called seal's own colour.
Halo.FLASH_COLORS = {
  gold = { 0.91, 0.73, 0.34 }, white = { 0.93, 0.90, 0.84 },
  blue = { 0.53, 0.71, 1.00 }, green = { 0.45, 0.85, 0.50 },
}

-- Sets a text only when it changed: render runs twenty times a second.
local function setText(fs, text)
  if fs.shownText ~= text then
    fs.shownText = text
    fs:SetText(text)
  end
end

local function tex(parent, name, layer, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetTexture(Data.MEDIA .. name)
  t:SetAllPoints(parent)
  return t
end

local function tint(t, c, a)
  t:SetVertexColor(c[1], c[2], c[3], a or 1)
end

-- Cuts a square spell icon into a circle. The icon's own border is trimmed
-- off first: cut round, it showed as a box inside the circle.
local function makeRound(owner, icon)
  pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
  return pcall(function()
    local mask = owner:CreateMaskTexture()
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end)
end

-- Shows the game's own icon for a call; falls back to Sigil's drawn glyph.
local function setIcon(icon, glyph, id, color)
  local file = ns.Game.icon(id)
  if file then
    icon:SetTexture(file)
    icon:SetVertexColor(1, 1, 1, 1)
    icon:Show()
    glyph:Hide()
  else
    icon:Hide()
    glyph:SetTexture(Data.MEDIA .. (Data.glyph[id] or "glyph_attack"))
    tint(glyph, color)
    glyph:Show()
  end
end

local function makeOrb(parent, size)
  local o = CreateFrame("Frame", nil, parent)
  o:SetSize(size, size)
  o.bg = tex(o, "orb", "BACKGROUND")
  o.icon = o:CreateTexture(nil, "ARTWORK")
  o.icon:SetPoint("CENTER")
  o.icon:SetSize(size * 0.86, size * 0.86)
  makeRound(o, o.icon)
  o.glyph = o:CreateTexture(nil, "ARTWORK")
  o.glyph:SetPoint("CENTER")
  o.glyph:SetSize(size * 0.62, size * 0.62)
  o.edge = tex(o, "orb_edge", "OVERLAY")
  o.key = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  o.key:SetPoint("TOP", o, "BOTTOM", 0, -1)
  o:Hide()
  return o
end

local function setOrb(o, id, key, alpha)
  if not id then o:Hide() return end
  local c = Data.color[id] or Data.color.ink
  setIcon(o.icon, o.glyph, id, c)
  tint(o.edge, c, 0.9)
  o.key:SetText(key or "")
  o:SetAlpha(alpha or 1)
  o:Show()
end

function Halo.create()
  local f = CreateFrame("Frame", "SigilHalo", UIParent)
  Halo.frame = f
  f:SetSize(SIZE, SIZE)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if not ns.db.locked and not ns.Game.inCombat then self:StartMoving() end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    ns.db.pos = Halo.position(self)
    Halo.applyLayout()
  end)

  f.back = tex(f, "back", "BACKGROUND", -3)
  f.glow = tex(f, "glow", "BACKGROUND", -2)
  f.track = tex(f, "ring_track", "BACKGROUND", 1)
  tint(f.track, Data.color.ink, 0.3)

  -- swing timer: a ring that fills toward the notch
  local ok, swing = pcall(CreateFrame, "Cooldown", nil, f, "CooldownFrameTemplate")
  if ok and swing then
    f.swing = swing
    swing:SetAllPoints(f)
    pcall(swing.SetSwipeTexture, swing, Data.MEDIA .. "ring_fill")
    pcall(swing.SetSwipeColor, swing, Data.color.gold[1], Data.color.gold[2], Data.color.gold[3], 1)
    pcall(swing.SetUseCircularEdge, swing, true)
    pcall(swing.SetDrawEdge, swing, false)
    pcall(swing.SetDrawBling, swing, false)
    pcall(swing.SetHideCountdownNumbers, swing, true)
    pcall(swing.SetReverse, swing, true)
    pcall(swing.EnableMouse, swing, false)
  end

  local art = CreateFrame("Frame", nil, f)
  art:SetAllPoints(f)
  art:SetFrameLevel(f:GetFrameLevel() + 3)
  f.art = art

  f.stacksFrame = CreateFrame("Frame", nil, art)
  f.stacksFrame:SetPoint("CENTER")
  f.stacksFrame:SetSize(SIZE, SIZE)
  f.stacks = {}
  for i = 1, 3 do f.stacks[i] = tex(f.stacksFrame, "stack" .. i, "ARTWORK", 1) end
  f.disc = tex(art, "disc", "ARTWORK", 2)

  -- the spell's own icon, cut round and centred on the dark disc. Its size
  -- is set in applyLayout. Game icons are 64 pixels: drawn larger they
  -- soften a little, which is why "Fill the circle" is an option.
  f.icon = art:CreateTexture(nil, "ARTWORK", nil, 3)
  makeRound(art, f.icon)
  f.glyph = art:CreateTexture(nil, "ARTWORK", nil, 3)
  f.glyph:SetPoint("CENTER", 0, 10 * U)
  f.glyph:SetSize(70 * U, 70 * U)
  f.edge = tex(art, "disc_edge", "OVERLAY", 1)
  f.burst = tex(art, "burst", "OVERLAY", 2)
  f.burst:SetAlpha(0)
  -- the soft glow: a rim of light inside the disc edge, drawn over the icon
  -- so the large icon can't cover it
  f.rim = tex(art, "rim", "OVERLAY", 3)
  f.rim:SetAlpha(0)
  pcall(f.rim.SetBlendMode, f.rim, "ADD")

  -- the swap cue: a thick ring that keeps bursting outward from the halo
  local pulse = CreateFrame("Frame", nil, f)
  pulse:SetPoint("CENTER")
  pulse:SetSize(SIZE, SIZE)
  pulse:SetFrameLevel(f:GetFrameLevel() + 2)
  f.pulseFrame = pulse
  f.pulse = tex(pulse, "pulse", "OVERLAY", 1)
  f.pulse:SetAlpha(0)
  pcall(f.pulse.SetBlendMode, f.pulse, "ADD")

  local labels = CreateFrame("Frame", nil, f)
  labels:SetAllPoints(f)
  labels:SetFrameLevel(f:GetFrameLevel() + 5)
  f.labels = labels

  -- real mana: the game draws the true value into this bar; Sigil never reads it
  local okBar, bar = pcall(CreateFrame, "StatusBar", nil, labels)
  if okBar and bar then
    f.manaBar = bar
    bar:SetSize(SIZE * 0.66, 6)
    bar:SetPoint("TOP", f, "BOTTOM", 0, 3)
    pcall(bar.SetStatusBarTexture, bar, "Interface\\Buttons\\WHITE8X8")
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -1, 1)
    bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bg:SetColorTexture(0.02, 0.03, 0.05, 0.85)
  end

  -- The text under the halo sits in a frame scaled against the halo, so it
  -- keeps its size when the ring is made smaller.
  local text = CreateFrame("Frame", nil, f)
  text:SetAllPoints(f)
  text:SetFrameLevel(f:GetFrameLevel() + 5)
  f.text = text

  -- dark plate behind the text so it reads on any ground
  f.plate = text:CreateTexture(nil, "BACKGROUND")
  f.plate:SetColorTexture(0.02, 0.03, 0.05, 0.62)
  f.plate:SetPoint("TOP", f, "BOTTOM", 0, -8)
  f.plate:SetSize(SIZE * 1.75, 44)

  -- the key to press, large, at the bottom of the disc
  f.key = labels:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
  f.key:SetPoint("CENTER", f, "CENTER", 0, -40 * U)
  f.key:SetTextColor(1, 1, 1)

  f.name = text:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.name:SetPoint("TOP", f, "BOTTOM", 0, -14)
  f.why = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.why:SetPoint("TOP", f.name, "BOTTOM", 0, -3)
  f.marks = text:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.marks:SetTextColor(1.00, 0.82, 0.30)
  f.lines = { f.name, f.why, f.marks }
  pcall(f.name.SetFont, f.name, FONT, 16, "OUTLINE")
  pcall(f.why.SetFont, f.why, FONT, 12, "OUTLINE")
  pcall(f.marks.SetFont, f.marks, FONT, 12, "OUTLINE")

  f.orbs = {}
  for i = 1, 3 do
    f.orbs[i] = makeOrb(labels, (i == 1 and 54 or 46) * U)
  end
  f.orbs[1]:SetPoint("LEFT", f, "RIGHT", 6, 26 * U)   -- the other two are placed in applyLayout

  f.hint = text:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.hint:SetPoint("BOTTOM", f, "TOP", 0, 6)
  f.hint:SetText("Drag me. Lock with /sigil lock")
  f.hint:Hide()

  Halo.applyLayout()
  return f
end

-- Where the halo is: its centre, measured from the centre of the screen in
-- screen units (the fifth entry marks that). Kept that way, the halo stays
-- put when its size changes.
function Halo.position(f)
  local scale = f:GetScale() or 1
  local cx, cy = f:GetCenter()
  local sx, sy = UIParent:GetCenter()
  if cx and cy and sx and sy then
    return { "CENTER", "CENTER", cx * scale - sx, cy * scale - sy, true }
  end
  local point, _, rel, x, y = f:GetPoint(1)
  return { point or "CENTER", rel or "CENTER", (x or 0) * scale, (y or 0) * scale, true }
end

function Halo.applyLayout()
  local f, db = Halo.frame, ns.db
  if not f then return end
  -- icon: small above the key number, or filling the disc behind it
  local large = db.iconSize == "large"
  f.icon:ClearAllPoints()
  f.icon:SetPoint("CENTER", 0, large and 0 or 12 * U)
  local side = (large and ICON.large or ICON.normal) * U
    * math.max(Halo.MIN_PART_SCALE, math.min(Halo.MAX_PART_SCALE, db.iconScale or 1))
  f.icon:SetSize(side, side)
  f.glyph:ClearAllPoints()
  f.glyph:SetPoint("CENTER", 0, 10 * U)
  local glyphSide = 70 * U * math.max(Halo.MIN_PART_SCALE, math.min(Halo.MAX_PART_SCALE, db.iconScale or 1))
  f.glyph:SetSize(glyphSide, glyphSide)
  if f.manaBar then
    if db.showMana == false then f.manaBar:Hide() elseif not f.manaBarBroken then f.manaBar:Show() end
  end
  f.stacksFrame:ClearAllPoints()
  f.stacksFrame:SetPoint("CENTER")
  local stackScale = math.max(Halo.MIN_PART_SCALE, math.min(Halo.MAX_PART_SCALE, db.stackScale or 1))
  f.stacksFrame:SetSize(SIZE * stackScale, SIZE * stackScale)
  if f.swing then
    f.swing:ClearAllPoints()
    f.swing:SetPoint("CENTER")
    local swingScale = math.max(Halo.MIN_PART_SCALE, math.min(Halo.MAX_PART_SCALE, db.swingScale or 1))
    f.swing:SetSize(SIZE * swingScale, SIZE * swingScale)
    if db.showSwing == false then f.swing:Hide() else f.swing:Show() end
  end
  local scale = math.max(Halo.MIN_SCALE, math.min(Halo.MAX_SCALE, db.scale or 1))
  f:SetScale(scale)
  -- Text keeps its size whatever the ring's. The key numbers sit on the
  -- artwork, so they shrink with it, but never below a readable size.
  f.text:SetScale(1 / scale)
  pcall(f.key.SetFont, f.key, FONT, math.max(24, 14 / scale), "THICKOUTLINE")
  local orbKey = math.max(12, 10 / scale)
  for i, orb in ipairs(f.orbs) do
    pcall(orb.key.SetFont, orb.key, FONT, orbKey, "OUTLINE")
    if i > 1 then
      -- room for the key label under the orb above, whatever its size
      orb:ClearAllPoints()
      orb:SetPoint("TOP", f.orbs[i - 1], "BOTTOM", 0, -(orbKey + 4))
    end
  end
  f:ClearAllPoints()
  -- offsets are stored in screen units; the frame wants them in its own
  local p = db.pos
  if p then
    f:SetPoint(p[1] or "CENTER", UIParent, p[2] or "CENTER", (p[3] or 0) / scale, (p[4] or 0) / scale)
    -- A place saved by an older version hangs on a corner or an edge, which
    -- would stay put on a resize while the centre moved. Now that the frame
    -- is where it was, save that place again from its centre.
    if p[1] ~= "CENTER" or p[2] ~= "CENTER" then
      p = Halo.position(f)
      if p[1] == "CENTER" and p[2] == "CENTER" then
        db.pos = p
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", p[3] / scale, p[4] / scale)
      end
    end
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, -150 / scale)
  end
  f:EnableMouse(not db.locked)
  if db.locked then f.hint:Hide() else f.hint:Show() end
end

function Halo.swing(now, speed)
  local f = Halo.frame
  if f and f.swing and speed and speed > 0 and ns.db.showSwing ~= false then
    pcall(f.swing.SetCooldown, f.swing, now, speed)
  end
end

function Halo.release(released)
  local f = Halo.frame
  if not f then return end
  tint(f.burst, Data.color[released.seal] or Data.color.gold)
  f.burstUntil = GetTime() + 0.6
end

-- Feeds the hidden mana value straight into the bar. The game accepts the
-- hidden number here; if it ever refuses, the bar is switched off.
function Halo.updateMana(level)
  local f = Halo.frame
  local bar = f and f.manaBar
  if not bar or f.manaBarBroken or ns.db.showMana == false then return end
  local ok = pcall(function()
    bar:SetMinMaxValues(0, UnitPowerMax("player", 0))
    bar:SetValue(UnitPower("player", 0))
  end)
  if not ok then
    f.manaBarBroken = true
    bar:Hide()
    ns.Game.log("error: mana bar refused the value; hidden")
    return
  end
  local c = Data.manaColor[level or 3]
  pcall(bar.SetStatusBarColor, bar, c[1], c[2], c[3], 1)
end

-- Sigil's own sounds are files (tools/gen_sounds.py), all at the same level
-- and each in three volumes. The game's sounds differ a lot in loudness and
-- an addon cannot turn one up or down.
Halo.SOUNDS = {
  bell = { file = "bell" },
  chime = { file = "chime" },
  double = { file = "double" },
  glass = { file = "glass" },
  harp = { file = "harp" },
  wood = { file = "wood" },
  gong = { file = "gong" },
  rise = { file = "rise" },
  beeps = { file = "beeps" },
  ready = { "READY_CHECK", 8960 },
  warning = { "RAID_WARNING", 8959 },
  click = { "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
  whisper = { "TELL_MESSAGE", 3081 },
  ping = { "MAP_PING", 3175 },
  alarm = { "ALARM_CLOCK_WARNING_3", 12889 },
  quest = { "IG_QUEST_LIST_COMPLETE", 878 },
}
Halo.VOLUMES = { quiet = "_quiet", normal = "", loud = "_loud" }

-- A sound that does not play is recorded even with the debug log off, once
-- per sound: with the game's sound turned off every one of them fails.
local silent = {}
function Halo.playCue(kind)
  local s = Halo.SOUNDS[kind]
  if not s then return end
  local what, ok, played
  if s.file then
    what = Data.MEDIA .. "Sounds\\" .. s.file .. (Halo.VOLUMES[ns.db.volume] or "") .. ".wav"
    ok, played = pcall(PlaySoundFile, what, "Master")
    played = played and true or false   -- a file the game can't play comes back as nothing
  else
    what = (SOUNDKIT and SOUNDKIT[s[1]]) or s[2]
    ok, played = pcall(PlaySound, what, "Master")
  end
  if (not ok or played == false) and not silent[kind] then
    silent[kind] = true
    ns.Game.log("error: sound %s (%s) did not play", tostring(kind), tostring(what))
  end
end

local function cueToken(d, db)
  if db.cueTrigger == "twist" then
    if d.twistReady then return "twist:" .. d.stored end
    return nil
  end
  return d.main.urgent and d.main.id or nil
end

-- Draws one decision from the engine.
function Halo.render(d, demo)
  local f, db, Game = Halo.frame, ns.db, ns.Game
  if not f then return end
  local main = d.main
  local idle = main.id == "idle"

  if db.onlyCombat and idle and db.locked and not demo then
    f:SetAlpha(0)
    f.pulsing = false
    return
  end
  f:SetAlpha(1)
  -- Most of a fight the call is just "Attack": the ring fades back and the
  -- text goes, and both return the moment a seal is called. Halo.animate
  -- does the fading.
  local quiet = db.quiet ~= false and (idle or main.id == "attack")
  local showText = db.showText ~= false
  local titled = not idle and not quiet and showText
  f.dim = quiet and QUIET or (idle and 0.75 or 1)

  local c = Data.color[main.id] or Data.color.gold
  setIcon(f.icon, f.glyph, main.id, c)
  pcall(f.icon.SetDesaturated, f.icon, idle)
  f.icon:SetAlpha(idle and 0.6 or 1)
  -- the swap flash: an expanding ring, a soft glow on the edge, or nothing
  local flash = db.flash or "pulse"
  local fc = Halo.FLASH_COLORS[db.flashColor] or c
  f.flashMode, f.flashColor = flash, fc
  -- the glow behind the halo follows the flash colour on a call, and stays low
  -- unless the flash is the pulsing ring
  f.glowColor = main.urgent and fc or c
  f.glowBase = main.urgent and (flash == "pulse" and 1 or 0.55) or 0.55
  f.pulsing = main.urgent and not idle and flash ~= "off"
  if f.pulsing and flash == "pulse" then tint(f.pulse, fc) else f.pulse:SetAlpha(0) end
  if not (f.pulsing and flash == "glow") then tint(f.edge, c, main.urgent and 1 or 0.8) end

  -- Stacks: arcs the game fills itself from the real buff (UI/Native.lua),
  -- with Sigil's own arcs underneath as the empty track. Without them,
  -- Sigil's arcs show its own count.
  local stackColor = Data.color[d.stored or ""] or Data.color.gold
  local native = ns.Native and ns.Native.show(not demo) or false
  for i = 1, 3 do
    f.stacks[i]:SetAlpha(1)
    if native or i > (d.stacks or 0) then tint(f.stacks[i], Data.color.ink, 0.28)
    else tint(f.stacks[i], stackColor, 1) end
  end
  Halo.updateMana(d.mana)

  local lines = 0
  local key = db.showKeys ~= false and not idle and (demo and demo.keys[main.id] or Game.keyFor(main.id)) or ""
  setText(f.key, key)
  if titled then
    setText(f.name, (main.id == "attack") and "Attack" or Game.name(main.id))
    f.name:SetTextColor(0.5 + c[1] * 0.5, 0.5 + c[2] * 0.5, 0.5 + c[3] * 0.5)
    local why = db.showWhy and main.why or ""
    setText(f.why, why)
    lines = 1 + (why ~= "" and 1 or 0)
  else
    setText(f.name, "")
    setText(f.why, "")
  end

  local slot = 1
  if db.showNext ~= false and d.next then
    setOrb(f.orbs[slot], d.next, demo and demo.keys[d.next] or Game.keyFor(d.next), 0.75)
    slot = slot + 1
  end
  if db.showSide ~= false then
    for _, id in ipairs(d.side) do
      if slot <= 3 then
        setOrb(f.orbs[slot], id, demo and demo.keys[id] or Game.keyFor(id), 1)
        slot = slot + 1
      end
    end
  end
  for _, orb in ipairs(f.orbs) do
    if db.showKeys == false then orb.key:SetText("") end
  end
  for i = slot, 3 do f.orbs[i]:Hide() end

  local marks = {}
  local token = cueToken(d, db)
  if not showText then
    -- visual only: no name, reason or reminder lines, and no plate behind them
    setText(f.marks, "")
    f.plate:Hide()
    if token and token ~= f.lastCue and not demo and db.cue ~= "off" then
      Halo.playCue(db.cue or "ready")
    end
    f.lastCue = token
    return
  end
  local wanted = db.aura ~= "any" and Game.known[db.aura] and Game.name(db.aura) or nil
  if d.marks.sealUncertain then marks[#marks + 1] = "Check your active seal" end
  if d.marks.stackUncertain then marks[#marks + 1] = "Swap calls are estimates" end
  if d.marks.aura then marks[#marks + 1] = wanted and ("No aura: cast " .. wanted) or "No aura active" end
  if d.marks.auraWrong and wanted then marks[#marks + 1] = "Switch to " .. wanted end
  if d.marks.blessing then marks[#marks + 1] = "No blessing" end
  if d.marks.blessingOfWisdom then marks[#marks + 1] = "Low mana: Blessing of Wisdom" end
  if d.marks.drink then marks[#marks + 1] = "Drink before the next pull" end
  if not Game.keyFor("attack") and not demo and not idle then marks[#marks + 1] = "Attack is not on your bar: /sigil setup" end
  setText(f.marks, table.concat(marks, "  ·  "))
  if f.marksUnder ~= lines then
    f.marksUnder = lines
    f.marks:ClearAllPoints()
    if lines == 0 then
      f.marks:SetPoint("TOP", f, "BOTTOM", 0, -14)
    elseif lines == 1 then
      f.marks:SetPoint("TOP", f.name, "BOTTOM", 0, -4)
    else
      f.marks:SetPoint("TOP", f.why, "BOTTOM", 0, -4)
    end
  end
  if #marks > 0 then lines = lines + 1 end
  if lines == 0 then
    f.plate:Hide()
  else
    local widest = 0
    for _, fs in ipairs(f.lines) do
      local w = fs.GetStringWidth and fs:GetStringWidth() or 0
      if type(w) == "number" and w > widest then widest = w end
    end
    f.plate:SetWidth(widest > 0 and (widest + 28) or SIZE * 1.75)
    f.plate:SetHeight(12 + (titled and 22 or 0) + (lines - (titled and 1 or 0)) * 17)
    f.plate:Show()
  end

  if token and token ~= f.lastCue and not demo and db.cue ~= "off" then
    Halo.playCue(db.cue or "ready")
  end
  f.lastCue = token
end

-- Per-frame motion: the fade to and from the quiet state, the swap pulse
-- and the release flash.
function Halo.animate(now)
  local f = Halo.frame
  if not f then return end
  local target, shown = f.dim or 1, f.dimNow
  if shown ~= target then
    if not shown or target > shown then
      shown = target               -- a call must be seen at once
    else
      shown = math.max(target, shown - (now - (f.animatedAt or now)) / FADE)
    end
    f.dimNow = shown
    f.art:SetAlpha(shown)
    f.back:SetAlpha(shown)
    if f.swing then f.swing:SetAlpha(shown) end
  end
  f.animatedAt = now
  if f.glowColor then tint(f.glow, f.glowColor, f.glowBase * shown) end
  if f.burstUntil then
    local left = f.burstUntil - now
    if left <= 0 then f.burst:SetAlpha(0); f.burstUntil = nil else f.burst:SetAlpha(left / 0.6) end
  end
  if f.pulsing and f.flashMode == "glow" then
    -- calm: a rim of light over the icon, the disc edge and the glow behind
    -- the halo breathe together in the flash colour; nothing grows or blinks
    local wave = 0.5 + 0.5 * math.sin(now * math.pi * 2 / 1.6)
    local color = f.flashColor or Data.color.gold
    f.pulse:SetAlpha(0)
    tint(f.edge, color, 0.45 + 0.55 * wave)
    tint(f.rim, color)
    f.rim:SetAlpha(0.3 + 0.7 * wave)
    tint(f.glow, color, (0.6 + 0.4 * wave) * shown)
    f.key:SetAlpha(shown)
  elseif f.pulsing then
    local phase = (now % 0.9) / 0.9
    local size = SIZE * (0.9 + 0.35 * phase)
    f.pulseFrame:SetSize(size, size)
    f.pulse:SetAlpha(0.7 * (1 - phase * phase))
    f.rim:SetAlpha(0)
    -- the key number blinks too, so the cue is visible even at a glance
    f.key:SetAlpha(phase < 0.5 and 1 or 0.45)
  else
    f.rim:SetAlpha(0)
    f.key:SetAlpha(shown)
  end
end
