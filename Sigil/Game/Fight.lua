-- The fight itself: enemies nearby, the player's casts and swings, the
-- game's events, and the one picture of it all that the engine decides on.
local _, ns = ...
local Data, Tracker = ns.Data, ns.Tracker
local Game = ns.Game
local plain, field, try = Game.plain, Game.field, Game.try
local C_Spell = C_Spell or {}

local plates = {}

-- Enemies close to you: alive, attackable, in combat, and within Judgement's
-- range (about 10 yards), so mobs fighting someone else further away don't
-- count. If the game gives no range answer for any of them, falls back to
-- counting every enemy nameplate in combat.
function Game.enemies()
  local near, all, any, ranged = 0, 0, false, false
  local probe = Game.known.judgement or Game.known.hoj
  for unit in pairs(plates) do
    any = true
    if plain(try(UnitExists, unit)) and plain(try(UnitCanAttack, "player", unit))
      and plain(try(UnitAffectingCombat, unit)) and not plain(try(UnitIsDead, unit)) then
      all = all + 1
      local inRange = probe and plain(try(C_Spell.IsSpellInRange, probe, unit))
      if inRange ~= nil then ranged = true end
      if inRange == true then near = near + 1 end
    end
  end
  if not any then return nil end
  if ranged then return near end
  return all
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

-- The Crusader mark on the target can't be read in combat. Sigil remembers
-- which target it judged with Seal of the Crusader. The mark lasts 40 seconds
-- and your own hits keep refreshing it.
local CRUSADER_LASTS = 40
local function targetId()
  return plain(try(UnitGUID, "target")) or "target"
end
function Game.crusaderDone(now)
  local mark = Game.crusaderMark
  if not mark then return false end
  if now > mark.untilTime or mark.id ~= targetId() then return false end
  return true
end

local MISSES = { MISS = true, DODGE = true, PARRY = true }
local CONSECRATION_MISSES = 2   -- seconds after a Consecration cast when a miss is taken as its own

-- A Seal of Command extra hit while another seal is up can only come from
-- stored Command copies released by the swing that just landed. If Sigil
-- didn't think that swing released Command copies, its count was off:
-- right after a release, one copy of the current seal is stored.
function Game.commandProc(now)
  local t = Game.tracker
  if not t.seal or t.seal == "command" then return end
  if not Game.swingAt or now - Game.swingAt > 1.5 then return end
  if Game.procCheckedFor == Game.swingAt then return end
  Game.procCheckedFor = Game.swingAt
  local released = t.lastRelease
  if released and released.seal == "command" and released.at == Game.swingAt then return end
  local before = ("%s x%d"):format(tostring(t.stored), t.stacks)
  t.stored, t.stacks, t.stacksExpire, t.undo = t.seal, 1, Game.swingAt + Tracker.STACK_DURATION, nil
  Game.cdm.fixes = (Game.cdm.fixes or 0) + 1
  Game.log("command proc drift: Command copies were released; counted %s, now %s x1", before, t.seal)
end

local function onCast(spellID)
  local id = plain(spellID)
  if not id then return end
  local now = GetTime()
  local t = Game.tracker
  -- A blessing cast in combat, where buffs can't be read, is taken as cast
  -- on yourself until the check after the fight. Out of combat the buff
  -- list says who got it.
  if Data.BLESSING[id] and Game.inCombat then Game.blessing, Game.blessingExpires = true, nil end
  local key = Data.byId[id]
  if not key then
    -- Not a seal rank we know. A seal's extra hit reports itself under the
    -- seal's name (Seal of Command's is 20424), so the name alone must never
    -- count as casting the seal. Record it and move on.
    if Data.SEAL_PROCS[id] then Game.commandProc(now) return end
    local name = plain(try(C_Spell.GetSpellName, id))
    if name and name:find("^Seal of") then
      Game.log("unlisted seal id %s name %s (ignored)", tostring(id), name)
    end
    return
  end
  if Data.SEALS[key] then
    t:castSeal(key, now)
    Game.sealUncertain, Game.cdm.sealDownRun = nil, 0
    if Game.fight then Game.fight.seals = Game.fight.seals + 1 end
    Game.log("seal %s (id %s)", key, tostring(id))
  elseif Data.cooldowns[key] then
    t:castSpell(key, now, Data.OFF_GCD[key])
    Game.castAt = Game.castAt or {}
    Game.castAt[key] = now
    Game.lastAbility = now
    if key == "judgement" and t.seal == "crusader" then
      Game.crusaderMark = { id = targetId(), untilTime = now + CRUSADER_LASTS }
      Game.log("crusader mark applied")
    elseif key == "holy_strike" and Game.crusaderMark and Game.crusaderMark.id == targetId() then
      Game.crusaderMark.untilTime = now + CRUSADER_LASTS
    end
    Game.log("cast %s", key)
    if key == "judgement" or key == "holy_strike" then
      Game.stats[key] = (Game.stats[key] or 0) + 1
    end
  end
end

local function onSwing(duration, swingType)
  duration, swingType = plain(duration), plain(swingType)
  if swingType ~= nil and swingType ~= 0 then return end
  local now = GetTime()
  local released = Game.tracker:swing(now, duration)
  Game.swingAt = now
  Game.stats.swings = (Game.stats.swings or 0) + 1
  Game.log("swing %.2fs -> %s x%d%s", duration or 0, tostring(Game.tracker.stored), Game.tracker.stacks,
    released and (" released " .. tostring(released.seal) .. " x" .. tostring(released.count)) or "")
  if Game.crusaderMark and Game.crusaderMark.id == targetId() and now < Game.crusaderMark.untilTime then
    Game.crusaderMark.untilTime = now + CRUSADER_LASTS
  end
  if released and ns.onRelease then ns.onRelease(released) end
  if ns.onSwing then ns.onSwing(now, Game.tracker.swingSpeed) end
end

-- The game reports "something was missed, dodged or parried on the target"
-- without saying by whom. A missed swing stores no stack (the real buff
-- confirmed it), so solo a miss at the moment your swing's result is due
-- undoes the stack that swing added.
local function onUnitCombat(unit, action)
  if plain(unit) ~= "target" then return end
  if not MISSES[plain(action) or ""] then return end
  local now = GetTime()
  local sinceSwing = Game.swingAt and (now - Game.swingAt) or -1
  local sinceAbility = Game.lastAbility and (now - Game.lastAbility) or -1
  local verdict = "ignored"
  -- Live, your swing's result arrived 0.3 to 1.0 seconds after the swing and
  -- an ability's at the moment of the cast. In a group the target's misses
  -- are mostly other players': in party play every swing undone this way had
  -- in fact landed. So in a group misses change nothing; the game-drawn arcs
  -- still show the real stacks when available.
  -- Consecration's hits can miss too, and live one landed a second after
  -- the cast, right in a swing's window, and took back a stack that was real.
  local sinceConsecration = Game.castAt and Game.castAt.consecration and (now - Game.castAt.consecration)
  if plain(try(IsInGroup)) == true then
    verdict = "in a group, not counted"
  elseif sinceConsecration and sinceConsecration <= CONSECRATION_MISSES then
    verdict = ("%.2fs after Consecration, likely its hit, not counted"):format(sinceConsecration)
  elseif sinceAbility >= 0 and sinceAbility < 0.25 then
    verdict = "ability"
  elseif sinceSwing < 0.25 then
    verdict = "too soon after the swing to be its result"
  elseif sinceSwing <= 1.1 and Game.tracker:swingMissed(now) then
    verdict = "swing undone, now x" .. Game.tracker.stacks
    Game.stats.misses = (Game.stats.misses or 0) + 1
  end
  Game.log("target %s: %.2fs after swing, %.2fs after ability -> %s", tostring(plain(action)), sinceSwing, sinceAbility, verdict)
end

local handlers = {}

function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
  if plain(unit) == "player" then onCast(spellID) end
end
handlers.PLAYER_SWING = onSwing
handlers.UNIT_COMBAT = onUnitCombat

-- What a kill time was measured with: your level, the seal pair and the
-- opener. Returns a key and a line for /sigil compare, or nil when seals
-- are not being swapped, since a pattern then plays no part in the fight.
local function compareSetup()
  local db = ns.db
  if not db or db.weave == false or Game.unsealedWrath == false then return nil end
  local primary, secondary = ns.Engine.pair(Game.knownFlags(), db)
  if not primary or not secondary then return nil end
  local level = plain(try(UnitLevel, "player")) or "?"
  local opener = Game.known.crusader and db.opener or "off"
  local label = ("level %s, %s and %s"):format(tostring(level), Game.name(primary), Game.name(secondary))
  if opener == "always" then label = label .. ", Crusader opener"
  elseif opener == "elite" then label = label .. ", Crusader opener on elites" end
  return table.concat({ tostring(level), primary, secondary, opener }, "|"), label
end

function Game.resetCompare()
  if ns.db then ns.db.kills, ns.db.killsSetup, ns.db.killsLabel = nil, nil, nil end
end

function handlers.PLAYER_REGEN_DISABLED()
  Game.inCombat = true
  if ns.stopDemo then ns.stopDemo() end   -- a real fight needs the real halo
  local name, level = plain(try(UnitName, "target")), plain(try(UnitLevel, "target"))
  local setup, setupLabel = compareSetup()
  Game.fight = { start = GetTime(), seals = 0, pattern = ns.db and ns.db.pattern or "burst", setup = setup, setupLabel = setupLabel,
    mob = (name and plain(try(UnitCanAttack, "player", "target"))) and (name .. " (" .. tostring(level or "?") .. ")") or nil }
  Game.compareDue = nil
  Game.stats.fights = (Game.stats.fights or 0) + 1
end

-- The game hides hit amounts from addons, so damage can't be added up.
-- What can be measured is how long a kill takes: per seal pattern and per
-- kind of mob, solo, one enemy at a time. Times are only compared like with
-- like: a new level, seal pair or opener starts the list again.
local function closeFight()
  local fight = Game.fight
  Game.fight = nil
  if not fight or not ns.db then return end
  local seconds = GetTime() - fight.start
  local why
  if not fight.mob then why = "no target at the start"
  elseif seconds < 5 then why = "under 5 seconds"
  elseif (fight.enemies or 0) > 1 then why = "more than one enemy"
  elseif plain(try(IsInGroup)) then why = "in a group"
  elseif not fight.setup then why = "seal swapping is off" end
  if why then Game.log("fight not counted (%s): %.1fs", why, seconds) return end
  Game.log("fight: %s, %.1fs, %d seals, pattern %s", fight.mob, seconds, fight.seals, fight.pattern)
  -- a list from before Sigil kept the setup is taken as measured with this one
  if ns.db.killsSetup and ns.db.killsSetup ~= fight.setup then
    Game.log("kill times start again: now %s", fight.setupLabel)
    ns.db.kills = nil
  end
  ns.db.killsSetup, ns.db.killsLabel = fight.setup, fight.setupLabel
  ns.db.kills = ns.db.kills or {}
  local mob = ns.db.kills[fight.mob] or {}
  ns.db.kills[fight.mob] = mob
  local t = mob[fight.pattern] or { fights = 0, seconds = 0, seals = 0 }
  mob[fight.pattern] = t
  t.fights, t.seconds, t.seals = t.fights + 1, t.seconds + seconds, t.seals + fight.seals
end

-- Lines for /sigil compare: mobs fought with both patterns come first.
function Game.compareLines()
  local both, single = {}, {}
  for mob, by in pairs(ns.db and ns.db.kills or {}) do
    local a, b = by.burst, by.even
    local function part(label, x)
      return x and ("%s %.1fs over %d fight%s"):format(label, x.seconds / x.fights, x.fights, x.fights == 1 and "" or "s") or nil
    end
    local parts = {}
    if a then parts[#parts + 1] = part("3 and 1", a) end
    if b then parts[#parts + 1] = part("3 and 3", b) end
    local line = mob .. ": " .. table.concat(parts, ", ")
    if a and b then both[#both + 1] = line else single[#single + 1] = line end
  end
  table.sort(both); table.sort(single)
  return both, single
end

function handlers.PLAYER_REGEN_ENABLED()
  Game.inCombat = false
  Game.groupWarned, Game.sealWarned, Game.stackWarned = nil, nil, nil
  closeFight()
  Game.compareDue = true
  C_Timer.After(0.6, function()
    if Game.inCombat then return end
    Game.syncBuffs()
    Game.scanSpells()
    if ns.db and ns.db.attackKeys ~= 2 then Game.macroState = Game.ensureMacro() end
    Game.scanKeys()
    if ns.refreshSetup then ns.refreshSetup() end
  end)
end

-- Where the target can't be identified (dungeons), a new target means a new mark.
function handlers.PLAYER_TARGET_CHANGED()
  if Game.crusaderMark and Game.crusaderMark.id == "target" then Game.crusaderMark = nil end
  Game.usableSeen.how, Game.usableSeen.exorcism = nil, nil
end

-- Dying removes your seal and every stored copy.
function handlers.PLAYER_DEAD()
  local t = Game.tracker
  t.seal, t.sealExpires, t.sealCastAt = nil, nil, nil
  t.sealKnown = true
  t.stacks, t.stored, t.stacksExpire, t.undo = 0, nil, nil, nil
  Game.crusaderMark = nil
  Game.log("died: seal and stacks cleared")
end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
  unit = plain(unit)
  if unit then plates[unit] = true end
end
function handlers.NAME_PLATE_UNIT_REMOVED(unit)
  unit = plain(unit)
  if unit then plates[unit] = nil end
end

local function rescan()
  if Game.rescanQueued then return end
  Game.rescanQueued = true
  C_Timer.After(0.5, function()
    Game.rescanQueued = false
    if not Game.inCombat then
      Game.scanSpells()
      if ns.db and ns.db.attackKeys ~= 2 then Game.macroState = Game.ensureMacro() end
    end
    Game.scanKeys()
    if ns.refreshSetup then ns.refreshSetup() end
  end)
end
for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP", "UPDATE_BINDINGS", "UPDATE_MACROS",
  "ACTIONBAR_SLOT_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
  handlers[e] = rescan
end

function handlers.UNIT_AURA(unit)
  if plain(unit) == "player" and not Game.inCombat then Game.syncBuffs() end
end

function Game.start()
  -- Cooldown Manager scores are kept with the settings so a reload can't lose them
  if ns.db then
    local saved = ns.db.cdm
    if type(saved) == "table" then
      for k, v in pairs(Game.cdm) do if saved[k] == nil then saved[k] = v end end
      saved.at, saved.lastEcho, saved.echoDownRun, saved.sealDownRun, saved.echoUpRun = nil, nil, nil, nil, nil
      saved.clog = nil   -- leftover from the combat log test
      Game.cdm = saved
    else
      ns.db.cdm = Game.cdm
    end
  end
  Game.tracker = Tracker.new()
  for key, seconds in pairs(Data.cooldowns) do Game.tracker:setCooldown(key, seconds) end
  Game.inCombat = plain(try(UnitAffectingCombat, "player")) == true

  local frame = CreateFrame("Frame")
  Game.frame = frame
  for event in pairs(handlers) do
    local ok
    if event == "UNIT_COMBAT" then
      ok = pcall(frame.RegisterUnitEvent, frame, event, "target")
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_AURA" then
      ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
    else
      ok = pcall(frame.RegisterEvent, frame, event)
    end
    if not ok then Game.refused[#Game.refused + 1] = event end
  end
  frame:SetScript("OnEvent", function(_, event, ...)
    local h = handlers[event]
    if not h then return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_TARGET_CHANGED" then Game.wake = true end
    local ok, err = pcall(h, ...)
    if not ok then Game.log("error in %s: %s", event, tostring(err)) end
  end)

  for i = 1, 40 do
    local unit = "nameplate" .. i
    if plain(try(UnitExists, unit)) then plates[unit] = true end
  end

  Game.scanSpells()
  Game.scanKeys()
  Game.syncBuffs()
end

-- Learns real cooldown lengths: the moment the game says a spell is ready
-- again, the time since we cast it is its cooldown.
local function calibrate(now)
  if not Game.castAt then return end
  for key, at in pairs(Game.castAt) do
    local ready = Game.ready(key)
    if ready then
      local took = now - at
      if took > 2.5 and took < 120 and math.abs(took - (Game.tracker.cooldowns[key] or 0)) > 0.75 then
        local rounded = math.floor(took * 2 + 0.5) / 2
        Game.log("cooldown %s measured %.1f", key, took)
        if took < (Game.tracker.cooldowns[key] or 999) + 3 then Game.tracker:setCooldown(key, rounded) end
      end
      Game.castAt[key] = nil
      Game.tracker:correctCooldown(key, true, now)
    elseif ready == false then
      Game.tracker:correctCooldown(key, false, now)
    end
  end
end

-- One picture of the fight for the engine. The same tables are filled
-- again on every call: nothing may keep a view past the next one.
local VIEW = { afford = {}, ready = {}, usable = {} }
function Game.view()
  local now = GetTime()
  local t = Game.tracker
  if not Game.inCombat and Game.buffReadPending and (not Game.auraRetryAt or now >= Game.auraRetryAt) then
    Game.auraRetryAt = now + 1
    Game.syncBuffs()
  end
  calibrate(now)
  Game.watchCooldownManager(now)
  local v = t:snapshot(now, VIEW)
  -- the game's own "global cooldown running" flag beats Sigil's timer
  local gcd = field(try(C_Spell.GetSpellCooldown, Data.GCD_SPELL), "isActive")
  if gcd == false then v.gcdRemains = 0
  elseif gcd == true and v.gcdRemains == 0 then v.gcdRemains = 0.3 end
  v.now = now
  v.combat = Game.inCombat
  v.inGroup = plain(try(IsInGroup)) == true
  v.sealUncertain, v.stackUncertain = Game.sealUncertain, Game.stackUncertain
  if v.combat and v.inGroup and ns.db.weave ~= false and Game.unsealedWrath ~= false and not Game.groupWarned then
    Game.groupWarned = true
    if ns.say then ns.say("Swap calls are estimates in groups; check your actual stacks.") end
  end
  if v.combat and (not v.sealKnown or v.sealUncertain) and not Game.sealWarned then
    Game.sealWarned = true
    if ns.say then ns.say("Active seal uncertain; check your buffs or cast a seal.") end
  elseif v.sealKnown and not v.sealUncertain then
    Game.sealWarned = nil
  end
  if v.combat and v.stackUncertain and not Game.stackWarned then
    Game.stackWarned = true
    if ns.say then ns.say("Stack count uncertain; swap calls are estimates.") end
  end
  v.target = plain(try(UnitExists, "target")) == true and plain(try(UnitCanAttack, "player", "target")) == true
    and plain(try(UnitIsDead, "target")) ~= true
  v.manaLevel = Game.manaLevel()
  v.unsealedWrath = Game.unsealedWrath
  v.known = Game.knownFlags()
  for key in pairs(v.known) do v.afford[key] = Game.afford(key) end
  v.crusaderDone = Game.crusaderDone(now)
  local class = plain(try(UnitClassification, "target"))
  v.elite = class == "elite" or class == "rareelite" or class == "worldboss"
  local ready, usable = v.ready, v.usable
  ready.consecration, ready.hoj = Game.ready("consecration") == true, Game.ready("hoj") == true
  ready.how, ready.exorcism = Game.ready("how"), Game.ready("exorcism")
  usable.how, usable.exorcism = nil, nil
  Game.lastUsable = Game.lastUsable or {}
  for _, key in ipairs({ "how", "exorcism" }) do
    if v.known[key] then
      if key == "exorcism" then v.usable[key] = Game.exorcismUsable(v.target)
      else v.usable[key] = Game.howUsable(v.target) end
      if v.combat and v.usable[key] ~= Game.lastUsable[key] then
        Game.lastUsable[key] = v.usable[key]
        Game.log("%s usable %s", key == "how" and "hammer of wrath" or key, tostring(v.usable[key]))
      end
    end
  end
  local judgementReady = Game.ready("judgement")
  v.judgementRemains = judgementReady and 0 or t:remains("judgement", now)
  if judgementReady == false and v.judgementRemains == 0 then v.judgementRemains = 99 end
  v.enemies = Game.enemies()
  if Game.fight and v.enemies and v.enemies > (Game.fight.enemies or 0) then Game.fight.enemies = v.enemies end
  local aura = Game.auraState()
  v.auraMissing = aura == "missing"
  v.auraWrong = aura == "wrong"
  v.blessingMissing = Game.blessingMissing(now)
  return v
end
