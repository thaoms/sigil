-- Run with: luajit tests/run.lua   (from the repo root)
local ns = {}
for _, f in ipairs({ "Tracker", "Mana", "Engine" }) do
  assert(loadfile("Sigil/Core/" .. f .. ".lua"))("Sigil", ns)
end
local Tracker, Mana, Engine = ns.Tracker, ns.Mana, ns.Engine

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n     " .. tostring(err)) end
end
local function eq(a, b, msg)
  if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

local ALL = { command = true, righteousness = true, wisdom = true, consecration = true, hoj = true }
local function view(t, extra)
  local v = t:snapshot(extra.now)
  v.combat, v.target, v.known, v.sealKnown = true, true, ALL, true
  for k, x in pairs(extra) do v[k] = x end
  return v
end

test("weave: full cycle with a 3.3 speed weapon", function()
  local t = Tracker.new()
  local S = {}
  eq(Engine.decide(view(t, { now = 0 }), S).main.id, "command")
  t:castSeal("command", 0)
  eq(Engine.decide(view(t, { now = 0.1 }), S).main.id, "attack")
  t:swing(1.0, 3.3); eq(t.stacks, 1)
  t:swing(4.3, 3.3); eq(t.stacks, 2)
  local d = Engine.decide(view(t, { now = 4.4 }), S)
  eq(d.main.id, "attack"); eq(d.next, "righteousness")
  t:swing(7.6, 3.3); eq(t.stacks, 3)
  d = Engine.decide(view(t, { now = 7.7 }), S)
  eq(d.main.id, "righteousness"); eq(d.main.urgent, true); eq(d.main.why, "Swap at 3 stacks. Your next swing releases them.")
  t:castSeal("righteousness", 8.0)
  d = Engine.decide(view(t, { now = 8.1 }), S)
  eq(d.main.id, "attack"); eq(d.main.why, "Your next swing releases the stacks.")
  local rel = t:swing(10.9, 3.3)
  eq(rel.seal, "command"); eq(rel.count, 3)
  eq(t.stored, "righteousness"); eq(t.stacks, 1)
  eq(Engine.decide(view(t, { now = 11.0 }), S).main.id, "command")
  t:castSeal("command", 11.2)
  rel = t:swing(14.2, 3.3)
  eq(rel.seal, "righteousness"); eq(rel.count, 1)
  eq(t.stored, "command"); eq(t.stacks, 1)
  eq(Engine.decide(view(t, { now = 14.3 }), S).main.id, "attack")
end)

test("swap that can't beat the next swing is called for after it", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  local v = view(t, { now = 10.5 })          -- next swing in 0.4s
  v.gcdRemains = 1.2                          -- but the global cooldown has 1.2s left
  local d = Engine.decide(v, {})
  eq(d.main.id, "righteousness"); eq(d.main.urgent, false); eq(d.main.why, "Swap right after this swing.")
  v = view(t, { now = 10.5 }); v.gcdRemains = 0.2
  eq(Engine.decide(v, {}).main.urgent, true)
end)

test("seal pair can be chosen", function()
  local t = Tracker.new()
  local known = { command = true, righteousness = true, light = true, wisdom = true }
  local S = { primary = "righteousness", secondary = "light" }
  eq(Engine.decide(view(t, { now = 0, known = known }), S).main.id, "righteousness")
  t:castSeal("righteousness", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  eq(Engine.decide(view(t, { now = 7.7, known = known }), S).main.id, "light")
  local p, s2 = Engine.pair(known, { secondary = "none" })
  eq(p, "command"); eq(s2, nil)
  p, s2 = Engine.pair({ righteousness = true }, { primary = "command" })
  eq(p, "righteousness", "falls back when the chosen seal isn't known")
  -- Seal of Wisdom as the second seal is woven, not treated as mana recovery
  S = { secondary = "wisdom" }
  t = Tracker.new(); t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  eq(Engine.decide(view(t, { now = 7.7, known = known }), S).main.id, "wisdom")
  t:castSeal("wisdom", 8); t:swing(10.9, 3.3)
  eq(Engine.decide(view(t, { now = 11, known = known }), { secondary = "wisdom", pattern = "burst" }).main.id, "command")
end)

test("crusader opener", function()
  local t = Tracker.new()
  local known = { command = true, righteousness = true, crusader = true }
  local S = { opener = "elite" }
  eq(Engine.decide(view(t, { now = 0, known = known }), S).main.id, "command", "not an elite: no opener")
  local d = Engine.decide(view(t, { now = 0, known = known, elite = true }), S)
  eq(d.main.id, "crusader")
  t:castSeal("crusader", 0)
  d = Engine.decide(view(t, { now = 1, known = known, elite = true }), S)
  eq(d.main.id, "attack"); eq(d.main.why, "Judgement marks the target.")
  d = Engine.decide(view(t, { now = 2, known = known, elite = true, crusaderDone = true }), S)
  eq(d.main.id, "command"); eq(d.main.why, "Target marked. On to your main seal.")
  eq(Engine.decide(view(Tracker.new(), { now = 0, known = known }), { opener = "always" }).main.id, "crusader")
  eq(Engine.decide(view(t, { now = 2, known = known, elite = true }), { opener = "off" }).main.id, "attack", "off: crusader is left alone")
end)

test("even pattern: three of each seal", function()
  local t = Tracker.new()
  local S = { pattern = "even" }
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  eq(Engine.decide(view(t, { now = 7.7 }), S).main.id, "righteousness")
  t:castSeal("righteousness", 8)
  t:swing(10.9, 3.3)
  local d = Engine.decide(view(t, { now = 11 }), S)
  eq(d.main.id, "attack"); eq(d.main.why, "Building stacks: 1 of 3.")
  t:swing(14.2, 3.3)
  eq(Engine.decide(view(t, { now = 14.3 }), S).next, "command")
  t:swing(17.5, 3.3)
  eq(Engine.decide(view(t, { now = 17.6 }), S).main.id, "command")
  t:castSeal("command", 18)
  local rel = t:swing(20.8, 3.3)
  eq(rel.seal, "righteousness"); eq(rel.count, 3)
  eq(Engine.decide(view(t, { now = 21 }), S).main.id, "attack")
end)

test("even pattern: back on the main seal, the reason says the stacks are about to be released", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t.stored, t.stacks, t.stacksExpire = "righteousness", 3, 15
  local out = Engine.decide(view(t, { now = 1 }), { pattern = "even" })
  eq(out.main.id, "attack")
  eq(out.main.why, "Your next swing releases the stacks.")
end)

test("a miss reported after the swing is undone", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3)
  eq(t.stacks, 2)
  t:swing(7.6, 3.3); eq(t.stacks, 3)
  eq(t:swingMissed(8.0), true); eq(t.stacks, 2)
  eq(Engine.decide(view(t, { now = 8.1 }), {}).main.id, "attack")
  eq(t:swingMissed(8.2), false, "second undo")
end)

test("a missed release keeps the stacks", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  t:castSeal("righteousness", 8)
  t:swing(10.9, 3.3); t:swingMissed(11.3)
  eq(t.stored, "command"); eq(t.stacks, 3)
  eq(Engine.decide(view(t, { now = 11.4 }), {}).main.id, "attack")
end)

test("stacks and seal expire", function()
  local t = Tracker.new()
  t:castSeal("command", 0); t:swing(1, 3.3)
  eq(t:snapshot(15.9).stacks, 1)
  eq(t:snapshot(16.1).stacks, 0)
  eq(t:snapshot(29).seal, "command")
  eq(t:snapshot(30.1).seal, nil)
  eq(Engine.decide(view(t, { now = 30.2 }), {}).main.id, "command")
end)

test("seal about to run out is refreshed", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  eq(Engine.decide(view(t, { now = 28.5 }), {}).main.id, "command")
  eq(Engine.decide(view(t, { now = 20 }), {}).main.id, "attack")
end)

test("big pull: consecration kept at low mana, dropped when nearly empty", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local r = { consecration = true }
  eq(Engine.decide(view(t, { now = 1, manaLevel = 2, enemies = 3, ready = r }), {}).side[1], "consecration")
  eq(#Engine.decide(view(t, { now = 1, manaLevel = 1, enemies = 5, ready = r }), {}).side, 0)
  eq(#Engine.decide(view(t, { now = 1, manaLevel = 2, enemies = 1, ready = r }), { consecration = "always" }).side, 0)
end)

test("low mana: no swap, no consecration", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  local d = Engine.decide(view(t, { now = 7.7, manaLevel = 2, enemies = 2, ready = { consecration = true } }), { consecration = "always" })
  eq(d.main.id, "attack"); eq(#d.side, 0)
  t:castSeal("righteousness", 8)
  eq(Engine.decide(view(t, { now = 8.1, manaLevel = 2 }), {}).main.id, "attack", "stored stacks are released first")
  t:swing(10.9, 3.3)
  eq(Engine.decide(view(t, { now = 11, manaLevel = 2 }), {}).main.id, "command")
end)

test("nearly empty: seal of wisdom, then back", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  eq(Engine.decide(view(t, { now = 1, manaLevel = 1 }), {}).main.id, "wisdom")
  t:castSeal("wisdom", 1.5)
  local d = Engine.decide(view(t, { now = 2, manaLevel = 1 }), {})
  eq(d.main.id, "attack"); eq(d.main.why, "Recovering mana.")
  eq(Engine.decide(view(t, { now = 3, manaLevel = 2 }), {}).main.id, "attack")
  eq(Engine.decide(view(t, { now = 4, manaLevel = 3 }), {}).main.id, "command")
  eq(Engine.decide(view(t, { now = 1, manaLevel = 1 }), { recover = "blessing" }).marks.blessingOfWisdom, true)
end)

test("low-mana help can be turned off", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local d = Engine.decide(view(t, { now = 1, manaLevel = 1 }), { recover = "off" })
  eq(d.main.id ~= "wisdom", true)
  eq(d.marks.blessingOfWisdom, nil)
end)

test("no Seal of Wisdom learned: blessing reminder when nearly empty", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local d = Engine.decide(view(t, { now = 1, manaLevel = 1, known = { command = true, righteousness = true } }), {})
  eq(d.main.id, "attack"); eq(d.marks.blessingOfWisdom, true)
end)

test("cannot afford the seal: keep attacking", function()
  local t = Tracker.new()
  local d = Engine.decide(view(t, { now = 0, afford = { command = false } }), {})
  eq(d.main.id, "attack"); eq(d.broke, true)
end)

test("unknown seal does not produce a no-seal call", function()
  local t = Tracker.new()
  local v = t:snapshot(0)
  v.combat, v.target, v.known = true, true, ALL
  local d = Engine.decide(v, {})
  eq(d.main.id, "attack")
  eq(d.marks.sealUncertain, true)
  t:sync({ seal = false }, 0)
  v = t:snapshot(0)
  v.combat, v.target, v.known = true, true, ALL
  eq(Engine.decide(v, {}).main.id, "command")
  t:castSeal("righteousness", 1)
  eq(t:snapshot(1).sealKnown, true)
  v = view(t, { now = 2, sealUncertain = true, stored = "righteousness", stacks = 3 })
  d = Engine.decide(v, { pattern = "even" })
  eq(d.main.id, "attack")
  eq(d.next, nil)
  eq(d.marks.sealUncertain, true)
end)

test("group and disputed stack counts are labelled as estimates", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local v = view(t, { now = 1, inGroup = true })
  eq(Engine.decide(v, {}).marks.stackUncertain, true)
  eq(Engine.decide(v, { weave = false }).marks.stackUncertain, nil)
  v.inGroup, v.stackUncertain = false, true
  eq(Engine.decide(v, {}).marks.stackUncertain, true)
end)

test("a seal the player picked on purpose is left alone", function()
  local t = Tracker.new()
  t:castSeal("justice", 0)
  eq(Engine.decide(view(t, { now = 1 }), {}).main.id, "attack")
end)

test("without Seal of Command: one seal, no weave", function()
  local t = Tracker.new()
  local known = { righteousness = true }
  eq(Engine.decide(view(t, { now = 0, known = known }), {}).main.id, "righteousness")
  t:castSeal("righteousness", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  eq(Engine.decide(view(t, { now = 8, known = known }), {}).main.id, "attack")
end)

test("consecration and hammer of justice cues", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local r = { consecration = true, hoj = true }
  eq(#Engine.decide(view(t, { now = 1, enemies = 1, ready = r, judgementRemains = 6 }), {}).side, 0)
  eq(Engine.decide(view(t, { now = 1, enemies = 3, ready = r, judgementRemains = 6 }), {}).side[1], "consecration")
  eq(Engine.decide(view(t, { now = 1, enemies = 1, ready = r, judgementRemains = 6 }), { consecration = "always" }).side[1], "consecration")
  eq(#Engine.decide(view(t, { now = 1, enemies = 5, ready = r, judgementRemains = 6 }), { consecration = "never" }).side, 0)
  eq(Engine.decide(view(t, { now = 1, ready = r, judgementRemains = 2 }), {}).side[1], "hoj")
  eq(#Engine.decide(view(t, { now = 1, ready = r, judgementRemains = 2 }), { hojCue = false }).side, 0)
  eq(Engine.decide(view(t, { now = 1, ready = r, judgementRemains = 2, inGroup = true }), {}).side[1], "hoj", "in a group too")
  eq(Engine.decide(view(t, { now = 1, ready = r, judgementRemains = 2 }), { stun = "always" }).side[1], "hoj", "an old stun setting is ignored")
end)

test("hammer of wrath mark only when the game says it can be cast", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local known = { command = true, righteousness = true, how = true }
  local function side(extra, s)
    extra.now, extra.known, extra.judgementRemains = 1, known, 6
    return Engine.decide(view(t, extra), s or {}).side
  end
  eq(side({ usable = { how = true }, ready = { how = true } })[1], "how", "low target: marked")
  eq(#side({ usable = { how = false }, ready = { how = true } }), 0, "healthy target: no mark")
  eq(#side({ usable = { how = nil }, ready = { how = true } }), 0, "hidden: no mark")
  eq(#side({ usable = { how = true }, ready = { how = false } }), 0, "on cooldown: no mark")
  eq(#side({ usable = { how = true }, ready = { how = true } }, { howCue = false }), 0, "turned off")
  eq(#side({ usable = { how = true }, ready = { how = true }, afford = { how = false } }), 0, "no mana")
end)

test("exorcism mark only when the game says it can be cast", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local known = { command = true, righteousness = true, exorcism = true }
  local function side(extra, s)
    extra.now, extra.known, extra.judgementRemains = 1, known, 6
    return Engine.decide(view(t, extra), s or {}).side
  end
  eq(side({ usable = { exorcism = true }, ready = { exorcism = true } })[1], "exorcism", "undead: marked")
  eq(#side({ usable = { exorcism = false }, ready = { exorcism = true } }), 0, "beast: no mark")
  eq(#side({ usable = { exorcism = true }, ready = { exorcism = false } }), 0, "on cooldown: no mark")
  eq(#side({ usable = { exorcism = true }, ready = { exorcism = true } }, { exorcismCue = false }), 0, "turned off")
end)

test("execute spells can replace the main call", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local known = { command = true, righteousness = true, how = true, exorcism = true }
  local base = { now = 1, known = known, usable = { how = true, exorcism = true }, ready = { how = true, exorcism = true } }
  local out = Engine.decide(view(t, base), { howPlacement = "main" })
  eq(out.main.id, "how")
  eq(#out.side, 1)
  eq(out.side[1], "exorcism")
  out = Engine.decide(view(t, base), { howPlacement = "side", exorcismPlacement = "main" })
  eq(out.main.id, "exorcism")
  eq(out.side[1], "how")
end)

test("execute spells need a target and a known ready cooldown", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  local known = { command = true, righteousness = true, how = true, exorcism = true }
  local v = view(t, { now = 2, known = known, usable = { how = true, exorcism = true }, ready = {} })
  local settings = { howPlacement = "main", exorcismPlacement = "main" }
  eq(Engine.decide(v, settings).main.id, "attack")
  v.ready.how, v.ready.exorcism = true, true
  v.target = false
  eq(Engine.decide(v, settings).main.id, "attack")
  v.target = true
  eq(Engine.decide(v, settings).main.id, "how")
end)

test("three-stack sound eligibility requires an available twist", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  local v = view(t, { now = 8 })
  eq(Engine.decide(v, {}).twistReady, true)
  eq(Engine.decide(v, { weave = false }).twistReady, false)
  eq(Engine.decide(v, { secondary = "none" }).twistReady, false)
  v.manaLevel = 2
  eq(Engine.decide(v, {}).twistReady, false)
  v.manaLevel, v.afford = 3, { righteousness = false }
  eq(Engine.decide(v, {}).twistReady, false)
end)

test("out of combat with no target: idle, drink mark when low", function()
  local t = Tracker.new()
  local d = Engine.decide({ known = ALL, manaLevel = 2, auraMissing = true }, {})
  eq(d.main.id, "idle"); eq(d.marks.drink, true); eq(d.marks.aura, true)
end)

test("cooldown tracking and correction", function()
  local t = Tracker.new()
  t:setCooldown("judgement", 8)
  t:castSpell("judgement", 10, true)
  eq(t:remains("judgement", 12), 6)
  eq(t:snapshot(10.1).gcdRemains, 0)
  t:correctCooldown("judgement", true, 12)
  eq(t:remains("judgement", 12), 0)
  t:castSpell("holy_strike", 20)
  eq(t:snapshot(20.5).gcdRemains, 1)
end)

test("out-of-combat sync adopts the real buffs", function()
  local t = Tracker.new()
  t:castSeal("command", 0); t:swing(1, 3.3)
  t:sync({ seal = false, stacks = 0 }, 5)
  local s = t:snapshot(5)
  eq(s.seal, nil); eq(s.stacks, 0)
  t:sync({ seal = "righteousness", sealExpires = 20, stacks = 2, stored = "righteousness" }, 6)
  s = t:snapshot(6)
  eq(s.seal, "righteousness"); eq(s.stacks, 2); eq(s.sealRemains, 14)
end)

test("mana level from affordability probes", function()
  local costs = { weave = 250, attack = 60 }
  local function P(list) local o = {} for c, a in pairs(list) do o[#o + 1] = { cost = c, affordable = a } end return o end
  eq(Mana.level(P({ [100] = true, [300] = true, [465] = true }), costs), 3)
  eq(Mana.level(P({ [100] = true, [300] = true, [465] = false }), costs), 2)
  eq(Mana.level(P({ [100] = true, [300] = false, [465] = false }), costs), 1)
  eq(Mana.level(P({ [100] = true, [300] = true, [465] = false }), costs, 1), 1, "hysteresis")
  eq(Mana.level(P({ [100] = true, [300] = true, [465] = true }), costs, 1), 3)
  eq(Mana.level({}, costs), 3)
end)

test("a spell too dear to cast doesn't make mana low while two weaves are affordable", function()
  local costs = { weave = 120, attack = 40 }
  local function P(list) local o = {} for c, a in pairs(list) do o[#o + 1] = { cost = c, affordable = a } end return o end
  eq(Mana.level(P({ [300] = true, [900] = false }), costs), 3)
  eq(Mana.level(P({ [200] = true, [900] = false }), costs), 2)
  eq(Mana.level(P({ [300] = true, [900] = false }), costs, 1), 3, "out of recovery")
end)

test("low mana on the main seal: the reason line says why there is no swap", function()
  local t = Tracker.new()
  t:castSeal("command", 0)
  t:swing(1, 3.3); t:swing(4.3, 3.3); t:swing(7.6, 3.3)
  local d = Engine.decide(view(t, { now = 8, manaLevel = 2 }), {})
  eq(d.main.id, "attack"); eq(d.main.why, "Mana is getting low. Staying on your main seal.")
  eq(d.main.late, nil)
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
