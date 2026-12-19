-- lua omarchy-bindings.lua <omarchy default/hypr/*.lua>...
-- Prints what Omarchy's own config sets up, read by executing it:
--   bind<TAB>chord<TAB>description     every o.bind / o.bind_toggle
--   config<TAB>section.key<TAB>value   every scalar passed to hl.config
-- Executed, not grepped: workspaces, group windows and bar panels are bound in
-- loops with built-up chord strings.
--
-- `o` and `hl` are stand-ins that accept any use. Each file runs in a sandbox
-- (fetched upstream code): it sees the stand-ins and pure Lua builtins only, and
-- os/io/require are stand-ins too, so it cannot touch files or run commands.
-- Bindings made inside event
-- callbacks (the transient keys of the screenshot region picker) never run,
-- which is right: they are not global bindings.
local function any()
  return setmetatable({}, {
    __index = function() return any() end,
    __call = function() return any() end,
    __concat = function(a, b) return tostring(a) .. tostring(b) end,
    __tostring = function() return "" end,
  })
end

local function bind(chord, desc)
  if type(chord) == "string" then io.write("bind\t", chord, "\t", tostring(desc or ""), "\n") end
  return any()
end

local function config(t, prefix)
  for k, v in pairs(type(t) == "table" and t or {}) do
    local path = prefix and (prefix .. "." .. tostring(k)) or tostring(k)
    local kind = type(v)
    if kind == "table" and getmetatable(v) == nil then config(v, path)
    elseif kind == "number" or kind == "boolean" or kind == "string" then
      io.write("config\t", path, "\t", tostring(v), "\n")
    end
  end
  return any()
end

local o, hl = any(), any()
rawset(o, "bind", bind)
rawset(o, "bind_toggle", bind)
rawset(o, "preinstalled_bindings_enabled", function() return true end)
rawset(o, "cmd_present", function() return true end)
rawset(hl, "config", config)
-- The keyboard module answers as a plain US (non-JIS) layout: input.lua
-- iterates over its strings, which would never end on a stand-in, and
-- key("SLASH") is the keysym itself, as it is on US.
local keyboard = setmetatable({ selected = function() return {} end,
                                key = function(keysym) return keysym end },
                              { __index = function() return function() return nil end end })
local function sandbox()
  local env = {
    o = o, hl = hl, os = any(), io = any(),
    require = function(name) return name == "default.hypr.keyboard" and keyboard or any() end,
    string = string, table = table, math = math, utf8 = utf8,
    pairs = pairs, ipairs = ipairs, next = next, select = select, type = type,
    tostring = tostring, tonumber = tonumber, pcall = pcall, error = error, assert = assert,
    setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset,
    unpack = table.unpack,
  }
  env._G = env
  return env
end

for _, f in ipairs(arg) do
  local chunk, err = loadfile(f, "t", sandbox())
  local ok = chunk ~= nil
  if ok then ok, err = pcall(chunk) end
  if not ok then io.stderr:write(f, ": ", tostring(err), "\n") end
end
