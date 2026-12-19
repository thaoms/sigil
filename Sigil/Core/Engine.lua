-- Decides what the halo shows. Pure Lua: a view of the fight goes in, one
-- call comes out. With the Attack macro, all attacks share a key, so the
-- only calls that need a decision are the seals.
local _, ns = ...

local Engine = {}
ns.Engine = Engine

local COMFORTABLE, EMPTY = 3, 1
local REFRESH_BEFORE = 2      -- re-cast a seal this many seconds before it runs out
local STUN_WINDOW = 3         -- cue Hammer of Justice when Judgement is this close

local function call(id, why, urgent)
  return { id = id, why = why, urgent = urgent or false }
end

-- view fields (all optional unless noted):
--   combat, target        booleans
--   seal, sealRemains     active seal key and seconds left
--   stored, stacks        Unsealed Wrath copies
--   manaLevel             3 comfortable, 2 low, 1 nearly empty
--   known[key]            spells the character has
--   afford[key]           false when the game says "not enough mana"
--   ready[key]            cooldown is up
--   usable[key]           true when the game says it can be cast now (Hammer of Wrath: target low)
--   judgementRemains      seconds until Judgement is ready
--   enemies               enemies in melee, nil when unknown
--   auraMissing, blessingMissing
-- Which two seals to weave. "auto" means Command then Righteousness, falling
-- back to whatever the character knows.
function Engine.pair(known, settings)
  local primary = settings.primary
  if not primary or primary == "auto" or not known[primary] then
    primary = known.command and "command" or (known.righteousness and "righteousness" or nil)
  end
  local secondary = settings.secondary
  if secondary == "none" then
    secondary = nil
  elseif not secondary or secondary == "auto" or not known[secondary] then
    secondary = (primary == "command" and known.righteousness) and "righteousness"
      or (primary == "righteousness" and known.command) and "command" or nil
  end
  if secondary == primary then secondary = nil end
  return primary, secondary
end

function Engine.decide(view, settings)
  local known = view.known or {}
  local afford = view.afford or {}
  local ready = view.ready or {}
  local level = view.manaLevel or COMFORTABLE
  local seal, stored, stacks = view.seal, view.stored, view.stacks or 0

  local primary, secondary = Engine.pair(known, settings)
  local weave = secondary and view.unsealedWrath ~= false and settings.weave ~= false
  -- Seal of Wisdom as the low-mana fallback, unless it is already one of the pair
  local recover = settings.recover
  local useWisdom = known.wisdom and recover ~= "blessing" and recover ~= "off" and primary ~= "wisdom" and secondary ~= "wisdom"
  -- Crusader opener: judge Seal of the Crusader once per target before the weave
  local opener = settings.opener
  local wantOpener = known.crusader and view.target and not view.crusaderDone
    and (opener == "always" or (opener == "elite" and view.elite))

  local out = { mana = level, stacks = stacks, stored = stored, seal = seal, enemies = view.enemies, side = {}, marks = {} }
  local active = view.combat or view.target

  local function seals()
    if not primary then return nil end
    if view.sealKnown == false or view.sealUncertain then return nil end
    local expiring = seal and (view.sealRemains or 99) < REFRESH_BEFORE

    if level == EMPTY and useWisdom then
      if seal ~= "wisdom" or expiring then
        return call("wisdom", "Nearly out of mana. Seal of Wisdom gives mana back as you hit.", true)
      end
      return nil
    end
    if wantOpener then
      if seal ~= "crusader" then
        return call("crusader", "Opener: Judgement will mark the target.", true)
      end
      return nil              -- the Attack key's Judgement applies the mark
    end
    if not seal then
      return call(primary, "No seal active.", true)
    end
    if seal == "crusader" and opener and opener ~= "off" then
      return call(primary, "Target marked. On to your main seal.", true)
    end
    if seal == "wisdom" and useWisdom then
      if level == COMFORTABLE then
        return call(primary, "Mana is back. Return to your seal.", false)
      end
      if expiring then return call("wisdom", "Seal of Wisdom is about to run out.", false) end
      return nil
    end
    if seal ~= primary and seal ~= secondary then
      return nil              -- a seal the player chose on purpose: leave it alone
    end
    if not weave then
      if expiring then return call(seal, "Your seal is about to run out.", false) end
      return nil
    end
    if seal == primary then
      if level == COMFORTABLE and stored == primary and stacks >= 3 then
        return call(secondary, "Swap at 3 stacks. Your next swing releases them.", true)
      end
      if expiring then return call(primary, "Your seal is about to run out.", false) end
      return nil
    end
    -- the secondary seal is active
    if stored == primary and stacks > 0 then
      return nil              -- waiting for the swing that releases the stacks
    end
    if level ~= COMFORTABLE then
      return call(primary, "Mana is getting low. Stay on your main seal.", false)
    end
    if settings.pattern == "even" then
      -- build three copies of the second seal too: fewer seal casts
      if stored == secondary and stacks >= 3 then
        return call(primary, "Swap at 3 stacks. Your next swing releases them.", true)
      end
      if expiring then return call(secondary, "Your seal is about to run out.", false) end
      return nil
    end
    return call(primary, "Stacks released. Swap back and rebuild.", true)
  end

  local main = active and seals() or nil
  -- A seal can only be cast once the global cooldown is over. If the next
  -- swing lands before that, pulsing now would ask for the impossible:
  -- say so, and call the swap properly once the swing has happened.
  if main and main.urgent and seal and main.id ~= seal and view.swingRemains and view.gcdRemains
    and view.gcdRemains > view.swingRemains + 0.05 then
    main = call(main.id, "Swap right after this swing.", false)
  end
  if main and afford[main.id] == false then
    main = nil
    out.broke = true
  end
  out.twistReady = main and main.urgent and seal and main.id ~= seal and weave
    and (main.id == primary or main.id == secondary) and stored == seal and stacks >= 3 or false

  if main then
    out.main = main
  elseif not active then
    out.main = call("idle", "")
  else
    local why = "Keep attacking."
    if out.broke then
      why = "Not enough mana for a seal. Keep attacking."
    elseif view.sealKnown == false or view.sealUncertain then
      why = "Check your active seal."
    elseif weave and stacks > 0 and ((seal == secondary and stored == primary) or (seal == primary and stored == secondary)) then
      why = "Your next swing releases the stacks."
    elseif weave and level == COMFORTABLE and (seal == primary or (seal == secondary and settings.pattern == "even")) then
      why = ("Building stacks: %d of 3."):format(stored == seal and stacks or 0)
    elseif weave and level ~= COMFORTABLE and seal == primary then
      why = "Mana is getting low. Staying on your main seal."
    elseif level == EMPTY and seal == "wisdom" and useWisdom then
      why = "Recovering mana."
    elseif wantOpener and seal == "crusader" then
      why = "Judgement marks the target."
    end
    out.main = call("attack", why)
  end

  -- what comes after the current call, for the small preview orb
  if weave and level == COMFORTABLE and active and view.sealKnown ~= false and not view.sealUncertain then
    if out.main.id == "attack" and seal == primary and stored == primary and stacks == 2 then
      out.next = secondary
    elseif settings.pattern == "even" then
      if out.main.id == "attack" and seal == secondary and stored == secondary and stacks == 2 then out.next = primary end
    elseif out.main.id == secondary or (out.main.id == "attack" and seal == secondary) then
      out.next = primary
    end
  end

  if view.combat then
    local howReady = view.target and settings.howCue ~= false and known.how and view.usable and view.usable.how == true
      and ready.how == true and afford.how ~= false
    local exorcismReady = view.target and settings.exorcismCue ~= false and known.exorcism and view.usable and view.usable.exorcism == true
      and ready.exorcism == true and afford.exorcism ~= false
    -- Hammer of Wrath only works on a low target, so it can't be in the
    -- Attack macro: a failed cast there would stop Holy Strike.
    if howReady and settings.howPlacement ~= "main" then
      out.side[#out.side + 1] = "how"
    end
    -- Exorcism only works on undead and demons; same reason, same mark.
    if exorcismReady and settings.exorcismPlacement ~= "main" then
      out.side[#out.side + 1] = "exorcism"
    end
    local cons = settings.consecration or "aoe"
    local bigPull = (view.enemies or 0) >= 3
    -- On a big pull Consecration stays until mana is nearly empty; otherwise
    -- it's the first thing dropped when mana gets low.
    local manaOk = level == COMFORTABLE or (bigPull and level > EMPTY)
    if known.consecration and ready.consecration and manaOk and afford.consecration ~= false
      and (cons == "always" or (cons == "aoe" and bigPull)) then
      out.side[#out.side + 1] = "consecration"
    end
    if settings.hojCue ~= false and known.hoj and ready.hoj and seal == "command"
      and (view.judgementRemains or 99) <= STUN_WINDOW and afford.hoj ~= false then
      out.side[#out.side + 1] = "hoj"
    end
    if howReady and settings.howPlacement == "main" then
      out.main = call("how", "Target is low enough.", true)
    elseif exorcismReady and settings.exorcismPlacement == "main" then
      out.main = call("exorcism", "Target is undead or a demon.", true)
    end
  end

  if settings.upkeep ~= false then
    if view.auraMissing then out.marks.aura = true end
    if view.auraWrong then out.marks.auraWrong = true end
    if view.blessingMissing then out.marks.blessing = true end
  end
  if active and (view.sealKnown == false or view.sealUncertain) then out.marks.sealUncertain = true end
  if view.stackUncertain or (view.combat and view.inGroup and weave) then out.marks.stackUncertain = true end
  -- Without Seal of Wisdom the blessing is the only way to recover in a fight,
  -- unless the player turned low-mana help off.
  local wantBlessing = level == EMPTY and recover ~= "off" and (not useWisdom or recover == "both")
  if not view.combat and level < COMFORTABLE then out.marks.drink = true end
  if wantBlessing then out.marks.blessingOfWisdom = true end

  return out
end
