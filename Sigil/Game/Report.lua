-- /sigil check: one report of which readings work on this client.
local _, ns = ...
local Data = ns.Data
local Game = ns.Game
local plain, try, issecret = Game.plain, Game.try, Game.issecret
local C_Spell = C_Spell or {}

local function describe(v)
  if issecret(v) then return "SECRET" end
  if v == nil then return "nil" end
  return tostring(v)
end

function Game.report()
  local out = {}
  local function add(fmt, ...) out[#out + 1] = fmt:format(...) end
  local function section(fn)
    local ok, err = pcall(fn)
    if not ok then out[#out + 1] = "report error: " .. tostring(err) end
  end
  section(function()
  local version, build, _, interface = try(GetBuildInfo)
  add("client %s build %s interface %s", describe(version), describe(build), describe(interface))
  add("class %s level %s combat %s", describe(select(2, try(UnitClass, "player"))), describe(try(UnitLevel, "player")), tostring(Game.inCombat))
  add("issecretvalue %s  C_Secrets %s  C_Timer %s", tostring(issecretvalue ~= nil), tostring(C_Secrets ~= nil), tostring(C_Timer ~= nil))
  end)
  for _, key in ipairs({ "judgement", "holy_strike", "exorcism", "how", "consecration", "hoj", "command", "righteousness", "wisdom", "ret_aura", "might", "bow" }) do
    section(function()
    local id = Game.known[key]
    if id then
      local usable, short = try(C_Spell.IsSpellUsable, id)
      local info = try(C_Spell.GetSpellCooldown, id)
      add("%s id %d cost %s usable %s short %s active %s gcd %s dur %s key %s", key, id, tostring(Game.cost[key]),
        describe(usable), describe(short), describe(try(rawget, info, "isActive")), describe(try(rawget, info, "isOnGCD")),
        describe(try(rawget, info, "duration")), tostring(Game.keys[key]))
    else
      add("%s not known", key)
    end
    end)
  end
  section(function()
  add("unsealed wrath %s (%s)", tostring(Game.unsealedWrath), tostring(Game.unsealedWrathHow))
  local costs = {}
  for _, p in ipairs(Game.probes) do costs[#costs + 1] = p.cost end
  add("mana probes %s", table.concat(costs, " "))
  add("mana level %s floor %s ceiling %s", tostring(Game.lastLevel), tostring(Game.manaFloor), tostring(Game.manaCeiling))
  end)
  section(function()
  add("UnitPower %s UnitPowerMax %s", describe(try(UnitPower, "player", 0)), describe(try(UnitPowerMax, "player", 0)))
  end)
  section(function()
  local real = Game.readBuffs()
  if real then
    add("buffs readable: seal %s stacks %s x%s blessing %s", tostring(real.seal), tostring(real.stored), tostring(real.stacks), tostring(real.blessing))
  else
    add("buffs not readable right now")
  end
  local t = Game.tracker
  add("counted: seal %s stacks %s x%d swing speed %s", tostring(t.seal), tostring(t.stored), t.stacks, tostring(t.swingSpeed))
  add("state: seal known %s, seal uncertain %s, stacks uncertain %s",
    tostring(t.sealKnown), tostring(Game.sealUncertain == true), tostring(Game.stackUncertain == true))
  end)
  section(function()
  add("aura form %s enemies %s creature %s", describe(try(GetShapeshiftForm)), tostring(Game.enemies()), describe(select(2, try(UnitCreatureType, "target"))))
  local index = plain(try(GetMacroIndexByName, Data.MACRO_NAME)) or 0
  add("macro index %d key %s", index, tostring(Game.keys.attack))
  if index > 0 then add("macro body: %s", (plain(try(GetMacroBody, index)) or "?"):gsub("\n", " | ")) end
  add("events refused: %s", #Game.refused > 0 and table.concat(Game.refused, " ") or "none")
  local s = Game.stats
  add("stats: fights %s swings %s misses %s judgements %s holy strikes %s compared %s drifted %s", tostring(s.fights), tostring(s.swings),
    tostring(s.misses), tostring(s.judgement), tostring(s.holy_strike), tostring(s.compared), tostring(s.drifted))
  for name, cd in pairs(Game.tracker.cooldowns) do add("cooldown %s %.1f", name, cd) end
  local c = Game.cdm
  local shown = {}
  for id, where in pairs(c.found) do shown[#shown + 1] = id .. " in " .. where end
  add("cooldown manager: %s", #shown > 0 and table.concat(shown, ", ") or "no Sigil-relevant buttons found")
  add("cooldown manager stacks: agree %d, shows down while counted %d, shows up while none counted %d", c.echoAgree, c.echoDown, c.echoUp)
  add("cooldown manager seal: agree %d, shows down while counted %d, shows up while none counted %d", c.sealAgree, c.sealDown, c.sealUp)
  add("count corrections made: %d", c.fixes or 0)
  if ns.Native then add("game-drawn stacks: %s", ns.Native.status) end
  local both, single = Game.compareLines()
  for _, line in ipairs(both) do add("kill time %s", line) end
  for _, line in ipairs(single) do add("kill time %s", line) end
  end)
  return out
end
