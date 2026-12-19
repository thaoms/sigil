-- Loads the whole addon against a fake game client and plays a fight.
-- Run with: luajit tests/mock.lua   (from the repo root)
local out = print
local SECRET = newproxy(true)          -- any arithmetic or ordering on it errors, like a real secret
local clock = 100
local errors = {}

local Widget = {}
Widget.__index = function(self, key)
  local known = rawget(Widget, key)
  if known then return known end
  if type(key) == "string" and key:match("^%u") then return function() return nil end end   -- any widget method
  return nil
end
local function widget(kind)
  return setmetatable({ kind = kind, scripts = {}, events = {}, shown = true, children = {} }, Widget)
end
local frames = {}
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:RegisterEvent(e) if e == "COMBAT_LOG_EVENT_UNFILTERED" or e == "LEARNED_SPELL_IN_TAB" then error("bad event") end self.events[e] = true end
function Widget:RegisterUnitEvent(e) self.events[e] = true end
function Widget:UnregisterEvent(e) self.events[e] = nil end
function Widget:CreateTexture() return widget("Texture") end
function Widget:CreateFontString() return widget("FontString") end
function Widget:CreateAnimationGroup() return widget("AnimationGroup") end
function Widget:CreateAnimation() return widget("Animation") end
function Widget:SetText(t) self.text = t end
function Widget:GetText() return self.text end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:IsShown() return self.shown end
function Widget:SetAlpha(a) self.alpha = a end
function Widget:SetTexture(t) self.texture = t end
function Widget:GetFrameLevel() return 1 end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Widget:SetChecked(v) self.checked = v end
function Widget:GetChecked() return self.checked end
function Widget:Enable() self.enabled = true end
function Widget:Disable() self.enabled = false end
function Widget:SetCooldown(a, b) self.cooldown = { a, b } end
function Widget:SetTexCoord(...) self.texCoord = table.concat({ ... }, " ") end

function CreateFrame(kind, name)
  local f = widget(kind)
  frames[#frames + 1] = f
  if name then _G[name] = f end
  return f
end
UIParent, UIErrorsFrame, UISpecialFrames = widget("Frame"), widget("Frame"), {}
Minimap, GameTooltip = widget("Frame"), widget("Frame")
function Minimap:GetCenter() return 100, 100 end
function Minimap:GetEffectiveScale() return 1 end
function GetCursorPosition() return 100, 200 end
function GetTime() return clock end
function issecretvalue(v) return v == SECRET end
function print() end   -- the addon's chat output
function date() return "2026-11-20 12:00:00" end
SlashCmdList = {}
SOUNDKIT = {}
function PlaySound() end
function PlaySoundFile() return true end
-- Timers run at once, but the clock moves on by their delay first, so a
-- callback that checks the time sees it has passed.
C_Timer = { After = function(seconds, fn) clock = clock + (seconds or 0); fn() end }
C_Secrets = { ShouldAurasBeSecret = function() return world.combat end }
Enum = { SpellBookSpellBank = { Player = 0 } }
Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = function() end }

world = {
  combat = false, target = true, mana = 2000, form = 1, inGroup = false,
  known = { [20271] = true, [679] = true, [678] = true, [1866] = true, [879] = true, [26573] = true, [853] = true,
            [20375] = true, [20915] = true, [20154] = true, [21084] = true, [20166] = true, [7294] = true, [19740] = true, [19742] = true },
  cost = { [20271] = 60, [1866] = 80, [879] = 85, [26573] = 320, [853] = 55, [20915] = 140, [21084] = 110, [20166] = 60, [19740] = 90, [19742] = 70,
           [679] = 40, [678] = 60, [20375] = 100, [20154] = 70 },
  cooling = {}, auras = {}, actions = {}, macros = {}, bindings = {},
}
for i = 1, 12 do world.bindings["ACTIONBUTTON" .. i] = tostring(i % 10) end

function UnitClass() return "Paladin", "PALADIN" end
function UnitLevel() return 40 end
function UnitName() return "Plains Boar" end
function UnitGUID() return world.guid or "Creature-0-1" end
function UnitClassification() return world.classification or "normal" end
function UnitExists(u) return (u == "target" and world.target) or false end
function UnitCanAttack() return true end
function UnitIsDead() return false end
function UnitAffectingCombat() return world.combat end
function UnitPower() return SECRET end
function UnitPowerMax() return 2162 end
function UnitCreatureType() local c = world.creature or { "Beast", 1 } return c[1], c[2] end
function IsInGroup() return world.inGroup end
function InCombatLockdown() return world.combat end
function GetShapeshiftForm() return world.form end
function GetNumShapeshiftForms() return 3 end
function GetShapeshiftFormInfo(i) return 1, true, true, ({ 465, 7294, 19746 })[i] end
function GetBuildInfo() return "1.60.1", "70959", "Nov 2026", 16001 end
function GetActionInfo(slot) local a = world.actions[slot] if a then return a[1], a[2] end end
function GetActionText(slot) local a = world.actions[slot] return a and a[3] end
function GetBindingKey(b) return world.bindings[b] end
function ClearCursor() world.cursor = nil end
function PickupMacro(n) world.cursor = { "macro", 20271, n } end
function PlaceAction(slot) world.actions[slot] = world.cursor; world.cursor = nil end
function GetMacroIndexByName(n) return world.macros[n] and 121 or 0 end
function GetMacroBody() return world.macros.SigilAttack end
function CreateMacro(n, _, body) if world.combat then error("combat") end world.macros[n] = body return 121 end
function EditMacro(_, _, _, body) world.macros.SigilAttack = body return 121 end

C_SpellBook = {
  IsSpellKnown = function(id) return world.known[id] or false end,
  GetNumSpellBookSkillLines = function() return 0 end,
}
C_Spell = {
  GetSpellTexture = function(id) return 130000 + id end,
  GetSpellName = function(id)
    local names = { [20271] = "Judgement", [1866] = "Holy Strike", [879] = "Exorcism", [26573] = "Consecration", [853] = "Hammer of Justice", [24275] = "Hammer of Wrath",
      [20915] = "Seal of Command", [21084] = "Seal of Righteousness", [20166] = "Seal of Wisdom", [7294] = "Retribution Aura", [19740] = "Blessing of Might" }
    return names[id] or ("Spell " .. id)
  end,
  IsSpellInRange = function(id, unit) if unit and unit:find("nameplate") then return (world.near or {})[unit] end return true end,
  IsSpellUsable = function(id)
    local c = world.cost[id] or 0
    if world.unusable and world.unusable[id] then return false, false end
    return world.mana >= c, world.mana < c
  end,
  GetSpellCooldown = function(id)
    local active = (world.cooling[id] or 0) > clock
    return { isActive = active, isEnabled = true, duration = world.combat and SECRET or 0, startTime = world.combat and SECRET or 0 }
  end,
  GetSpellPowerCost = function(id) local c = world.cost[id] return c and { { type = 0, cost = c } } or {} end,
  PickupSpell = function(id) world.cursor = { "spell", id } end,
}
C_UnitAuras = {
  GetPlayerAuraBySpellID = function(id) if world.combat then return nil end return world.auras[id] end,
  GetAuraDataByIndex = function() if world.combat then error("Auras cannot be accessed when secret") end return nil end,
}

local ns = {}
for line in io.lines("Sigil/Sigil.toc") do
  if line:match("%.lua$") then
    local chunk, err = loadfile("Sigil/" .. line:gsub("\\", "/"))
    assert(chunk, err)
    chunk("Sigil", ns)
  end
end

local function fire(event, ...)
  for _, f in ipairs(frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end
local function tick(seconds)
  local steps = math.floor(seconds / 0.06 + 0.5)
  for _ = 1, steps do
    clock = clock + 0.06
    for _, f in ipairs(frames) do
      if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.06) end
    end
  end
end
local function cast(id, cd)
  world.mana = world.mana - (world.cost[id] or 0)
  if cd then world.cooling[id] = clock + cd end
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id)
end

local passed, failed = 0, 0
local function expect(what, got, want)
  if got == want then passed = passed + 1 else failed = failed + 1; out("FAIL " .. what .. ": expected " .. tostring(want) .. ", got " .. tostring(got)) end
end
local function shown()
  local f = ns.Halo.frame
  local key = f.key.text
  return (f.name.text or "") .. ((key and key ~= "") and ("  [" .. key .. "]") or "")
end

fire("ADDON_LOADED", "Sigil")
fire("PLAYER_LOGIN")
expect("started", ns.ready, true)
expect("debug log is off by default", ns.db.debug, false)
ns.Game.log("swing test"); expect("nothing is recorded with debug off", #SigilCharDB.log, 0)
ns.Game.log("tick error: test"); expect("errors are always recorded", #SigilCharDB.log, 1)
SigilCharDB.log = {}; ns.db.debug = true
ns.db.pattern = "burst"      -- the fight below plays the 3-and-1 pattern
expect("fading while attacking is on by default", ns.db.quiet, true)
ns.db.quiet = false          -- the fight below reads the name and reason on every call
expect("start error", SigilDB.startError, nil)
expect("there is no stun setting", ns.db.stun, nil)
expect("macro created", world.macros.SigilAttack, "#showtooltip Holy Strike\n/startattack\n/cast Judgement\n/cast Holy Strike")
expect("holy strike resolves to highest known rank", ns.Game.known.holy_strike, 1866)
expect("unsealed wrath assumed", ns.Game.unsealedWrathHow, "assumed")
expect("setup window opened", SigilSetup ~= nil and SigilSetup.shown, true)

-- setup: nothing on the bar yet, slot 2 already holds something else
world.actions[2] = { "spell", 635 }
ns.Game.scanKeys()
ns.Setup.show()
ns.Setup.placeClicked()                       -- shows the plan
expect("plan asks for confirm", ns.Setup.frame.place.text, "Confirm")
ns.Setup.placeClicked()                       -- confirms
expect("attack placed on 1", world.actions[1] and world.actions[1][3], "SigilAttack")
expect("slot 2 untouched", world.actions[2][2], 635)
expect("command went to the next free slot", world.actions[3] and world.actions[3][2], 20915)
expect("attack key found", ns.Game.keyFor("attack"), "1")
expect("command key found", ns.Game.keyFor("command"), "3")

-- a fight
world.combat = true
fire("PLAYER_REGEN_DISABLED")
tick(0.2)
expect("no seal: calls command", shown(), "Seal of Command  [3]")
cast(20915); tick(0.2)
expect("quiet attack state", shown(), "Attack  [1]")
expect("reason line", ns.Halo.frame.why.text, "Building stacks: 0 of 3.")
for i = 1, 3 do
  fire("PLAYER_SWING", 3.3, 0)
  cast(20271, 8); tick(1.0); cast(1866, 10); tick(2.3)
end
expect("three stacks: calls righteousness", shown(), "Seal of Righteousness  [4]")
expect("swing ring was driven", ns.Halo.frame.swing.cooldown ~= nil, true)
cast(21084); tick(0.2)
expect("waiting for release", ns.Halo.frame.why.text, "Your next swing releases the stacks.")
fire("PLAYER_SWING", 3.3, 0); tick(0.2)
expect("after release: back to command", shown(), "Seal of Command  [3]")
cast(20915); tick(0.2)

-- a miss is undone when solo
fire("PLAYER_SWING", 3.3, 0); tick(0.5)
expect("swing released righteousness and stored command", ns.Game.tracker.stored, "command")
cast(1866, 10)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1); tick(0.1)
expect("a dodge right after an ability is the ability's", ns.Game.tracker.stored, "command")
tick(0.3)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1); tick(0.1)
expect("a later parry undoes the swing", ns.Game.tracker.stored, "righteousness")
expect("miss counted", ns.Game.stats.misses, 1)
fire("UNIT_COMBAT", "target", "MISS", "", 0, 1); tick(0.1)
expect("one swing is only undone once", ns.Game.stats.misses, 1)
cast(26573, 8); tick(0.3)
fire("PLAYER_SWING", 3.3, 0); tick(0.7)
local storedC, stacksC = ns.Game.tracker.stored, ns.Game.tracker.stacks
fire("UNIT_COMBAT", "target", "MISS", "", 0, 1); tick(0.1)
expect("a miss just after Consecration is not counted", ns.Game.stats.misses, 1)
expect("the swing after Consecration is kept", ns.Game.tracker.stacks, stacksC)
expect("and its seal", ns.Game.tracker.stored, storedC)
tick(2)
world.inGroup = true
fire("PLAYER_SWING", 3.3, 0); tick(0.5)
local missesBefore = ns.Game.stats.misses
local storedBefore, stacksBefore = ns.Game.tracker.stored, ns.Game.tracker.stacks
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1); tick(0.1)
expect("in a group a miss is not counted", ns.Game.stats.misses, missesBefore)
expect("in a group the swing is kept", ns.Game.tracker.stored, storedBefore)
expect("in a group the stacks are kept", ns.Game.tracker.stacks, stacksBefore)
world.inGroup = false
cast(20915); fire("PLAYER_SWING", 3.3, 0); tick(0.3)
world.known[99999] = true
C_Spell.GetSpellName = (function(old) return function(id) if id == 99999 then return "Seal of Righteousness" end return old(id) end end)(C_Spell.GetSpellName)
cast(99999); tick(0.1)
expect("a seal's extra hit is not mistaken for casting the seal", ns.Game.tracker.seal, "command")

-- secret payloads must not break anything
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", SECRET)
fire("PLAYER_SWING", SECRET, SECRET)
fire("UNIT_COMBAT", SECRET, SECRET, SECRET, SECRET, SECRET)
tick(0.2)

-- mana runs down
world.mana = 300; tick(0.3)
expect("low mana level", ns.Game.lastLevel, 2)
world.mana = 100; tick(0.3)
expect("nearly empty calls wisdom", shown():match("^Seal of Wisdom") ~= nil, true)
cast(20166); world.mana = 100; tick(0.3)
expect("recovering", ns.Halo.frame.why.text, "Recovering mana.")
world.mana = 2000; tick(0.3)
expect("mana back: command again", shown():match("^Seal of Command") ~= nil, true)

-- after the fight the real buffs are compared and adopted
world.combat = false
world.auras[20915] = { expirationTime = clock + 20 }
world.auras[1311703] = { applications = 2, expirationTime = clock + 9 }
fire("PLAYER_REGEN_ENABLED"); tick(0.2)
expect("adopted real stacks", ns.Game.tracker.stacks, 2)
expect("comparison counted", ns.Game.stats.compared, 1)
expect("kill time tallied for the mob and pattern", ns.db.kills["Plains Boar (40)"].burst.fights, 1)
ns.db.kills["Only Even (40)"] = { even = { fights = 1, seconds = 12, seals = 1 } }
ns.db.kills["Both (40)"] = { even = { fights = 2, seconds = 30, seals = 2 }, burst = { fights = 1, seconds = 14, seals = 2 } }
local both, single = ns.Game.compareLines()
expect("mob fought with both patterns", both[1], "Both (40): 3 and 1 14.0s over 1 fight, 3 and 3 15.0s over 2 fights")
expect("mob fought with one pattern", single[1], "Only Even (40): 3 and 3 12.0s over 1 fight")
SlashCmdList.SIGIL("compare")

-- kill times only compare like with like: same level, seal pair and opener
do
  local function fight(seconds)
    world.combat = true; fire("PLAYER_REGEN_DISABLED")
    clock = clock + seconds
    world.combat = false; fire("PLAYER_REGEN_ENABLED"); tick(0.2)
  end
  expect("the list says what it was measured with", ns.db.killsLabel, "level 40, Seal of Command and Seal of Righteousness")
  local before = ns.db.kills["Plains Boar (40)"].burst.fights
  ns.db.weave = false; fight(8)
  expect("a fight without seal swapping is not a pattern's kill time", ns.db.kills["Plains Boar (40)"].burst.fights, before)
  ns.db.weave = true; fight(8)
  expect("same setup: tallied", ns.db.kills["Plains Boar (40)"].burst.fights, before + 1)
  ns.db.opener = "always"; fight(8)
  expect("an opener the character hasn't learned changes nothing", ns.db.kills["Plains Boar (40)"].burst.fights, before + 2)
  ns.db.opener = "off"
  local oldLevel = UnitLevel
  UnitLevel = function(unit) return unit == "player" and 41 or 40 end
  fight(8)
  expect("a new level starts the list again", ns.db.kills["Both (40)"], nil)
  expect("and the fight counts in the new list", ns.db.kills["Plains Boar (40)"].burst.fights, 1)
  expect("the list says the new level", ns.db.killsLabel, "level 41, Seal of Command and Seal of Righteousness")
  UnitLevel = oldLevel
  SlashCmdList.SIGIL("compare reset")
  expect("compare reset clears the list", ns.db.kills, nil)
end

-- a swap sound that does not play is recorded once, without the debug log
do
  local oldPlay, debug, log = PlaySound, ns.db.debug, SigilCharDB.log
  ns.db.debug = false; SigilCharDB.log = {}
  PlaySound = function() return false end
  ns.Halo.playCue("ping"); ns.Halo.playCue("ping")
  expect("a sound that did not play is recorded once", #SigilCharDB.log, 1)
  expect("as an error", SigilCharDB.log[1]:find("error: sound ping", 1, true) ~= nil, true)
  -- a sound file the game can't play comes back as nothing at all
  local oldFile = PlaySoundFile
  PlaySoundFile = function() return nil end
  ns.Halo.playCue("harp")
  expect("a sound file that did not play is recorded too", #SigilCharDB.log, 2)
  PlaySoundFile = oldFile
  PlaySound, ns.db.debug, SigilCharDB.log = oldPlay, debug, log
end

do
  local oldPlay, plays = PlaySound, 0
  PlaySound = function() plays = plays + 1 return true end
  local f = ns.Halo.frame
  local oldTrigger, oldCue, oldKeys, oldNext, oldSide =
    ns.db.cueTrigger, ns.db.cue, ns.db.showKeys, ns.db.showNext, ns.db.showSide
  ns.db.cue, ns.db.cueTrigger = "ping", "twist"
  local function twist(stacks, settings)
    return ns.Engine.decide({ combat = true, target = true, seal = "command", sealRemains = 20,
      stored = "command", stacks = stacks, manaLevel = 3, known = { command = true, righteousness = true } }, settings or {})
  end
  f.lastCue = nil
  ns.Halo.render(twist(2))
  expect("twist sound does not play on the seal call at two stacks", plays, 0)
  ns.Halo.render(twist(3))
  expect("twist sound plays when the third stack is ready", plays, 1)
  ns.Halo.render(twist(3, { weave = false }))
  expect("twist sound does not play while weaving is off", plays, 1)
  ns.db.showKeys, ns.db.showNext, ns.db.showSide = false, false, false
  ns.Halo.render({ main = { id = "command", why = "No seal.", urgent = true }, stacks = 0,
    next = "righteousness", side = { "exorcism" }, marks = {} })
  expect("keybinds can be hidden", f.key.text, "")
  expect("next and side spells can be hidden", f.orbs[1].shown, false)
  ns.db.cueTrigger, ns.db.cue, ns.db.showKeys, ns.db.showNext, ns.db.showSide =
    oldTrigger, oldCue, oldKeys, oldNext, oldSide
  PlaySound = oldPlay
end

-- a new character gets the calm flash colour
expect("the swap flash is gold unless the player picks the seal colour", ns.Data.defaults.flashColor, "gold")

-- the options window: four tabs, steppers, a silent sound list, greyed-out
-- rows and a preview of the halo
do
  local O = ns.Options
  local saved = {}
  for _, k in ipairs({ "cue", "flash", "weave", "secondary", "showText", "upkeep" }) do saved[k] = ns.db[k] end
  O.toggle()
  local f = O.frame
  expect("options open on the Halo tab", f.pages.halo.shown, true)
  expect("the other tabs are hidden", f.pages.seals.shown, false)
  for _, tab in ipairs({ "halo", "seals", "marks", "advanced" }) do
    expect("the " .. tab .. " tab fits one column", f.pages[tab].count <= 17, true)
  end
  O.select("seals")
  expect("picking a tab shows it", f.pages.seals.shown, true)
  expect("and hides the one before", f.pages.halo.shown, false)

  local c = f.controls.cue
  ns.db.cue = "bell"; O.refresh()
  expect("the stepper shows the choice", c.value.text, "Bell")
  expect("and where it is in the list", c.count.text, "1 of 17")
  local played, oldPlay, oldFile = 0, PlaySound, PlaySoundFile
  PlaySound = function() played = played + 1 return true end
  PlaySoundFile = PlaySound
  c.scripts.OnClick(c)
  expect("next: the following choice", ns.db.cue, "chime")
  expect("the label follows", c.value.text, "Chime")
  c.prev.scripts.OnClick(c.prev)
  expect("back: the choice before", ns.db.cue, "bell")
  c.prev.scripts.OnClick(c.prev)
  expect("back from the first choice wraps to the last", ns.db.cue, "off")
  expect("stepping through the sounds plays none of them", played, 0)
  expect("no sound chosen: nothing to play", c.play.enabled, false)
  c.scripts.OnClick(c)
  expect("a sound chosen: Play is on", c.play.enabled, true)
  c.play.scripts.OnClick(c.play)
  expect("Play plays the chosen sound", played, 1)
  PlaySound, PlaySoundFile = oldPlay, oldFile

  -- Sigil's own sounds are files at three volumes; the game's can't be turned up or down
  do
    local paths, oldFile, volume = {}, PlaySoundFile, ns.db.volume
    PlaySoundFile = function(path, channel) paths[#paths + 1] = path .. " on " .. tostring(channel) return true end
    ns.db.volume = "normal"; ns.Halo.playCue("bell")
    expect("a Sigil sound is played from its file", paths[1], "Interface\\AddOns\\Sigil\\Media\\Sounds\\bell.wav on Master")
    ns.db.volume = "loud"; ns.Halo.playCue("bell")
    expect("loud: the loud file", paths[2], "Interface\\AddOns\\Sigil\\Media\\Sounds\\bell_loud.wav on Master")
    ns.db.volume = "quiet"; ns.Halo.playCue("gong")
    expect("quiet: the quiet file", paths[3], "Interface\\AddOns\\Sigil\\Media\\Sounds\\gong_quiet.wav on Master")
    PlaySoundFile = oldFile
    local own, missing = 0, 0
    for _, sound in pairs(ns.Halo.SOUNDS) do
      if sound.file then
        own = own + 1
        for _, suffix in pairs(ns.Halo.VOLUMES) do
          local fh = io.open("Sigil/Media/Sounds/" .. sound.file .. suffix .. ".wav", "rb")
          if fh then fh:close() else missing = missing + 1 end
        end
      end
    end
    expect("nine sounds of Sigil's own", own, 9)
    expect("each is in the addon at every volume", missing, 0)
    expect("a new character starts at normal volume", ns.Data.defaults.volume, "normal")
    ns.db.cue = "bell"; O.refresh()
    expect("a Sigil sound: the volume can be picked", f.rows.volume.disabled, false)
    ns.db.cue = "ready"; O.refresh()
    expect("a game sound: no volume to pick", f.rows.volume.disabled, true)
    expect("and the row says why", f.rows.volume.sub.text, "Game sounds play at the game's own volume.")
    ns.db.cue = "off"; O.refresh()
    expect("no sound: no volume to pick", f.rows.volume.disabled, true)
    ns.db.volume = volume
  end

  ns.db.flash = "off"; O.refresh()
  expect("flash off: the colour row is greyed out", f.rows.flashColor.disabled, true)
  expect("and says why", f.rows.flashColor.sub.text, "Swap flash is off.")
  expect("its buttons are off", f.controls.flashColor.enabled, false)
  ns.db.flash = "pulse"; O.refresh()
  expect("flash on: the colour row is back", f.rows.flashColor.disabled, false)
  expect("with its own help line", f.rows.flashColor.sub.text, "Seal colour, or one fixed colour.")
  ns.db.weave = false; O.refresh()
  expect("no seal swapping: no second seal to pick", f.rows.secondary.disabled, true)
  expect("no seal swapping: no pattern to pick", f.rows.pattern.disabled, true)
  ns.db.weave = true; ns.db.secondary = "none"; O.refresh()
  expect("swapping on: the second seal can be picked", f.rows.secondary.disabled, false)
  expect("one seal: no pattern to pick", f.rows.pattern.disabled, true)
  ns.db.showText = false; ns.db.upkeep = false; O.refresh()
  expect("no text: no reason line to show", f.rows.showWhy.disabled, true)
  expect("no reminders: no aura to pick", f.rows.aura.disabled, true)
  for k, v in pairs(saved) do ns.db[k] = v end
  O.refresh()
  expect("every row is live again", f.rows.showWhy.disabled or f.rows.aura.disabled or f.rows.pattern.disabled, false)

  -- the Halo tab plays the demo on the halo, so a change of look can be seen
  expect("no preview on another tab", ns.demo, nil)
  O.select("halo")
  expect("the Halo tab previews the halo", ns.demo ~= nil, true)
  O.select("marks")
  expect("leaving the tab stops the preview", ns.demo, nil)
  O.select("halo"); O.hide()
  expect("closing the window stops the preview", ns.demo, nil)
  expect("the window is closed", f.shown, false)
  O.toggle()
  expect("it opens on the tab last used", f.pages.halo.shown, true)
  ns.Game.inCombat = true
  O.select("marks"); O.select("halo")
  expect("no preview during a fight", ns.demo, nil)
  ns.Game.inCombat = false
  O.select("marks")
  ns.toggleDemo()
  O.select("advanced"); O.hide()
  expect("a demo the player started is left playing", ns.demo ~= nil, true)
  ns.toggleDemo()
end

-- crusader opener on an elite
world.known[21082] = true; world.cost[21082] = 90; ns.Game.scanSpells()
ns.db.opener = "elite"; world.classification = "elite"
ns.Game.tracker.seal = nil; world.target = true; tick(0.2)
expect("elite target: opener is called", ns.Halo.frame.name.text, "Spell 21082")
cast(21082); tick(0.2); cast(20271, 8); tick(0.2)
expect("after the marking Judgement: main seal", ns.Halo.frame.name.text, "Seal of Command")
cast(20915); tick(0.2)
ns.db.opener = "off"; world.classification = nil

-- aura reminders
world.form = 0; tick(0.2)
expect("no aura is reported", (ns.Halo.frame.marks.text or ""):find("No aura active", 1, true) ~= nil, true)
ns.db.aura = "ret_aura"; world.form = 1; tick(0.2)
expect("wrong aura is reported", (ns.Halo.frame.marks.text or ""):find("Switch to Retribution Aura", 1, true) ~= nil, true)
world.form = 2; tick(0.2)
expect("right aura: no reminder", (ns.Halo.frame.marks.text or ""):find("aura", 1, true), nil)

-- minimap button
local mb = SigilMinimapButton
expect("minimap button exists", mb ~= nil and mb.shown, true)
if ns.Options.frame then ns.Options.frame:Hide() end; mb.scripts.OnClick(mb, "LeftButton")
expect("left-click opens options", ns.Options.frame.shown, true)
mb.scripts.OnClick(mb, "RightButton")
expect("right-click opens setup", ns.Setup.frame.shown, true)
mb.scripts.OnEnter(mb); mb.scripts.OnLeave(mb)
mb.scripts.OnDragStart(mb); mb.scripts.OnUpdate(mb); mb.scripts.OnDragStop(mb)
expect("dragging moves it around the edge", math.floor(ns.db.minimapAngle + 0.5), 90)
Sigil_OnAddonCompartmentClick()

-- cooldown manager watching
BuffIconCooldownViewer = widget("Frame")
local echoItem = setmetatable({ cooldownID = 200341 }, { __index = function() return nil end })
local sealItem = setmetatable({ cooldownID = 200339, auraInstanceID = SECRET }, { __index = function() return nil end })
function BuffIconCooldownViewer:GetChildren() return echoItem, sealItem end
world.combat = true; fire("PLAYER_REGEN_DISABLED"); tick(1.0)
expect("cooldown manager button found", ns.Game.cdm.found[200341], "BuffIconCooldownViewer")
ns.Game.tracker.seal, ns.Game.tracker.sealExpires = "command", clock + 30
sealItem.auraInstanceID = nil; tick(0.8)
expect("a down seal bit never erases the counted seal", ns.Game.tracker.seal, "command")
expect("a persistent seal disagreement is marked uncertain", ns.Game.sealUncertain, true)
sealItem.auraInstanceID = SECRET
echoItem.auraInstanceID = SECRET; tick(0.6)
expect("a matching seal signal clears the uncertainty", ns.Game.sealUncertain, nil)
expect("a secret instance id reads as up", ns.Game.readCooldownManager().echo, true)
local stackFs = widget("FontString"); stackFs.text = SECRET
echoItem.Applications = setmetatable({ Applications = stackFs }, { __index = function() return nil end })
tick(0.6)
expect("the button's stack number is left alone", ns.Halo.frame.real, nil)
expect("the arcs keep showing", ns.Halo.frame.stacks[1].alpha, 1)
echoItem.auraInstanceID = nil; tick(0.6)
expect("no stacks reads as down", ns.Game.readCooldownManager().echo, false)
echoItem.auraInstanceID = SECRET; tick(0.6)
-- the Cooldown Manager says stacks exist while Sigil counts none
ns.Game.tracker.stacks, ns.Game.tracker.stored = 0, nil
fire("PLAYER_SWING", 3.3, 0); ns.Game.tracker.stacks, ns.Game.tracker.stored = 0, nil
tick(1.5)
expect("stacks shown, none counted: don't guess the seal or count", ns.Game.tracker.stacks, 0)
expect("a persistent stack disagreement is marked uncertain", ns.Game.stackUncertain, true)
-- a Seal of Command extra hit while Righteousness is up and Sigil saw no release
cast(21084); tick(0.2)
ns.Game.tracker.stored, ns.Game.tracker.stacks = "righteousness", 2
fire("PLAYER_SWING", 3.3, 0); ns.Game.tracker.stored, ns.Game.tracker.stacks, ns.Game.tracker.lastRelease = "righteousness", 3, nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20424); tick(0.1)
expect("command proc evidence resets the count", ns.Game.tracker.stacks, 1)
local fixes = ns.Game.cdm.fixes
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 20424); tick(0.1)
expect("only one correction per swing", ns.Game.cdm.fixes, fixes)
echoItem.Applications = nil; tick(0.6)
cast(20915); tick(0.2)
world.combat = false; fire("PLAYER_REGEN_ENABLED"); tick(0.2)

-- enemies near you: only nameplates within range count
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
local oldExists = UnitExists
UnitExists = function(u) return u:find("nameplate") and true or oldExists(u) end
world.combat = true
world.near = { nameplate1 = true, nameplate2 = false, nameplate3 = false }
expect("only enemies in range are counted", ns.Game.enemies(), 1)
world.near = { nameplate1 = true, nameplate2 = true, nameplate3 = true }
expect("a pack next to you counts fully", ns.Game.enemies(), 3)
world.near = {}
expect("no range answer: count every enemy in combat", ns.Game.enemies(), 3)
UnitExists = oldExists; world.near = nil
world.combat = false

-- dying clears the seal and stacks
ns.Game.tracker:castSeal("command", clock); ns.Game.tracker.stacks, ns.Game.tracker.stored = 2, "command"
fire("PLAYER_DEAD"); tick(0.1)
expect("death clears the seal", ns.Game.tracker.seal, nil)
expect("death clears the stacks", ns.Game.tracker.stacks, 0)

-- the after-fight check waits until the last swing has settled
do
  local plainAfter, queued, waited = C_Timer.After, nil, nil
  C_Timer.After = function(seconds, fn) queued, waited = fn, seconds end
  local compared = ns.Game.stats.compared or 0
  ns.Game.swingAt = clock - 0.1
  ns.Game.compareDue = true
  fire("UNIT_AURA", "player")
  expect("no after-fight check right after a swing", ns.Game.stats.compared or 0, compared)
  expect("check waits out the rest of half a second", waited and math.floor(waited * 10 + 0.5), 4)
  fire("UNIT_AURA", "player")
  expect("only one wait is queued", ns.Game.stats.compared or 0, compared)
  C_Timer.After = plainAfter
  clock = clock + waited; queued()
  expect("check runs once the swing has settled", ns.Game.stats.compared, compared + 1)
end

-- game-drawn stacks: the game's aura display fills the arcs itself
expect("without the aura display nothing is built", ns.Native.ready, false)
local containers = {}
local plainCreateFrame = CreateFrame
CreateFrame = function(kind, name, parent, template)
  local f = plainCreateFrame(kind, name)
  if kind == "AuraContainer" then
    containers[#containers + 1] = f
    f.template = template
    function f:SetUnit(u) self.unit = u end
    function f:AddAuraSlot(slot, filter, opts) self.slot = { name = slot, filter = filter, opts = opts } end
  end
  return f
end
CustomAuraContainerAuraProcessingPolicy, C_AuraContainerUtil = { None = 0 }, {}
local function gameButton(refuseLowerBound)
  local b = widget("Button")
  function b:SetApplicationBar(bar, o)
    if refuseLowerBound and o.minApplications then error("unknown option minApplications") end
    self.bar, self.range = bar, o
  end
  return b
end
world.combat = true
ns.Native.build()
expect("not built in combat", ns.Native.ready, false)
expect("waits for combat to end", #containers, 0)
world.combat = false; fire("PLAYER_REGEN_ENABLED")
expect("built when combat ends", ns.Native.ready, true)
local echoes = 0
for _ in pairs(ns.Data.echo) do echoes = echoes + 1 end
expect("three arcs for every seal's Echo", #containers, echoes * 3)
local perEcho, ranges, wrongSlot = {}, {}, 0
for _, c in ipairs(containers) do
  local ids = c.slot.opts.candidateFilters.includeSpellIDs
  local n, id = 0, nil
  for k in pairs(ids) do n, id = n + 1, k end
  if n ~= 1 or c.unit ~= "player" or c.slot.filter ~= "HELPFUL" or c.template ~= "CustomAuraContainerTemplate" then wrongSlot = wrongSlot + 1 end
  perEcho[id] = (perEcho[id] or 0) + 1
  local b = gameButton()
  c.slot.opts.initializeFrame(b)
  ranges[#ranges + 1] = b.range.minApplications .. "-" .. b.range.maxApplications
end
expect("each arc follows one of your Echo buffs", wrongSlot, 0)
local evenly = true
for _, id in pairs(ns.Data.echo) do if perEcho[id] ~= 3 then evenly = false end end
expect("every Echo buff gets exactly three arcs", evenly, true)
local seen = {}
for _, r in ipairs(ranges) do seen[r] = (seen[r] or 0) + 1 end
expect("arc 1 covers 0 to 1 stacks", seen["0-1"], echoes)
expect("arc 2 covers 1 to 2 stacks", seen["1-2"], echoes)
expect("arc 3 covers 2 to 3 stacks", seen["2-3"], echoes)
tick(0.6)
expect("the game-drawn arcs show", ns.Native.wrap.alpha, 1)
expect("Sigil's arcs stay as the empty track", ns.Halo.frame.stacks[3].alpha, 1)
SlashCmdList.SIGIL("demo"); tick(1)
expect("the demo hides the real arcs", ns.Native.wrap.alpha, 0)
SlashCmdList.SIGIL("demo"); tick(0.6)
expect("they come back after the demo", ns.Native.wrap.alpha, 1)
ns.db.realStacks = false; tick(0.6)
expect("the option turns them off", ns.Native.wrap.alpha, 0)
ns.db.realStacks = true; tick(0.6)
-- a client that refuses the lower bound would fill arcs part way: give up instead
containers[1].slot.opts.initializeFrame(gameButton(true))
tick(0.6)
expect("a refused range turns them off", ns.Native.wrap.alpha, 0)
expect("and says why", ns.Native.status:find("refused") ~= nil, true)
expect("Sigil's own arcs take over", ns.Halo.frame.stacks[1].alpha, 1)
for i = #SigilCharDB.log, 1, -1 do   -- that error was on purpose
  if SigilCharDB.log[i]:find("refused the arc range") then table.remove(SigilCharDB.log, i) end
end
CreateFrame = plainCreateFrame

-- quiet: while the call is only "Attack" the ring fades and the text goes
do
  local f = ns.Halo.frame
  ns.db.quiet = true
  world.combat = true; fire("PLAYER_REGEN_DISABLED")
  ns.Game.tracker.seal, ns.Game.tracker.stacks, ns.Game.tracker.stored = nil, 0, nil
  tick(0.2)
  expect("a seal call shows at full strength", f.art.alpha, 1)
  expect("with its name", f.name.text, "Seal of Command")
  cast(20915); tick(1)
  expect("attacking: no name", f.name.text, "")
  expect("attacking: no reason", f.why.text, "")
  expect("attacking: the key stays", f.key.text, "1")
  expect("attacking: the ring has faded", f.art.alpha, 0.4)
  expect("attacking: the key has faded with it", f.key.alpha, 0.4)
  ns.Game.tracker.seal = nil; tick(0.1)
  expect("the next call is back at once", f.art.alpha, 1)
  cast(20915); tick(0.12)
  expect("the fade down takes a moment", f.art.alpha > 0.4 and f.art.alpha < 1, true)
  world.form = 0; tick(0.2)
  expect("reminders still show while faded", (f.marks.text or ""):find("No aura", 1, true) ~= nil, true)
  world.form = 2
  ns.db.quiet = false; tick(0.2)
  expect("the option turns the fade off", f.art.alpha, 1)
  expect("and brings the name back", f.name.text, "Attack")

  -- the ring's size does not change the text's
  local scales = {}
  f.SetScale = function(_, s) scales.ring = s end
  f.text.SetScale = function(_, s) scales.text = s end
  SlashCmdList.SIGIL("scale 0.5")
  expect("the ring is scaled", scales.ring, 0.5)
  expect("the text is scaled back by as much", scales.text, 2)
  SlashCmdList.SIGIL("scale 0.1")
  expect("the ring stops at 20%", ns.db.scale, 0.2)
  SlashCmdList.SIGIL("scale 1")

  -- a demo must not cover a real fight
  world.combat = false; fire("PLAYER_REGEN_ENABLED")
  SlashCmdList.SIGIL("demo")
  expect("demo playing", ns.demo ~= nil, true)
  world.combat = true; fire("PLAYER_REGEN_DISABLED")
  expect("a fight stops the demo", ns.demo, nil)
  SlashCmdList.SIGIL("demo")
  expect("the demo cannot start during a fight", ns.demo, nil)
  world.combat = false; fire("PLAYER_REGEN_ENABLED")
end

-- the halo stays where it is when its size changes
do
  local f = ns.Halo.frame
  local at
  f.SetPoint = function(_, point, _, rel, x, y) at = { point, rel, x, y } end
  f.GetScale = function() return ns.db.scale end
  f.GetCenter = function() return 500, 200 end          -- in the halo's own, scaled units
  UIParent.GetCenter = function() return 400, 300 end
  ns.db.scale = 0.5; ns.Halo.applyLayout()
  f.scripts.OnDragStop(f)
  expect("the place is kept from the screen's centre, in screen units", ns.db.pos[3] .. "," .. ns.db.pos[4], "-150,-200")
  expect("and given to the frame in its own units", at[3] .. "," .. at[4], "-300,-400")
  SlashCmdList.SIGIL("scale 1")
  expect("at another size the same place", at[3] .. "," .. at[4], "-150,-200")
  ns.db.pos = { "TOPLEFT", "TOPLEFT", 40, -60, true }      -- as an older version saved a dragged halo
  ns.Halo.applyLayout()
  expect("a place saved on a corner is saved again from the centre", ns.db.pos[1] .. "," .. ns.db.pos[3] .. "," .. ns.db.pos[4], "CENTER,100,-100")
  f.SetPoint, f.GetScale, f.GetCenter, UIParent.GetCenter = nil, nil, nil, nil
  SlashCmdList.SIGIL("reset")
end

-- a blessing is known by its spell ID, whatever the client calls it
do
  world.combat = false; fire("PLAYER_REGEN_ENABLED")
  world.auras[20217] = { expirationTime = clock + 300 }     -- Blessing of Kings, no English name to go by
  fire("UNIT_AURA", "player")
  expect("a blessing found by ID", ns.Game.blessing, true)
  world.auras[20217] = nil
  fire("UNIT_AURA", "player")
  expect("and missed when it is gone", ns.Game.blessing, false)
  cast(20217)
  expect("cast out of combat, perhaps on someone else: the buff list decides", ns.Game.blessing, false)
  world.auras[19740] = { expirationTime = clock + 60 }      -- your own Might, a minute left
  world.auras[25898] = { expirationTime = clock + 840 }     -- Greater Kings, fourteen minutes
  fire("UNIT_AURA", "player")
  expect("two blessings: the one that lasts longest counts", math.floor(ns.Game.blessingExpires - clock + 0.5), 840)
  world.auras[19740], world.auras[25898] = nil, nil
  fire("UNIT_AURA", "player")
  world.combat = true; fire("PLAYER_REGEN_DISABLED")
  cast(20217)
  expect("cast in combat, where buffs can't be read: counted until the fight ends", ns.Game.blessing, true)
  world.combat = false; fire("PLAYER_REGEN_ENABLED")
  expect("the check after the fight puts it right", ns.Game.blessing, false)

  -- the one-time rewrite of the halo's saved place does not run twice
  expect("the saved place is marked as rewritten", ns.db.layout, 1)
end

-- with nothing to call the halo is updated less often, until something happens
do
  local views, plainView = 0, ns.Game.view
  ns.Game.view = function() views = views + 1 return plainView() end
  world.target = false; tick(0.6); views = 0
  tick(0.6)
  expect("idle: about five updates a second", views <= 4, true)
  world.target = true; fire("PLAYER_TARGET_CHANGED"); views = 0
  tick(0.06)
  expect("a new target is looked at straight away", views, 1)
  views = 0; tick(0.6)
  expect("busy again: about twenty a second", views >= 8, true)
  ns.Game.view = plainView
end

-- the setup window has a row for every button, at its longest
do
  ns.db.attackKeys, ns.db.opener = 2, "always"
  ns.Setup.show()
  local last
  for _, r in ipairs(ns.Setup.frame.rows) do if r.id then last = r.id end end
  expect("seal of wisdom is still listed with two attack keys and the opener", last, "wisdom")
  ns.db.attackKeys, ns.db.opener = 1, "off"
  ns.Setup.frame:Hide()
end

-- a macro the player changed is left alone
do
  local mine = world.macros.SigilAttack .. "\n/use 13"
  world.macros.SigilAttack = mine
  expect("a changed macro is reported as the player's", ns.Game.ensureMacro(), "custom")
  expect("and not rewritten", world.macros.SigilAttack, mine)
  SlashCmdList.SIGIL("macro reset")
  expect("macro reset puts Sigil's version back", world.macros.SigilAttack, ns.Game.macroBody())
  world.macros.SigilAttack, ns.db.macroBody = mine, nil
  expect("a pre-existing macro with no saved owner is protected", ns.Game.ensureMacro(), "custom")
  expect("a pre-existing macro is not overwritten", world.macros.SigilAttack, mine)
  SlashCmdList.SIGIL("macro reset")
  expect("explicit reset can replace the pre-existing macro", world.macros.SigilAttack, ns.Game.macroBody())
end

-- the player's own Exorcism macro is not the Attack key
do
  local plainText, kept = GetActionText, world.actions
  GetActionText = function() return nil end     -- a client that reports the spell, not the macro's name
  world.actions = { [1] = { "macro", 879 }, [2] = { "macro", 20271 } }
  ns.Game.scanKeys()
  expect("the Attack key is the macro that casts Judgement", ns.Game.keyFor("attack"), "2")
  GetActionText, world.actions = plainText, kept
  ns.Game.scanKeys()
end

-- turning the debug log off keeps the lines that are always recorded
do
  local before = SigilCharDB.log
  SigilCharDB.log = {}; ns.db.debug = true
  ns.Game.log("swing test"); ns.Game.log("drift: test")
  ns.db.debug = false; ns.Options.apply("debug")
  expect("only the mismatch line is kept", #SigilCharDB.log, 1)
  SigilCharDB.log = before; ns.db.debug = true
end

-- display options from player feedback: text, mana bar, swing ring, flash, icon size
do
  local f = ns.Halo.frame
  local sizes = {}
  f.icon.SetSize = function(_, w) sizes.icon = w end
  f.stacksFrame.SetSize = function(_, w) sizes.stacks = w end
  f.swing.SetSize = function(_, w) sizes.swing = w end
  ns.db.quiet = false
  world.combat = true; fire("PLAYER_REGEN_DISABLED")
  ns.Game.tracker.seal, ns.Game.tracker.stacks, ns.Game.tracker.stored = nil, 0, nil

  ns.db.showText = false; tick(0.2)
  expect("no text: no seal name", f.name.text, "")
  expect("no text: no reason", f.why.text, "")
  expect("no text: no reminder line", f.marks.text, "")
  expect("no text: no plate", f.plate.shown, false)
  expect("no text: the key stays on the halo", f.key.text ~= "", true)
  ns.db.showText = true; tick(0.2)
  expect("text back", f.name.text, "Seal of Command")

  ns.db.showMana = false; ns.Options.apply("showMana")
  expect("mana bar hidden", f.manaBar.shown, false)
  ns.db.showMana = true; ns.Options.apply("showMana")
  expect("mana bar back", f.manaBar.shown, true)
  ns.db.showSwing = false; ns.Options.apply("showSwing")
  expect("swing ring hidden", f.swing.shown, false)
  ns.db.showSwing = true; ns.Options.apply("showSwing")
  expect("swing ring back", f.swing.shown, true)

  ns.db.flash = "off"; tick(0.2)
  expect("flash off: no pulse on a seal call", f.pulsing, false)
  ns.db.flash = "glow"; ns.db.flashColor = "blue"; tick(0.2)
  expect("glow: still flashing", f.pulsing, true)
  expect("glow: no expanding ring", f.pulse.alpha, 0)
  expect("glow: in the chosen colour", f.flashColor, ns.Halo.FLASH_COLORS.blue)
  expect("glow: a rim is lit over the icon", (f.rim.alpha or 0) > 0, true)
  ns.db.flash = "off"; tick(0.2)
  expect("flash off: no rim", f.rim.alpha, 0)
  ns.db.flash, ns.db.flashColor = "pulse", "seal"; tick(0.2)
  expect("pulse is the default again", f.pulsing, true)
  expect("pulse: no rim", f.rim.alpha, 0)
  expect("spell icons are trimmed, so their own border is cut off", f.icon.texCoord, "0.08 0.92 0.08 0.92")
  expect("the side marks too", f.orbs[1].icon.texCoord, "0.08 0.92 0.08 0.92")

  ns.db.iconSize = "large"; ns.Options.apply("iconSize")
  local large = sizes.icon
  ns.db.iconSize = "normal"; ns.Options.apply("iconSize")
  expect("the large icon covers the whole disc, which is 144 of the halo's 220 units across", large > 176 * 144 / 220, true)
  expect("the normal icon leaves room for the key number", sizes.icon < large / 2, true)
  ns.db.iconScale = 0.5; ns.Options.apply("iconScale")
  local smallIcon = sizes.icon
  ns.db.stackScale = 1.25; ns.db.swingScale = 0.75
  ns.Options.apply("stackScale"); ns.Options.apply("swingScale")
  expect("the icon scales independently", smallIcon < 176 * 64 / 220, true)
  expect("the stack arcs scale independently", sizes.stacks, 220)
  expect("the swing ring scales independently", sizes.swing, 132)
  ns.db.iconScale, ns.db.stackScale, ns.db.swingScale = 1, 1, 1
  f.icon.SetSize = nil
  f.stacksFrame.SetSize, f.swing.SetSize = nil, nil
end

-- commands
SlashCmdList.SIGIL("check")
local reported = false
for _, l in ipairs(SigilDB.report.lines) do if l:find("game%-drawn stacks: ") then reported = true end end
expect("the check report says how the stacks are shown", reported, true)
expect("report saved", type(SigilDB.report.lines), "table")
SlashCmdList.SIGIL("demo"); tick(12); SlashCmdList.SIGIL("demo")
ns.Setup.show(); SlashCmdList.SIGIL("")
expect("opening options closes setup", ns.Setup.frame.shown, false)
ns.Setup.show()
expect("opening setup closes options", ns.Options.frame.shown, false)
SlashCmdList.SIGIL(""); SlashCmdList.SIGIL("lock"); SlashCmdList.SIGIL("unlock"); SlashCmdList.SIGIL("macro"); SlashCmdList.SIGIL("reset"); SlashCmdList.SIGIL("nonsense")
for _, row in ipairs({ "locked", "hideErrors", "attackKeys", "consecration", "recover", "flash", "flashColor", "iconSize", "showText", "showMana", "showSwing" }) do
  local c = ns.Options.frame.controls[row]
  if c.scripts.OnClick then c.scripts.OnClick(c) end
end
tick(0.3)

-- Hammer of Wrath: never in the macro, marked only when the game allows it
ns.db.attackKeys = 1
world.known[24275] = true; world.cost[24275] = 50; world.unusable = {}
ns.Game.scanSpells(); ns.Options.apply("attackKeys")
expect("hammer of wrath is known", ns.Game.known.how, 24275)
expect("hammer of wrath stays out of the macro", world.macros.SigilAttack:find("Hammer of Wrath", 1, true), nil)
expect("holy strike is still in the macro", world.macros.SigilAttack:find("/cast Holy Strike", 1, true) ~= nil, true)
expect("not trusted before the game has said no once", ns.Game.view().usable.how, nil)
world.unusable = { [24275] = true }
expect("no mark on a healthy target", ns.Game.view().usable.how, false)
expect("the 20% gate is remembered", ns.db.howGate, true)
world.unusable = {}
expect("usable on a low target", ns.Game.view().usable.how, true)
world.unusable = { [24275] = true }; world.cooling[29515] = clock + 1.5
expect("a reading during the global cooldown is ignored", ns.Game.view().usable.how, true)
world.cooling[29515] = nil
expect("read again after it", ns.Game.view().usable.how, false)
world.unusable = {}

-- Exorcism: out of the macro, marked only on undead and demons
expect("exorcism stays out of the macro", world.macros.SigilAttack:find("Exorcism", 1, true), nil)
world.creature = { "Beast", 1 }
expect("no exorcism on a beast", ns.Game.view().usable.exorcism, false)
world.creature = { "Undead", 6 }
expect("exorcism on undead, without waiting for a refusal first", ns.Game.view().usable.exorcism, true)
world.creature = { "Demon", 3 }
expect("exorcism on a demon", ns.Game.view().usable.exorcism, true)
world.creature = { "Undead", 6 }; world.cooling[29515] = nil; world.unusable = { [879] = true }
expect("not when the game says it can't be cast", ns.Game.view().usable.exorcism, false)
world.unusable = {}
-- Uldaman: the type is hidden and the game's "usable" says yes on everything
world.guid = "Creature-0-2"; world.creature = { nil, nil }
expect("hidden type on a new target: no mark, even though usable says yes", ns.Game.view().usable.exorcism, nil)
world.guid = "Creature-0-3"; world.creature = { "Undead", 6 }
expect("type read for this target", ns.Game.view().usable.exorcism, true)
world.creature = { nil, nil }
expect("hidden later: the type read earlier for the same target still counts", ns.Game.view().usable.exorcism, true)
world.guid = "Creature-0-4"; world.creature = { "Humanoid", 7 }
expect("a humanoid", ns.Game.view().usable.exorcism, false)
world.creature = { nil, nil }
expect("still a humanoid once hidden", ns.Game.view().usable.exorcism, false)
world.guid, world.creature = nil, nil

-- A failed buff lookup must not be interpreted as a missing seal.
do
  local oldAura, oldLog = C_UnitAuras.GetPlayerAuraBySpellID, SigilCharDB.log
  local oldCommand, oldRighteousness = world.auras[20915], world.auras[21084]
  world.combat, ns.Game.inCombat = false, false
  ns.Game.compareDue, ns.Game.swingAt = nil, nil
  ns.Game.tracker:castSeal("command", clock)
  C_UnitAuras.GetPlayerAuraBySpellID = function() error("aura read failed") end
  SigilCharDB.log = {}
  ns.Game.syncBuffs()
  expect("failed aura lookup preserves the tracked seal", ns.Game.tracker.seal, "command")
  expect("failed aura lookup marks the seal unknown", ns.Game.tracker.sealKnown, false)
  expect("failed aura lookup is logged", #SigilCharDB.log, 1)
  C_UnitAuras.GetPlayerAuraBySpellID = oldAura
  world.auras[20915], world.auras[21084] = nil, { expirationTime = clock + 20 }
  ns.Game.auraRetryAt = clock + 1
  ns.Game.view()
  expect("buff read retry waits for its interval", ns.Game.tracker.sealKnown, false)
  clock = clock + 1
  ns.Game.view()
  expect("a later successful read restores the real seal", ns.Game.tracker.seal, "righteousness")
  expect("a later successful read clears the failure", ns.Game.auraReadFailed, nil)
  local oldSecret = C_Secrets.ShouldAurasBeSecret
  C_Secrets.ShouldAurasBeSecret = function() return true end
  ns.Game.syncBuffs()
  expect("temporarily secret buffs leave the seal unknown", ns.Game.tracker.sealKnown, false)
  expect("temporarily secret buffs are queued for retry", ns.Game.buffReadPending, true)
  C_Secrets.ShouldAurasBeSecret = oldSecret
  ns.Game.auraRetryAt = nil; ns.Game.view()
  expect("the seal becomes known when buffs are readable again", ns.Game.tracker.sealKnown, true)
  C_Secrets.ShouldAurasBeSecret = function() return nil end
  ns.Game.syncBuffs()
  expect("an unknown aura restriction is not treated as readable", ns.Game.tracker.sealKnown, false)
  C_Secrets.ShouldAurasBeSecret = oldSecret
  ns.Game.auraRetryAt = nil; ns.Game.view()
  expect("aura reads recover after an unknown restriction", ns.Game.tracker.sealKnown, true)
  world.auras[20915], world.auras[21084], SigilCharDB.log = oldCommand, oldRighteousness, oldLog
end

-- Group recommendations stay available, but are explicitly estimates.
do
  local oldSay, oldCombat, oldGroup, oldViewer = ns.say, ns.Game.inCombat, world.inGroup, BuffIconCooldownViewer
  local oldWorldCombat, oldWeave, oldWarning = world.combat, ns.db.weave, ns.Game.groupWarned
  local oldSealWarning, oldStackWarning, oldUncertain = ns.Game.sealWarned, ns.Game.stackWarned, ns.Game.stackUncertain
  local messages = {}
  ns.say = function(message) messages[#messages + 1] = message end
  world.combat, ns.Game.inCombat, world.inGroup, ns.db.weave = true, true, true, true
  BuffIconCooldownViewer, ns.Game.groupWarned, ns.Game.stackUncertain = nil, nil, nil
  ns.Game.sealWarned, ns.Game.stackWarned = true, true
  local d = ns.Engine.decide(ns.Game.view(), ns.db)
  expect("group swap calls are labelled as estimates", d.marks.stackUncertain, true)
  expect("group warning is shown in chat", #messages, 1)
  ns.Game.view()
  expect("group warning is only shown once per fight", #messages, 1)
  ns.say, ns.Game.inCombat, world.inGroup, BuffIconCooldownViewer = oldSay, oldCombat, oldGroup, oldViewer
  world.combat, ns.db.weave, ns.Game.groupWarned = oldWorldCombat, oldWeave, oldWarning
  ns.Game.sealWarned, ns.Game.stackWarned, ns.Game.stackUncertain = oldSealWarning, oldStackWarning, oldUncertain
end

-- A reload during combat cannot read a seal that was cast before the reload.
do
  local oldTracker, oldCombat = ns.Game.tracker, ns.Game.inCombat
  ns.Game.tracker = ns.Tracker.new()
  ns.Game.inCombat, world.combat = true, true
  local v = ns.Game.view()
  local d = ns.Engine.decide(v, ns.db)
  expect("combat reload leaves the active seal unknown", v.sealKnown, false)
  expect("combat reload warns instead of calling a missing seal", d.marks.sealUncertain, true)
  ns.Game.tracker:castSeal("command", clock)
  expect("casting a seal restores known state", ns.Game.tracker.sealKnown, true)
  ns.Game.tracker, ns.Game.inCombat, world.combat = oldTracker, oldCombat, false
end

-- Missing Cooldown Manager readings must break a run of disagreements.
do
  local oldViewer, oldCdm, oldCombat, oldSwing = BuffIconCooldownViewer, ns.Game.cdm, ns.Game.inCombat, ns.Game.swingAt
  local oldTracker, oldUncertain = ns.Game.tracker, ns.Game.stackUncertain
  ns.Game.cdm = { polls = 0, found = {}, echoAgree = 0, echoDown = 0, echoUp = 0, sealAgree = 0, sealDown = 0, sealUp = 0 }
  ns.Game.tracker = ns.Tracker.new()
  ns.Game.tracker:castSeal("command", clock)
  ns.Game.tracker.stacks, ns.Game.tracker.stored = 3, "command"
  ns.Game.inCombat, ns.Game.swingAt, ns.Game.stackUncertain = true, nil, nil
  local echo = { cooldownID = 200341 }
  BuffIconCooldownViewer = widget("Frame")
  function BuffIconCooldownViewer:GetChildren() return echo end
  local viewer = BuffIconCooldownViewer
  ns.Game.watchCooldownManager(clock)
  BuffIconCooldownViewer = nil; clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  BuffIconCooldownViewer = viewer; clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  expect("an unavailable reading breaks the disagreement sequence", ns.Game.stackUncertain, nil)
  expect("a down signal does not erase the stack estimate", ns.Game.tracker.stacks, 3)
  clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  expect("two consecutive disagreements mark the estimate uncertain", ns.Game.stackUncertain, true)
  expect("persistent disagreement still does not erase stacks", ns.Game.tracker.stacks, 3)
  local seal = { cooldownID = 200339 }
  function viewer:GetChildren() return seal end
  ns.Game.tracker:castSeal("command", clock)
  ns.Game.sealUncertain = nil
  clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  expect("a newly cast seal is allowed time to appear", ns.Game.sealUncertain, nil)
  clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  clock = clock + 0.3; ns.Game.watchCooldownManager(clock)
  expect("a persistent seal disagreement is marked uncertain after settling", ns.Game.sealUncertain, true)
  ns.Game.sealUncertain = nil
  BuffIconCooldownViewer, ns.Game.cdm, ns.Game.inCombat, ns.Game.swingAt = oldViewer, oldCdm, oldCombat, oldSwing
  ns.Game.tracker, ns.Game.stackUncertain = oldTracker, oldUncertain
end

-- Talent changes update the tracker as well as the recommendation engine.
do
  local oldTalents, oldTraits = C_ClassTalents, C_Traits
  local oldKnown = world.known[ns.Data.UNSEALED_WRATH]
  ns.Game.tracker.unsealedWrath = false
  world.known[ns.Data.UNSEALED_WRATH] = true
  ns.Game.scanSpells()
  expect("learning the talent enables tracking without reload", ns.Game.tracker.unsealedWrath, true)
  world.known[ns.Data.UNSEALED_WRATH] = nil
  C_ClassTalents = { GetActiveConfigID = function() return 1 end }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() return { 1 } end,
    GetNodeInfo = function() return { entryIDs = { 1 }, ranksPurchased = 0 } end,
    GetEntryInfo = function() return { definitionID = 1 } end,
    GetDefinitionInfo = function() return { spellID = ns.Data.UNSEALED_WRATH } end,
  }
  ns.Game.scanSpells()
  expect("removing the talent disables tracking without reload", ns.Game.tracker.unsealedWrath, false)
  C_ClassTalents, C_Traits, world.known[ns.Data.UNSEALED_WRATH] = oldTalents, oldTraits, oldKnown
  ns.Game.scanSpells()
end

-- Mana thresholds follow the chosen seal pair, not always the default pair.
do
  local oldProbes, oldMana, oldPrimary, oldSecondary = ns.Game.probes, world.mana, ns.db.primary, ns.db.secondary
  world.cost[99991], world.cost[99992] = 300, 500
  ns.Game.probes = { { id = 20915, cost = 140 }, { id = 99991, cost = 300 }, { id = 99992, cost = 500 } }
  world.mana, ns.db.primary, ns.db.secondary = 150, "command", "righteousness"
  ns.Game.manaAt, ns.Game.lastLevel = nil, nil
  expect("default pair uses its own mana cost", ns.Game.manaLevel(), ns.Mana.EMPTY)
  ns.db.secondary, ns.Game.manaAt, ns.Game.lastLevel = "wisdom", nil, nil
  expect("alternate pair uses its own mana cost", ns.Game.manaLevel(), ns.Mana.LOW)
  ns.Game.probes, world.mana, ns.db.primary, ns.db.secondary = oldProbes, oldMana, oldPrimary, oldSecondary
  world.cost[99991], world.cost[99992], ns.Game.manaAt, ns.Game.lastLevel = nil, nil, nil, nil
end

-- A stale target reading and an unknown cooldown must not produce an ability call.
do
  local oldGate, oldTarget, oldCooldown = ns.db.howGate, world.target, C_Spell.GetSpellCooldown
  local oldPlacement = ns.db.howPlacement
  ns.db.howGate, world.target, world.unusable = true, true, {}
  world.cooling[29515] = nil
  expect("execute was usable on the previous target", ns.Game.howUsable(true), true)
  world.cooling[29515] = clock + 1.5
  fire("PLAYER_TARGET_CHANGED")
  expect("target change invalidates cached execute usability", ns.Game.howUsable(true), nil)
  world.target = false
  expect("execute is not usable without a target", ns.Game.howUsable(false), nil)
  C_Spell.GetSpellCooldown = function(id)
    if id == 24275 then return { isActive = true, isOnGCD = true } end
    return { isActive = false }
  end
  expect("active spell cooldown is not considered ready from stale isOnGCD", ns.Game.ready("how"), false)
  C_Spell.GetSpellCooldown = function() return nil end
  expect("unreadable spell cooldown is unknown", ns.Game.ready("how"), nil)
  C_Spell.GetSpellCooldown, world.target, ns.db.howGate, ns.db.howPlacement = oldCooldown, oldTarget, oldGate, oldPlacement
  world.cooling[29515], world.unusable = nil, {}
end

for _, line in ipairs(SigilCharDB.log) do
  if line:find("error") then failed = failed + 1; out("LOGGED " .. line) end
end
if arg and arg[1] == "-v" then for _, l in ipairs(SigilDB.report.lines) do out(l) end end
out(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
