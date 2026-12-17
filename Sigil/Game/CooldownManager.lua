-- The game's Cooldown Manager. Its buttons carry one readable bit per
-- tracked buff: up or down. In live fights it agreed with Sigil's own count
-- in over 2,000 checks, so it is trusted for two corrections, each after two
-- readings in a row a quarter of a second apart. When it says a buff is gone
-- while Sigil still counts it, Sigil drops it. When it says stacks are up
-- while Sigil counts none, Sigil counts one copy of the active seal: the bit
-- can't say how many, and one is the least there can be.
local _, ns = ...
local Tracker = ns.Tracker
local Game = ns.Game
local plain, issecret = Game.plain, Game.issecret

local CDM_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local CDM_IDS = { [200341] = "echo", [200342] = "echo", [200339] = "seal", [200340] = "seal" }
Game.cdm = { polls = 0, found = {}, echoAgree = 0, echoDown = 0, echoUp = 0, sealAgree = 0, sealDown = 0, sealUp = 0 }

-- Returns { echo = true/false/nil, seal = true/false/nil }; nil means not shown.
function Game.readCooldownManager()
  local state = {}
  for _, name in ipairs(CDM_VIEWERS) do
    local viewer = _G[name]
    if viewer and viewer.GetChildren then
      pcall(function()
        local kids = { viewer:GetChildren() }
        for _, item in ipairs(kids) do
          local id = plain(rawget(item, "cooldownID"))
          local what = id and CDM_IDS[id]
          if what then
            local instance = rawget(item, "auraInstanceID")
            local up = issecret(instance) or instance ~= nil
            Game.cdm.found[id] = name
            if up then state[what] = true elseif state[what] == nil then state[what] = false end
          end
        end
      end)
    end
  end
  return state
end

function Game.watchCooldownManager(now)
  local c = Game.cdm
  if c.at and now - c.at < 0.25 then return end
  c.at = now
  local state = Game.readCooldownManager()
  c.polls = c.polls + 1
  if not Game.inCombat then return end
  local t = Game.tracker
  -- give the game a moment to light the button after a change
  local settled = not Game.swingAt or now - Game.swingAt > 0.8
  if state.echo ~= nil and settled then
    local mine = t.stacks > 0
    if mine == state.echo then c.echoAgree = c.echoAgree + 1
    elseif mine then c.echoDown = c.echoDown + 1
    else c.echoUp = c.echoUp + 1 end
    if mine ~= state.echo and c.lastEcho ~= state.echo then
      Game.log("cooldown manager: stacks shown %s, counted x%d", state.echo and "up" or "down", t.stacks)
    end
    c.lastEcho = state.echo
    -- stacks exist but Sigil counts none: at least one copy is stored
    if state.echo and not mine and t.seal and t.seal ~= "crusader" then
      c.echoUpRun = (c.echoUpRun or 0) + 1
      if c.echoUpRun >= 2 then
        t.stored, t.stacks, t.stacksExpire = t.seal, 1, now + Tracker.STACK_DURATION
        c.fixes = (c.fixes or 0) + 1
        c.echoUpRun = 0
        Game.log("cooldown manager drift: stacks exist, counted none; now %s x1", tostring(t.seal))
      end
    else
      c.echoUpRun = 0
    end
    if mine and not state.echo then
      c.echoDownRun = (c.echoDownRun or 0) + 1
      if c.echoDownRun >= 2 then
        Game.log("cooldown manager drift: stacks are gone, dropping counted x%d", t.stacks)
        t.stacks, t.stored, t.stacksExpire, t.undo = 0, nil, nil, nil
        c.fixes = (c.fixes or 0) + 1
        c.echoDownRun = 0
      end
    else
      c.echoDownRun = 0
    end
  end
  if state.seal ~= nil then
    local mine = t.seal ~= nil
    if mine == state.seal then c.sealAgree = c.sealAgree + 1
    elseif mine then c.sealDown = c.sealDown + 1
    else c.sealUp = c.sealUp + 1 end
    local fresh = t.sealExpires and (t.sealExpires - Tracker.SEAL_DURATION) > now - 0.8   -- just cast: button not lit yet
    if mine and not state.seal and not fresh then
      c.sealDownRun = (c.sealDownRun or 0) + 1
      if c.sealDownRun >= 2 then
        Game.log("cooldown manager drift: seal is gone, dropping counted %s", tostring(t.seal))
        t.seal, t.sealExpires = nil, nil
        c.fixes = (c.fixes or 0) + 1
        c.sealDownRun = 0
      end
    else
      c.sealDownRun = 0
    end
  end
end
