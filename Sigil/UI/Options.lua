-- Options window. Plain checkboxes and click-to-cycle buttons, no dropdowns.
local _, ns = ...

local Options = {}
ns.Options = Options

local CHOICES = {
  consecration = { { "aoe", "3 or more enemies" }, { "always", "Always" }, { "never", "Never" } },
  recover = { { "seal", "Seal of Wisdom" }, { "blessing", "Blessing of Wisdom reminder" }, { "both", "Both" }, { "off", "Off" } },
  aura = { { "any", "Any aura" }, { "ret_aura", "Retribution Aura" }, { "devo_aura", "Devotion Aura" }, { "conc_aura", "Concentration Aura" } },
  cue = { { "ready", "Ready check sound" }, { "warning", "Loud warning" }, { "click", "Soft click" }, { "whisper", "Whisper chime" },
    { "ping", "Map ping" }, { "alarm", "Alarm clock" }, { "quest", "Quest complete" }, { "off", "No sound" } },
  flash = { { "pulse", "Pulsing ring" }, { "glow", "Soft glow" }, { "off", "Off" } },
  flashColor = { { "seal", "Seal colour" }, { "gold", "Gold" }, { "white", "White" }, { "blue", "Blue" }, { "green", "Green" } },
  iconSize = { { "normal", "Normal" }, { "large", "Fill the circle" } },
  pattern = { { "burst", "3 main seal, 1 second" }, { "even", "3 main seal, 3 second" } },
  primary = { { "auto", "Automatic" }, { "command", "Seal of Command" }, { "righteousness", "Seal of Righteousness" } },
  secondary = { { "auto", "Automatic" }, { "righteousness", "Seal of Righteousness" }, { "command", "Seal of Command" },
    { "wisdom", "Seal of Wisdom" }, { "light", "Seal of Light" }, { "justice", "Seal of Justice" }, { "none", "None (one seal)" } },
  opener = { { "off", "Off" }, { "elite", "Elites and bosses" }, { "always", "Every target" } },
  attackKeys = { { 1, "One key (Attack macro)" }, { 2, "Two keys (Judgement, Holy Strike)" } },
}

local ROWS = {
  { "check", "locked", "Lock position", "Unlock to drag the halo." },
  { "check", "showWhy", "Show the reason line", "A short line under the halo saying why." },
  { "check", "onlyCombat", "Only when fighting", "Hide the halo when you have no target." },
  { "check", "quiet", "Fade while attacking", "Faint ring and no text until a seal is called." },
  { "check", "weave", "Swap seals for Unsealed Wrath", "Turn off to stay on one seal." },
  { "cycle", "primary", "Main seal", "The seal you build stacks on first." },
  { "cycle", "secondary", "Second seal", "The seal you swap to." },
  { "cycle", "pattern", "Seal pattern", "3 and 3 costs less mana." },
  { "cycle", "opener", "Crusader opener", "Judge Seal of the Crusader first." },
  { "cycle", "attackKeys", "Attack keys", "Use two if the macro misfires." },
  { "cycle", "consecration", "Consecration", "Kept longer on big pulls." },
  { "cycle", "recover", "When mana runs low", "How Sigil helps you recover." },
  { "check", "upkeep", "Aura and blessing reminders", "Shown only when one is missing." },
  { "cycle", "aura", "Aura to keep up", "Warns if it's off or wrong." },
  { "check", "hojCue", "Hammer of Justice mark", "Shown just before Judgement is ready." },
  { "check", "howCue", "Hammer of Wrath mark", "Shown when the target is low enough." },
  { "check", "exorcismCue", "Exorcism mark", "Shown on undead and demons." },
  { "cycle", "cue", "Swap sound", "Click to hear each one." },
  { "cycle", "flash", "Swap flash", "How the halo shows a seal call." },
  { "cycle", "flashColor", "Flash colour", "Seal colour, or one fixed colour." },
  { "cycle", "iconSize", "Icon size", "Size of the spell icon in the circle." },
  { "check", "showText", "Show text", "Name, reason and reminders under the halo." },
  { "check", "showMana", "Mana bar", "The bar under the halo." },
  { "check", "showSwing", "Swing timer", "The outer ring that fills with each swing." },
  { "check", "minimap", "Minimap button", "Left-click opens this window." },
  { "check", "realStacks", "Use the game's stack count", "Exact in combat. Turn off to see Sigil's own count." },
  { "check", "debug", "Debug log", "Records every fight in detail. Saved on /reload." },
  { "check", "hideErrors", "Hide red error text", "Hides ALL red error messages, e.g. \"not ready yet\"." },
}

local function labelFor(key, value)
  for _, c in ipairs(CHOICES[key]) do
    if c[1] == value then return c[2] end
  end
  return tostring(value)
end

function Options.apply(key)
  local db = ns.db
  if key == "locked" or key == "scale" or key == "showMana" or key == "showSwing" or key == "iconSize" then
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
  if key == "cue" and db.cue ~= "off" then ns.Halo.playCue(db.cue) end
  if key == "hideErrors" and UIErrorsFrame then
    if db.hideErrors then pcall(UIErrorsFrame.UnregisterEvent, UIErrorsFrame, "UI_ERROR_MESSAGE")
    else pcall(UIErrorsFrame.RegisterEvent, UIErrorsFrame, "UI_ERROR_MESSAGE") end
  end
  if key == "primary" or key == "secondary" or key == "opener" or key == "recover" then ns.Game.scanKeys() end
  if key == "attackKeys" then
    if db.attackKeys ~= 2 then ns.Game.macroState = ns.Game.ensureMacro() end
    ns.Game.scanKeys()
  end
  if ns.refreshSetup then ns.refreshSetup() end
end

function Options.create()
  -- two columns, so the window stays short enough for any screen
  local COL, ROW_H = 400, 34
  local perColumn = math.ceil(#ROWS / 2)
  local f = ns.panel("SigilOptions", COL * 2, 64 + perColumn * ROW_H + 44)
  Options.frame = f
  f.title:SetText("Sigil options")
  f.controls = {}

  for i, row in ipairs(ROWS) do
    local kind, key, title, help = row[1], row[2], row[3], row[4]
    local column = i > perColumn and 1 or 0
    local x = column * COL
    local y = -44 - ((i - 1) % perColumn) * ROW_H
    local name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("TOPLEFT", x + 16, y)
    name:SetText(title)
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    sub:SetText(help)
    sub:SetJustifyH("LEFT")
    sub:SetWidth(kind == "check" and 320 or 170)
    if sub.SetWordWrap then sub:SetWordWrap(false) end
    if kind == "check" then
      local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
      cb:SetSize(24, 24)
      cb:SetPoint("TOPRIGHT", f, "TOPLEFT", x + COL - 16, y + 2)
      cb:SetScript("OnClick", function(self)
        ns.db[key] = self:GetChecked() and true or false
        Options.apply(key)
      end)
      f.controls[key] = cb
    else
      -- left click: the next choice; right click: the one before
      local b = ns.button(f, "", 190, function(self, mouse)
        local list = CHOICES[key]
        local at = 1
        for n, c in ipairs(list) do if c[1] == ns.db[key] then at = n end end
        local step = mouse == "RightButton" and -1 or 1
        ns.db[key] = list[(at - 1 + step) % #list + 1][1]
        self:SetText(labelFor(key, ns.db[key]))
        Options.apply(key)
      end)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b:SetPoint("TOPRIGHT", f, "TOPLEFT", x + COL - 16, y)
      f.controls[key] = b
    end
  end

  local bottom = -44 - perColumn * ROW_H - 4
  local size = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  size:SetPoint("TOPLEFT", 16, bottom)
  f.sizeText = size
  local function resize(by)
    ns.db.scale = math.max(ns.Halo.MIN_SCALE, math.min(ns.Halo.MAX_SCALE, (ns.db.scale or 1) + by))
    Options.apply("scale")
    Options.refresh()
  end
  local minus = ns.button(f, "-", 28, function() resize(-0.1) end)
  minus:SetPoint("TOPLEFT", 120, bottom + 4)
  local plus = ns.button(f, "+", 28, function() resize(0.1) end)
  plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)

  local setup = ns.button(f, "Setup", 80, function() ns.Setup.show() end)
  setup:SetPoint("BOTTOMLEFT", 16, 12)
  local close = ns.button(f, "Close", 80, function() f:Hide() end)
  close:SetPoint("BOTTOMRIGHT", -16, 12)
  local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("RIGHT", close, "LEFT", -12, 0)
  hint:SetText("Right-click a choice to go back.")
end

function Options.refresh()
  local f = Options.frame
  if not f then return end
  for _, row in ipairs(ROWS) do
    local kind, key = row[1], row[2]
    local control = f.controls[key]
    if kind == "check" then control:SetChecked(ns.db[key] and true or false)
    else control:SetText(labelFor(key, ns.db[key])) end
  end
  f.sizeText:SetText(("Size: %d%%"):format((ns.db.scale or 1) * 100 + 0.5))
end

function Options.toggle()
  if not Options.frame then Options.create() end
  if Options.frame:IsShown() then Options.frame:Hide() return end
  if ns.Setup.frame then ns.Setup.frame:Hide() end        -- one window at a time
  Options.refresh()
  Options.frame:Show()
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
