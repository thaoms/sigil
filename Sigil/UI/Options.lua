-- Options window: four tabs of one column each. Plain checkboxes and
-- steppers (back, the choice, next), no dropdowns.
local _, ns = ...

local Options = { tab = "halo" }
ns.Options = Options

local CHOICES = {
  consecration = { { "aoe", "3 or more enemies" }, { "always", "Always" }, { "never", "Never" } },
  recover = { { "seal", "Seal of Wisdom" }, { "blessing", "Blessing of Wisdom reminder" }, { "both", "Both" }, { "off", "Off" } },
  aura = { { "any", "Any aura" }, { "ret_aura", "Retribution Aura" }, { "devo_aura", "Devotion Aura" }, { "conc_aura", "Concentration Aura" } },
  -- Sigil's own sounds first, then the game's, which play at whatever level the game gives them
  cue = { { "bell", "Bell" }, { "chime", "Chime" }, { "double", "Double chime" }, { "glass", "Glass ping" }, { "harp", "Harp pluck" },
    { "wood", "Wood block" }, { "gong", "Soft gong" }, { "rise", "Rising notes" }, { "beeps", "Two beeps" },
    { "ready", "Game: ready check" }, { "warning", "Game: raid warning" }, { "click", "Game: soft click" }, { "whisper", "Game: whisper" },
    { "ping", "Game: map ping" }, { "alarm", "Game: alarm clock" }, { "quest", "Game: quest complete" }, { "off", "No sound" } },
  volume = { { "quiet", "Quiet" }, { "normal", "Normal" }, { "loud", "Loud" } },
  flash = { { "pulse", "Pulsing ring" }, { "glow", "Soft glow" }, { "off", "Off" } },
  flashColor = { { "seal", "Seal colour" }, { "gold", "Gold" }, { "white", "White" }, { "blue", "Blue" }, { "green", "Green" } },
  iconSize = { { "normal", "Normal" }, { "large", "Fill the circle" } },
  cueTrigger = { { "call", "Seal or ability call" }, { "twist", "At 3 stacks" } },
  howPlacement = { { "side", "Side mark" }, { "main", "Main circle" } },
  exorcismPlacement = { { "side", "Side mark" }, { "main", "Main circle" } },
  pattern = { { "burst", "3 main seal, 1 second" }, { "even", "3 main seal, 3 second" } },
  primary = { { "auto", "Automatic" }, { "command", "Seal of Command" }, { "righteousness", "Seal of Righteousness" } },
  secondary = { { "auto", "Automatic" }, { "righteousness", "Seal of Righteousness" }, { "command", "Seal of Command" },
    { "wisdom", "Seal of Wisdom" }, { "light", "Seal of Light" }, { "justice", "Seal of Justice" }, { "none", "None (one seal)" } },
  opener = { { "off", "Off" }, { "elite", "Elites and bosses" }, { "always", "Every target" } },
  attackKeys = { { 1, "One key (Attack macro)" }, { 2, "Two keys (Judgement, Holy Strike)" } },
}

local TABS = { { "halo", "Halo" }, { "seals", "Seals" }, { "marks", "Marks" }, { "advanced", "Advanced" } }

-- tab, kind, setting, title, help line
local ROWS = {
  { "halo", "size", "scale", "Halo size", "From 20% to 160%. The text keeps its size." },
  { "halo", "size", "iconScale", "Ability icon size", "Scales the icon inside the central circle." },
  { "halo", "size", "stackScale", "Stack arc size", "Scales the three Unsealed Wrath arcs." },
  { "halo", "size", "swingScale", "Swing ring size", "Scales the outer swing timer independently." },
  { "halo", "check", "locked", "Lock position", "Unlock to drag the halo." },
  { "halo", "check", "onlyCombat", "Only when fighting", "Hide the halo when you have no target." },
  { "halo", "check", "quiet", "Fade while attacking", "Faint ring and no text until a seal is called." },
  { "halo", "check", "showKeys", "Show keybinds", "Show the key on the main and side spells." },
  { "halo", "check", "showNext", "Show next spell", "Preview the spell that follows the current call." },
  { "halo", "check", "showSide", "Show side spells", "Show marks beside the halo; turn off individual ones on Marks." },
  { "halo", "check", "showText", "Show text", "Name, reason and reminders under the halo." },
  { "halo", "check", "showWhy", "Show the reason line", "A short line under the halo saying why." },
  { "halo", "check", "showMana", "Mana bar", "The bar under the halo." },
  { "halo", "check", "showSwing", "Swing timer", "The outer ring that fills with each swing." },
  { "halo", "cycle", "iconSize", "Icon size", "Size of the spell icon in the circle." },
  { "halo", "cycle", "flash", "Swap flash", "How the halo shows a seal call." },
  { "halo", "cycle", "flashColor", "Flash colour", "Seal colour, or one fixed colour." },
  { "seals", "check", "weave", "Swap seals for Unsealed Wrath", "Turn off to stay on one seal." },
  { "seals", "cycle", "primary", "Main seal", "The seal you build stacks on first." },
  { "seals", "cycle", "secondary", "Second seal", "The seal you swap to." },
  { "seals", "cycle", "pattern", "Seal pattern", "3 and 3 costs less mana." },
  { "seals", "cycle", "opener", "Crusader opener", "Judge Seal of the Crusader first." },
  { "seals", "cycle", "attackKeys", "Attack keys", "Use two if the macro misfires." },
  { "seals", "cycle", "recover", "When mana runs low", "How Sigil helps you recover." },
  { "marks", "cycle", "consecration", "Consecration", "Kept longer on big pulls." },
  { "marks", "check", "hojCue", "Hammer of Justice mark", "Shown just before Judgement is ready." },
  { "marks", "check", "howCue", "Hammer of Wrath mark", "Shown when the target is low enough." },
  { "marks", "cycle", "howPlacement", "Hammer of Wrath position", "Side mark, or the next call in the main circle." },
  { "marks", "check", "exorcismCue", "Exorcism mark", "Shown on undead and demons." },
  { "marks", "cycle", "exorcismPlacement", "Exorcism position", "Side mark, or the next call in the main circle." },
  { "marks", "check", "upkeep", "Aura and blessing reminders", "Shown only when one is missing." },
  { "marks", "cycle", "aura", "Aura to keep up", "Warns if it's off or wrong." },
  { "marks", "cycle", "cueTrigger", "Sound timing", "On every urgent call, or only when three stacks are ready to twist." },
  { "marks", "cycle", "cue", "Alert sound", "Play lets you hear it." },
  { "marks", "cycle", "volume", "Sound volume", "For Sigil's own sounds." },
  { "advanced", "check", "realStacks", "Use the game's stack count", "Exact in combat. Turn off to see Sigil's own count." },
  { "advanced", "check", "minimap", "Minimap button", "Left-click opens this window." },
  { "advanced", "check", "debug", "Debug log", "Records every fight in detail. Saved on /reload." },
  { "advanced", "check", "hideErrors", "Hide red error text", "Hides ALL red error messages, e.g. \"not ready yet\"." },
}

-- A row that does nothing while another setting is as it is. It is greyed
-- out and its help line says which setting.
local NEEDS = {
  flashColor = function(db) return db.flash ~= "off", "Swap flash is off." end,
  showWhy = function(db) return db.showText ~= false, "Show text is off." end,
  secondary = function(db) return db.weave ~= false, "Seal swapping is off." end,
  pattern = function(db)
    if db.weave == false then return false, "Seal swapping is off." end
    return db.secondary ~= "none", "There is no second seal."
  end,
  aura = function(db) return db.upkeep ~= false, "Reminders are off." end,
  volume = function(db)
    if db.cue == "off" then return false, "No sound is chosen." end
    local sound = ns.Halo.SOUNDS[db.cue]
    return sound ~= nil and sound.file ~= nil, "Game sounds play at the game's own volume."
  end,
  howPlacement = function(db) return db.howCue ~= false, "Hammer of Wrath mark is off." end,
  exorcismPlacement = function(db) return db.exorcismCue ~= false, "Exorcism mark is off." end,
}

local W, ROW_H, TOP = 520, 34, 74
local STEP_W, VALUE_W, PLAY_W = 22, 190, 46
local HALO_ROOM = 170            -- from the halo's centre to the window: clears its side marks and text
local SIZE_LIMITS = {
  scale = { ns.Halo.MIN_SCALE, ns.Halo.MAX_SCALE },
  iconScale = { ns.Halo.MIN_PART_SCALE, ns.Halo.MAX_PART_SCALE },
  stackScale = { ns.Halo.MIN_PART_SCALE, ns.Halo.MAX_PART_SCALE },
  swingScale = { ns.Halo.MIN_PART_SCALE, ns.Halo.MAX_PART_SCALE },
}

local function choiceAt(key)
  local list = CHOICES[key]
  for n, c in ipairs(list) do
    if c[1] == ns.db[key] then return n, c[2] end
  end
  return 1, tostring(ns.db[key])
end

local function setEnabled(control, on)
  if on then control:Enable() else control:Disable() end
end

-- The Halo tab plays the demo on the halo, so a change of look shows at
-- once. Never in a fight, and a demo the player started is theirs to stop.
local function preview()
  local f = Options.frame
  local want = f and f:IsShown() and Options.tab == "halo" and not ns.Game.inCombat
  if want and not ns.demo then
    ns.startDemo(true)
  elseif not want and ns.demo and ns.demo.preview then
    ns.stopDemo()
  end
end

function Options.apply(key)
  local db = ns.db
  if key == "locked" or key == "scale" or key == "showMana" or key == "showSwing"
    or key == "iconSize" or key == "iconScale" or key == "stackScale" or key == "swingScale" then
    ns.Halo.applyLayout()
  end
  if key == "minimap" then ns.MinimapButton.apply() end
  if key == "debug" and not db.debug then
    -- the fight details go; errors and count mismatches are always kept
    local kept = {}
    for _, line in ipairs(db.log or {}) do
      if ns.Game.alwaysLogged(line) then kept[#kept + 1] = line end
    end
    db.log = kept
  end
  if key == "hideErrors" and UIErrorsFrame then
    if db.hideErrors then pcall(UIErrorsFrame.UnregisterEvent, UIErrorsFrame, "UI_ERROR_MESSAGE")
    else pcall(UIErrorsFrame.RegisterEvent, UIErrorsFrame, "UI_ERROR_MESSAGE") end
  end
  if key == "primary" or key == "secondary" or key == "weave" then ns.Game.manaAt = nil end
  if key == "primary" or key == "secondary" or key == "opener" or key == "recover" then ns.Game.scanKeys() end
  if key == "attackKeys" then
    if db.attackKeys ~= 2 then ns.Game.macroState = ns.Game.ensureMacro() end
    ns.Game.scanKeys()
  end
  Options.refresh()
  if ns.refreshSetup then ns.refreshSetup() end
end

local function addRow(f, page, y, row)
  local kind, key, title, help = row[2], row[3], row[4], row[5]
  local name = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  name:SetPoint("TOPLEFT", 16, y)
  name:SetJustifyH("LEFT")
  name:SetText(title)
  local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
  sub:SetJustifyH("LEFT")
  if sub.SetWordWrap then sub:SetWordWrap(false) end
  f.rows[key] = { name = name, sub = sub, help = help, disabled = false }
  local right = W - 16

  if kind == "check" then
    sub:SetWidth(W - 80)
    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPRIGHT", page, "TOPLEFT", right, y + 2)
    cb:SetScript("OnClick", function(self)
      ns.db[key] = self:GetChecked() and true or false
      Options.apply(key)
    end)
    f.controls[key] = cb
  elseif kind == "size" then
    sub:SetWidth(W - 120)
    f.sizeTexts = f.sizeTexts or {}
    f.sizeTexts[key] = name
    local function resize(by)
      local limits = SIZE_LIMITS[key]
      ns.db[key] = math.max(limits[1], math.min(limits[2], (ns.db[key] or 1) + by))
      Options.apply(key)
    end
    local plus = ns.button(page, "+", 28, function() resize(0.1) end)
    plus:SetPoint("TOPRIGHT", page, "TOPLEFT", right, y)
    local minus = ns.button(page, "-", 28, function() resize(-0.1) end)
    minus:SetPoint("RIGHT", plus, "LEFT", -4, 0)
  else
    -- a stepper: back, the choice with its place in the list, next
    local function step(by)
      return function()
        local list = CHOICES[key]
        ns.db[key] = list[(choiceAt(key) - 1 + by) % #list + 1][1]
        Options.apply(key)
      end
    end
    local forward = ns.button(page, ">", STEP_W, step(1))
    forward:SetPoint("TOPRIGHT", page, "TOPLEFT", right, y)
    local value = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    value:SetPoint("TOPRIGHT", forward, "TOPLEFT", 0, 0)
    value:SetWidth(VALUE_W)
    value:SetJustifyH("CENTER")
    local count = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    count:SetPoint("TOP", value, "BOTTOM", 0, -1)
    local back = ns.button(page, "<", STEP_W, step(-1))
    back:SetPoint("TOPRIGHT", forward, "TOPLEFT", -VALUE_W, 0)
    forward.prev, forward.value, forward.count = back, value, count
    local used = STEP_W * 2 + VALUE_W
    if key == "cue" then
      -- stepping through the sounds is silent; this plays the one chosen
      local play = ns.button(page, "Play", PLAY_W, function()
        if ns.db.cue ~= "off" then ns.Halo.playCue(ns.db.cue) end
      end)
      play:SetPoint("RIGHT", back, "LEFT", -6, 0)
      forward.play = play
      used = used + PLAY_W + 6
    end
    sub:SetWidth(W - 32 - used - 10)
    f.controls[key] = forward
  end
end

function Options.create()
  local most, counts = 0, {}
  for _, row in ipairs(ROWS) do
    counts[row[1]] = (counts[row[1]] or 0) + 1
    if counts[row[1]] > most then most = counts[row[1]] end
  end
  local f = ns.panel("SigilOptions", W, TOP + most * ROW_H + 44)
  Options.frame = f
  f.title:SetText("Sigil options")
  f.controls, f.rows, f.pages, f.tabs = {}, {}, {}, {}

  -- Beside the halo, not over it: the Halo tab previews on the halo itself.
  -- Only where it first opens; from there the player drags it.
  local halo = ns.Halo.frame
  local hx, sx = halo and halo:GetCenter(), UIParent:GetCenter()
  if hx and sx then
    hx = hx * (halo:GetScale() or 1)
    local side = hx <= sx and 1 or -1
    f:ClearAllPoints()
    f:SetPoint(side == 1 and "LEFT" or "RIGHT", UIParent, "CENTER", hx - sx + side * HALO_ROOM, 60)
  end

  -- a gold line under the tab that is open
  f.tabLine = f:CreateTexture(nil, "OVERLAY")
  f.tabLine:SetColorTexture(0.91, 0.73, 0.34, 1)
  f.tabLine:SetHeight(2)

  local gap = 4
  local tabWidth = (W - 32 - (#TABS - 1) * gap) / #TABS
  for i, tab in ipairs(TABS) do
    local id = tab[1]
    local b = ns.button(f, tab[2], tabWidth, function() Options.select(id) end)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * (tabWidth + gap), -40)
    f.tabs[id] = b
    local page = CreateFrame("Frame", nil, f)
    page:SetAllPoints(f)
    page.count = 0
    page:Hide()
    f.pages[id] = page
  end
  for _, row in ipairs(ROWS) do
    local page = f.pages[row[1]]
    addRow(f, page, -TOP - page.count * ROW_H, row)
    page.count = page.count + 1
  end

  local setup = ns.button(f, "Setup", 80, function() ns.Setup.show() end)
  setup:SetPoint("BOTTOMLEFT", 16, 12)
  local close = ns.button(f, "Close", 80, function() Options.hide() end)
  close:SetPoint("BOTTOMRIGHT", -16, 12)
  f:SetScript("OnHide", preview)   -- closed with Escape
end

function Options.refresh()
  local f, db = Options.frame, ns.db
  if not f then return end
  for _, row in ipairs(ROWS) do
    local kind, key = row[2], row[3]
    local control, r = f.controls[key], f.rows[key]
    local on, why = true, nil
    if NEEDS[key] then on, why = NEEDS[key](db) end
    r.disabled = not on
    r.sub:SetText(on and r.help or why)
    r.name:SetAlpha(on and 1 or 0.45)
    if kind == "check" then
      control:SetChecked(db[key] and true or false)
      setEnabled(control, on)
    elseif kind == "cycle" then
      local at, label = choiceAt(key)
      control.value:SetText(label)
      control.value:SetAlpha(on and 1 or 0.45)
      control.count:SetText(("%d of %d"):format(at, #CHOICES[key]))
      setEnabled(control, on)
      setEnabled(control.prev, on)
      if control.play then setEnabled(control.play, db.cue ~= "off") end
    end
  end
  local labels = { scale = "Halo size", iconScale = "Ability icon size", stackScale = "Stack arc size", swingScale = "Swing ring size" }
  for key, text in pairs(f.sizeTexts or {}) do
    text:SetText(("%s: %d%%"):format(labels[key], (db[key] or 1) * 100 + 0.5))
  end
end

function Options.select(tab)
  local f = Options.frame
  if not f or not f.pages[tab] then return end
  Options.tab = tab
  for id, page in pairs(f.pages) do
    if id == tab then
      page:Show()
      f.tabs[id]:LockHighlight()
      f.tabLine:ClearAllPoints()
      f.tabLine:SetPoint("TOPLEFT", f.tabs[id], "BOTTOMLEFT", 0, -1)
      f.tabLine:SetPoint("TOPRIGHT", f.tabs[id], "BOTTOMRIGHT", 0, -1)
    else
      page:Hide()
      f.tabs[id]:UnlockHighlight()
    end
  end
  preview()
end

function Options.hide()
  if not Options.frame then return end
  Options.frame:Hide()
  preview()
end

function Options.toggle()
  if not Options.frame then Options.create() end
  if Options.frame:IsShown() then Options.hide() return end
  if ns.Setup.frame then ns.Setup.frame:Hide() end        -- one window at a time
  Options.refresh()
  Options.frame:Show()
  Options.select(Options.tab)
end

-- A small entry in the game's own AddOns settings list that opens the window.
function Options.register()
  pcall(function()
    local canvas = CreateFrame("Frame")
    local text = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("TOPLEFT", 16, -16)
    text:SetText("Sigil has its own options window.")
    local open = ns.button(canvas, "Open Sigil options", 180, function() Options.toggle() end)
    open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -10)
    local category = Settings.RegisterCanvasLayoutCategory(canvas, "Sigil")
    Settings.RegisterAddOnCategory(category)
  end)
end
