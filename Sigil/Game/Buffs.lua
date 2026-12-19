-- Buffs: the real seal, stacks and blessing, readable out of combat only,
-- and the aura, which the game treats as a stance and shows in combat too.
local _, ns = ...
local Data = ns.Data
local Game = ns.Game
local plain, field, try, issecret = Game.plain, Game.field, Game.try, Game.issecret
local C_Spell, C_UnitAuras = C_Spell or {}, C_UnitAuras or {}

local function aurasReadable()
  if Game.inCombat then return false end
  local check = C_Secrets and C_Secrets.ShouldAurasBeSecret
  if not check then return true end
  local ok, secret = pcall(check)
  if not ok or issecret(secret) or type(secret) ~= "boolean" then
    if not Game.auraReadFailed then Game.log("error: could not check whether auras are readable") end
    Game.auraReadFailed = true
    return false
  end
  return not secret
end

local function playerBuff(id)
  local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
  if not ok or issecret(aura) or (aura ~= nil and type(aura) ~= "table") then
    if not Game.auraReadFailed then Game.log("error: could not read player auras") end
    Game.auraReadFailed = true
    return nil, false
  end
  return aura, true
end

-- Reads the real seal, stacks and blessing. Returns nil when not readable.
function Game.readBuffs()
  if not aurasReadable() then return nil end
  local real = { seal = false, stacks = 0 }
  for key in pairs(Data.SEALS) do
    for _, id in ipairs(Data.spells[key]) do
      local aura, ok = playerBuff(id)
      if not ok then return nil end
      if aura then
        real.seal = key
        real.sealExpires = field(aura, "expirationTime")
      end
    end
  end
  for key, id in pairs(Data.echo) do
    local aura, ok = playerBuff(id)
    if not ok then return nil end
    if aura then
      real.stored = key
      real.stacks = math.max(1, field(aura, "applications") or 1)
      real.stacksExpire = field(aura, "expirationTime")
    end
  end
  -- Blessings: one pass over the buffs, matching the spell ID (any
  -- language) or the English name (a blessing the ID list doesn't have).
  -- With more than one blessing the one that lasts longest counts.
  real.blessing = false
  local function found(aura)
    local expires = field(aura, "expirationTime")
    if not real.blessing or (expires and real.blessingExpires and expires > real.blessingExpires) then
      real.blessingExpires = expires
    elseif not expires then
      real.blessingExpires = nil       -- no end known: never counted as run out
    end
    real.blessing = true
  end
  local seen = 0
  local listed = pcall(function()
    for i = 1, 40 do
      local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
      if not aura then break end
      seen = seen + 1
      local id, name = field(aura, "spellId"), field(aura, "name")
      if (id and Data.BLESSING[id]) or (name and (name:find("^Blessing of") or name:find("^Greater Blessing"))) then
        found(aura)
      end
    end
  end)
  -- No buff could be listed at all: ask for each blessing by ID instead.
  if not listed or seen == 0 then
    for id in pairs(Data.BLESSING) do
      local aura, ok = playerBuff(id)
      if not ok then return nil end
      if aura then found(aura) end
    end
  end
  Game.auraReadFailed = nil
  return real
end

-- The after-fight check waits until half a second after the last swing: an
-- aura change right as combat ends can run it before the game has added
-- that swing's stack (seen live in a group: counted x2, real x1).
local SETTLE = 0.5

function Game.syncBuffs()
  if Game.compareDue and Game.swingAt then
    local wait = Game.swingAt + SETTLE - GetTime()
    if wait > 0 then
      if not Game.settleQueued then
        Game.settleQueued = true
        C_Timer.After(wait, function()
          Game.settleQueued = nil
          if not Game.inCombat then Game.syncBuffs() end
        end)
      end
      return
    end
  end
  local real = Game.readBuffs()
  if not real then
    if not Game.inCombat then
      Game.buffReadPending = true
      Game.tracker.sealKnown = false
    end
    return
  end
  Game.buffReadPending = nil
  local compare = Game.compareDue
  Game.compareDue = nil
  local now = GetTime()
  local t = Game.tracker
  if compare then
    t:expire(now)
    local stats = Game.stats
    stats.compared = (stats.compared or 0) + 1
    Game.log("after fight: counted %s x%d, real %s x%d, seal counted %s real %s", tostring(t.stored), t.stacks,
      tostring(real.stored), real.stacks, tostring(t.seal), tostring(real.seal))
    if t.stacks ~= real.stacks or (real.stacks > 0 and t.stored ~= real.stored) then
      stats.drifted = (stats.drifted or 0) + 1
      Game.log("drift: counted %s x%d, real %s x%d", tostring(t.stored), t.stacks, tostring(real.stored), real.stacks)
      if stats.drifted == 3 and ns.say then
        ns.say("My stack count has been off after 3 fights. Type /sigil check then /reload so it can be looked at.")
      end
    end
    if (t.seal or false) ~= real.seal then
      Game.log("seal drift: counted %s, real %s", tostring(t.seal), tostring(real.seal))
    end
  end
  t:sync(real, now)
  Game.sealUncertain, Game.stackUncertain = nil, nil
  Game.blessing = real.blessing
  Game.blessingExpires = real.blessing and real.blessingExpires or nil
end

-- Paladin auras are "stances" to the game, readable even in combat.
-- Returns "missing", "wrong" (not the aura picked in options) or nil.
function Game.auraState()
  local count = plain(try(GetNumShapeshiftForms))
  local form = plain(try(GetShapeshiftForm))
  if form == nil then return nil end
  if form ~= 0 then Game.formSeen = true end
  if not Game.formSeen and not (count and count > 0) then return nil end   -- can't tell: don't nag
  if form == 0 then return "missing" end
  local want = ns.db and ns.db.aura
  if not want or want == "any" or not Game.known[want] then return nil end
  local _, _, _, spellID = try(GetShapeshiftFormInfo, form)
  spellID = plain(spellID)
  if not spellID then return nil end
  local active = Data.byId[spellID]
  if not active then
    -- an aura rank not in the ID list: compare by name
    local name = plain(try(C_Spell.GetSpellName, spellID))
    if name == Game.name(want) then return nil end
    return name and "wrong" or nil
  end
  return active ~= want and "wrong" or nil
end

function Game.blessingMissing(now)
  if not (Game.known.might or Game.known.bow) then return nil end
  if Game.blessing == nil then return nil end
  if Game.blessing and Game.blessingExpires and Game.blessingExpires > 0 and now > Game.blessingExpires then
    return true
  end
  return not Game.blessing
end
