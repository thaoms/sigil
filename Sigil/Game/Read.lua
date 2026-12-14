-- Sigil/Game/ is everything that touches the game client; this file holds
-- the guards and the log the rest are built on. The game hides many values
-- from addons in combat ("secret values"): touching one raises an error, so every
-- read here goes through pcall and is checked before use. A failed read means
-- "unknown", never "false".
local _, ns = ...

local Game = { known = {}, cost = {}, keys = {}, probes = {}, refused = {}, stats = {} }
ns.Game = Game

local issecret = issecretvalue or function() return false end

-- Never compare a value before this check: comparing a secret is an error.
local function plain(v)
  if issecret(v) then return nil end
  return v
end

-- Reads one field of a table the game returned; nil if it can't be read.
local function field(t, k)
  if type(t) ~= "table" then return nil end
  local ok, v = pcall(function() return t[k] end)
  if ok then return plain(v) end
  return nil
end

local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
  return nil
end

-- The guards every other Game file reads the client through.
Game.plain, Game.field, Game.try, Game.issecret = plain, field, try, issecret

-- Fight details are only recorded with "Debug log" on in the options.
-- Errors and count mismatches are always recorded.
function Game.alwaysLogged(text)
  return (text:find("error", 1, true) or text:find("drift", 1, true)) ~= nil
end

function Game.log(fmt, ...)
  local db = SigilCharDB
  if not db then return end
  if not db.debug and not Game.alwaysLogged(fmt) then return end
  db.log = db.log or {}
  local ok, line = pcall(string.format, fmt, ...)
  db.log[#db.log + 1] = ("%.1f %s"):format(GetTime and GetTime() or 0, ok and line or fmt)
  if #db.log > 400 then table.remove(db.log, 1) end
end
