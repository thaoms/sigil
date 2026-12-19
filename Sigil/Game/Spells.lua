-- The character's spells: which are known, what they cost, whether the
-- game says they can be cast, and the mana level worked out from that.
local _, ns = ...
local Data, Mana = ns.Data, ns.Mana
local Game = ns.Game
local plain, field, try = Game.plain, Game.field, Game.try
local C_Spell, C_SpellBook = C_Spell or {}, C_SpellBook or {}

local function isKnown(id)
  local known = plain(try(C_SpellBook.IsSpellKnown, id))
  if known == nil then known = plain(try(IsSpellKnown, id)) end
  return known == true
end

local function manaCost(id)
  local costs = try(C_Spell.GetSpellPowerCost, id)
  if type(costs) ~= "table" then return nil end
  local found
  pcall(function()
    for _, c in ipairs(costs) do
      local kind, cost = field(c, "type"), field(c, "cost")
      if kind == 0 and cost and cost > 0 then found = cost break end
    end
  end)
  return found
end

function Game.scanSpells()
  for key, ids in pairs(Data.spells) do
    local best
    for _, id in ipairs(ids) do
      if isKnown(id) then best = id end
    end
    Game.known[key] = best
    if best then
      local c = manaCost(best)
      if c then Game.cost[key] = c end
    end
  end
  Game.flags = nil
  Game.detectUnsealedWrath()
  if Game.tracker then Game.tracker.unsealedWrath = Game.unsealedWrath ~= false end
  Game.manaAt = nil
  Game.buildProbes()
end

-- The game's own icon for one of Sigil's calls.
function Game.icon(id)
  if id == "idle" or id == "attack" then id = Game.known.holy_strike and "holy_strike" or "judgement" end
  local spell = Game.known[id]
  if not spell then return nil end
  return plain(try(C_Spell.GetSpellTexture, spell))
end

function Game.name(key)
  local id = Game.known[key]
  return id and plain(try(C_Spell.GetSpellName, id)) or Data.label[key]
end

-- Unsealed Wrath is a talent; talents don't always answer the "known" check.
function Game.detectUnsealedWrath()
  if isKnown(Data.UNSEALED_WRATH) then Game.unsealedWrath, Game.unsealedWrathHow = true, "spellbook" return end
  local found
  pcall(function()
    local config = C_ClassTalents.GetActiveConfigID()
    local info = C_Traits.GetConfigInfo(config)
    for _, tree in ipairs(info.treeIDs) do
      for _, nodeID in ipairs(C_Traits.GetTreeNodes(tree)) do
        local node = C_Traits.GetNodeInfo(config, nodeID)
        if node and node.entryIDs then
          for _, entryID in ipairs(node.entryIDs) do
            local entry = C_Traits.GetEntryInfo(config, entryID)
            local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
            if def and def.spellID == Data.UNSEALED_WRATH then
              found = (node.ranksPurchased or 0) > 0
            end
          end
        end
      end
    end
  end)
  if found ~= nil then
    Game.unsealedWrath, Game.unsealedWrathHow = found, "talents"
  else
    Game.unsealedWrath, Game.unsealedWrathHow = true, "assumed"
  end
end

-- Spells of different mana cost: which of them the game says we can afford
-- brackets the real (hidden) mana value.
function Game.buildProbes()
  local seen, list = {}, {}
  local function add(id)
    if not id or not isKnown(id) then return end
    local c = manaCost(id)
    if c and not seen[c] then seen[c] = true; list[#list + 1] = { id = id, cost = c } end
  end
  for _, ids in pairs(Data.spells) do
    for _, id in ipairs(ids) do add(id) end
  end
  pcall(function()
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
      local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
      for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
        local item = C_SpellBook.GetSpellBookItemInfo(i, Enum.SpellBookSpellBank.Player)
        if item and not item.isPassive then add(plain(item.spellID)) end
      end
    end
  end)
  table.sort(list, function(a, b) return a.cost < b.cost end)
  if #list > 0 then Game.probes = list end
end

function Game.manaLevel()
  local now = GetTime()
  if Game.lastLevel and Game.manaAt and now - Game.manaAt < 0.3 then return Game.lastLevel end
  Game.manaAt = now
  local probes = {}
  for i, p in ipairs(Game.probes) do
    local _, short = try(C_Spell.IsSpellUsable, p.id)
    short = plain(short)
    if short ~= nil then probes[#probes + 1] = { cost = p.cost, affordable = not short } end
  end
  local primary, secondary = ns.Engine.pair(Game.knownFlags(), ns.db or {})
  local weave = (primary and Game.cost[primary] or 0) + (secondary and Game.cost[secondary] or 0)
  local level, floor, ceiling = Mana.level(probes, { weave = weave, attack = Game.cost.holy_strike or 0 }, Game.lastLevel)
  Game.lastLevel, Game.manaFloor, Game.manaCeiling = level, floor, ceiling
  return level
end

function Game.afford(key)
  local id = Game.known[key]
  if not id then return nil end
  local _, short = try(C_Spell.IsSpellUsable, id)
  short = plain(short)
  if short == nil then return nil end
  return not short
end

-- true when the game says the spell can be cast now (ignoring mana), nil when hidden
-- The game calls every spell unusable during the global cooldown and while
-- casting, so only a reading outside those counts; it stands until the next.
Game.usableSeen = {}
function Game.usable(key)
  local id = Game.known[key]
  if not id then return nil end
  local gcd = field(try(C_Spell.GetSpellCooldown, Data.GCD_SPELL), "isActive")
  local casting = UnitCastingInfo and plain(try(UnitCastingInfo, "player")) ~= nil
  if gcd ~= true and not casting then
    local usable, short = try(C_Spell.IsSpellUsable, id)
    usable, short = plain(usable), plain(short)
    if usable == nil then Game.usableSeen[key] = nil
    else Game.usableSeen[key] = usable == true or short == true end
  end
  return Game.usableSeen[key]
end

-- Hammer of Wrath only works on a low target, and the game's "usable" says
-- so. Sigil trusts that only after seeing it say "no" once on a live
-- target: otherwise a client that always says "yes" would light the mark
-- all fight. Remembered per character. (As the Paladin Toolkit does.)
function Game.howUsable(liveTarget)
  if not liveTarget then return nil end
  local usable = Game.usable("how")
  if usable == false and liveTarget and not ns.db.howGate then
    ns.db.howGate = true
    Game.log("hammer of wrath: the game says not usable on a healthy target, so usable means low enough")
  end
  if not ns.db.howGate then return nil end
  return usable
end

-- Exorcism: the target's creature type decides (3 Demon, 6 Undead), as the
-- Paladin Toolkit does. The game's "usable" answer ignores the target's type
-- (live in Uldaman it said yes on every mob), so it can't stand in. When the
-- type is hidden, as it is in some dungeons, a type read earlier for the same
-- target still counts; with none, there is no mark.
local EXORCISABLE = { [3] = true, [6] = true }
Game.creatureSeen = {}
function Game.exorcismUsable(liveTarget)
  if not liveTarget then return nil end
  local guid = plain(try(UnitGUID, "target"))
  local _, id = try(UnitCreatureType, "target")
  id = plain(id)
  if type(id) == "number" then
    if guid then Game.creatureSeen[guid] = id end
  else
    id = guid and Game.creatureSeen[guid]
    if not id then
      if guid ~= Game.creatureUnreadFor then
        Game.creatureUnreadFor = guid or true
        Game.log("exorcism: target creature type hidden, no mark")
      end
      return nil
    end
  end
  if not EXORCISABLE[id] then return false end
  return Game.usable("exorcism") == true
end

-- true when off cooldown (the global cooldown doesn't count), nil when unknown
function Game.ready(key)
  local id = Game.known[key]
  if not id then return nil end
  local info = try(C_Spell.GetSpellCooldown, id)
  if type(info) ~= "table" then return nil end
  local active = field(info, "isActive")
  if active == nil then return nil end
  if not active then return true end
  local gcd = field(try(C_Spell.GetSpellCooldown, Data.GCD_SPELL), "isActive")
  if gcd ~= false then return nil end
  return false
end

local FLAG_KEYS = { "command", "righteousness", "wisdom", "light", "justice", "crusader", "consecration", "hoj", "how", "exorcism" }
-- Which of Sigil's spells the character has. Built once per spell scan;
-- callers only read it.
function Game.knownFlags()
  local flags = Game.flags
  if not flags then
    flags = {}
    for _, key in ipairs(FLAG_KEYS) do flags[key] = Game.known[key] ~= nil end
    Game.flags = flags
  end
  return flags
end
