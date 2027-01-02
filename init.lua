-- adm-dummy-quest (adq) — Thin dummy quest plugin powered by pyro-adm (`adm`).
-- Zero dependency on ACM. Declares `dependencies: { adm: ">=0.1.0" }` in pyro-plugin.moon.
-- Delegates room loop (9-slot scheduler), ActionQueue, A* pathfinding, hotspots,
-- dialog runner, and rendering to `pyro-adm`; ADQ supplies only game data & presenter.

local function script_dir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local src = info and info.source or ""
  if src:sub(1, 1) == "@" then src = src:sub(2) end
  return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function prepend_package_path(dir)
  if not dir or dir == "" then return end
  local entry = dir .. "/?.lua;" .. dir .. "/?/init.lua;"
  if not package.path:find(entry, 1, true) then
    package.path = entry .. package.path
  end
end

local SELF_DIR = script_dir()
prepend_package_path(SELF_DIR)

local function load_adm(opts)
  if opts and type(opts.adm) == "table" and type(opts.adm.new) == "function" then
    return opts.adm
  end
  -- Probe sibling `adm` / `pyro-adm` plugin directories so ADM's internal
  -- `require("modules.*")` calls resolve inside Pyro's plugin loader.
  local candidates = {}
  local adm_dir = os.getenv("ADM_DIR")
  if adm_dir and adm_dir ~= "" then
    candidates[#candidates + 1] = adm_dir
  end
  for _, c in ipairs({
    SELF_DIR .. "/../adm",
    SELF_DIR .. "/../pyro-adm",
    SELF_DIR .. "/../../local/adm",
    SELF_DIR .. "/../../local/pyro-adm",
    SELF_DIR .. "/../../installed/adm",
    SELF_DIR .. "/../../installed/pyro-adm",
    SELF_DIR .. "/../../builtin/adm",
  }) do
    candidates[#candidates + 1] = c
  end
  for _, c in ipairs(candidates) do
    local probe = io.open(c .. "/init.lua", "r")
    if probe then
      probe:close()
      prepend_package_path(c)
      local ok, adm = pcall(dofile, c .. "/init.lua")
      if ok and type(adm) == "table" and type(adm.new) == "function" then
        return adm
      end
    end
  end
  local ok, adm = pcall(require, "adm")
  if ok and type(adm) == "table" and type(adm.new) == "function" then
    return adm
  end
  return nil, "pyro-adm ('adm' >= 0.1.0) plugin not found"
end

local room_def = require("game.room_01")
local scripts = require("game.script")
local presenter_mod = require("game.presenter")

local function build_actor_defs(room)
  local actors = {}
  for _, sp in ipairs(room.spawns or {}) do
    local def = {}
    for k, v in pairs(sp) do def[k] = v end
    actors[sp.id] = def
  end
  return actors
end

local M = { VERSION = "0.3.1", SELF_DIR = SELF_DIR }

--- Create a configured `pyro-adm` game instance loaded with ADQ data and presenter.
function M.new_game(opts)
  opts = opts or {}
  local adm, err = load_adm(opts)
  if not adm then
    error(err, 2)
  end

  local inst = adm.new({
    debug_output = opts.debug_output,
    debug_output_title = opts.debug_output_title or "Debug Output: adm-dummy-quest",
    show_debug = (opts.show_debug ~= false),
    dialog_auto_advance = false,
  })

  local presenter = opts.presenter or presenter_mod.new()
  inst:set_presenter(presenter)
  inst.presenter_draw = presenter.draw

  local ok, load_err = inst:load_data({
    base_dir = SELF_DIR,
    pack = {
      id = "adm-dummy-quest",
      title = "adm-dummy-quest",
      version = M.VERSION,
      width = room_def.width,
      height = room_def.height,
      player_id = "alex",
      start_room = room_def.id,
    },
    rooms = room_def,
    actors = build_actor_defs(room_def),
    scripts = scripts,
  })
  if not ok then
    error("ADQ failed to load data into ADM: " .. tostring(load_err), 2)
  end

  return inst
end

function M.launch(opts)
  opts = opts or {}
  local ok, inst_or_err = pcall(M.new_game, opts)
  if not ok then
    if pyro and pyro.debug_output and pyro.debug_output.open then
      pcall(pyro.debug_output.open, { title = "Debug Output: adm-dummy-quest" })
      pcall(pyro.debug_output.log, "error", "[adq] " .. tostring(inst_or_err))
    end
    return false, tostring(inst_or_err)
  end
  local inst = inst_or_err
  inst.dbg:info("[adq] launching via pyro-adm v" .. tostring(opts.adm and opts.adm.VERSION or "0.1.0"))
  return inst:run({
    title = "adm-dummy-quest",
    scale = opts.scale or 2,
    fps = 60,
    backend = opts.backend or "gpu",
  })
end

if pyro and type(pyro.command) == "function" then
  pyro.command("adq:play", function()
    M.launch()
  end, "ADQ: Play adm-dummy-quest")
end

return M
