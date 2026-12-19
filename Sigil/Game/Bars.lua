-- The action bars: which key each of Sigil's buttons is on, the Attack
-- macro, and placing missing buttons into empty slots.
local _, ns = ...
local Data = ns.Data
local Game = ns.Game
local plain, try, issecret = Game.plain, Game.try, Game.issecret
local C_Spell = C_Spell or {}

local function keyText(key)
  if not key then return nil end
  key = key:gsub("SHIFT%-", "S-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-")
  key = key:gsub("NUMPAD", "N"):gsub("MOUSEWHEELUP", "MwU"):gsub("MOUSEWHEELDOWN", "MwD"):gsub("BUTTON", "M")
  return key
end

-- Which key each of Sigil's buttons sits on, by scanning the action bars.
function Game.scanKeys()
  local found = {}
  for slot = 1, 180 do
    local binding = Data.bindingForSlot(slot)
    if binding then
      local kind, id = try(GetActionInfo, slot)
      kind, id = plain(kind), plain(id)
      local key
      if kind == "macro" then
        local text = plain(try(GetActionText, slot))
        local index = plain(try(GetMacroIndexByName, Data.MACRO_NAME)) or 0
        local spell = type(id) == "number" and Data.byId[id]
        if text == Data.MACRO_NAME or (text == nil and index > 0 and id == index) then
          key = "attack"
        elseif text == nil and index > 0 and (spell == "judgement" or spell == "holy_strike") then
          key = "attack"   -- on this client a macro slot reports the spell it will cast
        end
      elseif kind == "spell" and type(id) == "number" then
        key = Data.byId[id]
      end
      if key and not found[key] then
        found[key] = keyText(plain(try(GetBindingKey, binding))) or false
      end
    end
  end
  Game.keys = found
end

function Game.keyFor(id)
  if id == "attack" then
    if (ns.db and ns.db.attackKeys) == 2 then
      local a, b = Game.keys.judgement, Game.keys.holy_strike
      if a and b then return a .. " " .. b end
      return a or b or nil
    end
    return Game.keys.attack or nil
  end
  return Game.keys[id] or nil
end

---------------------------------------------------------------------------
-- The Attack macro
---------------------------------------------------------------------------

function Game.macroBody()
  -- A fixed icon: without a name the button shows whichever spell is first
  -- in the list.
  local face = Game.known.holy_strike or Game.known.judgement
  local faceName = face and plain(try(C_Spell.GetSpellName, face))
  local lines = { faceName and ("#showtooltip " .. faceName) or "#showtooltip", "/startattack" }
  -- A macro press stops at the first spell that uses the global cooldown and
  -- can't be cast. Live, Hammer of Justice on cooldown kept Holy Strike from
  -- firing. So only spells that are reliably castable go here: Judgement
  -- (off the global cooldown), Holy Strike, and Exorcism last. Hammer of
  -- Justice, Hammer of Wrath (low targets only) and Exorcism (undead and
  -- demons only) are manual keys with marks. Exorcism below Holy Strike
  -- never went off live: Holy Strike either fires or, on cooldown, stops the
  -- press.
  local order = { "judgement", "holy_strike" }
  for _, key in ipairs(order) do
    if Game.known[key] then
      local name = plain(try(C_Spell.GetSpellName, Game.known[key]))
      if name then lines[#lines + 1] = "/cast " .. name end
    end
  end
  return table.concat(lines, "\n")
end

-- Creates or updates the macro. Returns "ok", "custom", "combat", "failed",
-- "later" or "none". Sigil remembers the text it last wrote: a macro that no
-- longer matches it was changed by the player, and is left as they made it
-- ("custom") until /sigil macro reset.
-- The macro's text as the game holds it, which may not be letter for letter
-- what was sent.
local function writtenMacro(sent)
  local index = plain(try(GetMacroIndexByName, Data.MACRO_NAME)) or 0
  return index > 0 and plain(try(GetMacroBody, index)) or sent
end

function Game.ensureMacro(force)
  if Game.inCombat or (InCombatLockdown and InCombatLockdown()) then return "combat" end
  local body = Game.macroBody()
  if not body:find("/cast") then return "none" end
  local db = ns.db or {}
  local index = plain(try(GetMacroIndexByName, Data.MACRO_NAME)) or 0
  if index > 0 then
    local current = plain(try(GetMacroBody, index))
    if current == body then db.macroBody = current return "ok" end
    if not current then return "failed" end
    if not force and current ~= db.macroBody then return "custom" end
    local ok = pcall(EditMacro, index, nil, nil, body)
    if ok then db.macroBody = writtenMacro(body) end
    return ok and "ok" or "failed"
  end
  if not Game.macrosLoaded then return "later" end
  local ok, made = pcall(CreateMacro, Data.MACRO_NAME, "INV_Misc_QuestionMark", body, true)
  if not ok or not made then
    ok, made = pcall(CreateMacro, Data.MACRO_NAME, "INV_Misc_QuestionMark", body, false)
  end
  Game.log("macro create ok=%s result=%s", tostring(ok), tostring(made))
  if ok and made then db.macroBody = writtenMacro(body) end
  return (ok and made) and "ok" or "failed"
end

function Game.pickup(id)
  if Game.inCombat then return false end
  pcall(ClearCursor)
  if id == "attack" then
    return (pcall(PickupMacro, Data.MACRO_NAME))
  end
  local spell = Game.known[id]
  if not spell then return false end
  if C_Spell.PickupSpell then return (pcall(C_Spell.PickupSpell, spell)) end
  if PickupSpell then return (pcall(PickupSpell, spell)) end
  return false
end

-- Only "definitely empty" counts: placing onto a full slot would knock the
-- old button off the bar.
local function slotEmpty(slot)
  local ok, kind = pcall(GetActionInfo, slot)
  if not ok or issecret(kind) then return false end
  return kind == nil
end

-- Where the missing buttons would go. Only ever empty slots.
function Game.placementPlan(items)
  local plan, taken = {}, {}
  local function free(slot) return not taken[slot] and slotEmpty(slot) end
  for index, id in ipairs(items) do
    local slot
    if free(index) then
      slot = index
    else
      for s = 1, 12 do if free(s) then slot = s break end end
      if not slot then for s = 61, 72 do if free(s) then slot = s break end end end
    end
    if slot then taken[slot] = true; plan[#plan + 1] = { id = id, slot = slot } end
  end
  return plan
end

function Game.place(plan)
  if Game.inCombat or (InCombatLockdown and InCombatLockdown()) then return 0 end
  local done = 0
  for _, p in ipairs(plan) do
    if slotEmpty(p.slot) and Game.pickup(p.id) then
      local ok = pcall(PlaceAction, p.slot)
      pcall(ClearCursor)
      if ok and not slotEmpty(p.slot) then done = done + 1 end
      Game.log("place %s slot %d ok=%s", p.id, p.slot, tostring(ok))
    end
  end
  Game.scanKeys()
  return done
end

function Game.slotLabel(slot)
  local binding = Data.bindingForSlot(slot)
  local key = binding and keyText(plain(try(GetBindingKey, binding)))
  local i = (slot - 1) % 12 + 1
  local bar = slot <= 12 and "main bar" or (slot >= 61 and slot <= 72) and "bottom left bar" or "bar"
  if key then return ("%s, button %d (key %s)"):format(bar, i, key) end
  return ("%s, button %d"):format(bar, i)
end
