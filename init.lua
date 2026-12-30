-- adm-dummy-quest (adq) — Minimal dummy adventure game for pyro-adm.
-- Zero dependency on ACM. 1 room, 2 actors (4 static dir sprites each),
-- A* pathfinding around crate obstacle, hotspots (sign/door), talk/look/use actions.

local function script_dir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local src = info and info.source or ""
  if src:sub(1, 1) == "@" then src = src:sub(2) end
  return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local SELF_DIR = script_dir()
local pkg_entry = SELF_DIR .. "/?.lua;" .. SELF_DIR .. "/?/init.lua;"
if not package.path:find(pkg_entry, 1, true) then
  package.path = pkg_entry .. package.path
end

local pathfind = require("game.pathfind")
local room_def = require("game.room_01")
local scripts = require("game.script")
local presenter_mod = require("game.presenter")

local VERBS = { "WALK", "TALK", "LOOK", "USE" }
local VERB_BAR_H = 26

local M = { VERSION = "0.1.0", SELF_DIR = SELF_DIR }

local function dir_from_delta(dx, dy, fallback)
  if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then return fallback or "DOWN" end
  if math.abs(dx) >= math.abs(dy) then
    return dx < 0 and "L" or "R"
  end
  return dy < 0 and "UP" or "DOWN"
end

local function depth_scale(y, sc)
  if not sc then return 1.0 end
  local t = (y - sc.y_far) / math.max(1, sc.y_near - sc.y_far)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  return sc.s_far + (sc.s_near - sc.s_far) * t
end

local function verb_at(x, y)
  if y < 0 or y >= VERB_BAR_H then return nil end
  local bw = 64
  for i, v in ipairs(VERBS) do
    local bx = 6 + (i - 1) * (bw + 4)
    if x >= bx and x < bx + bw then return v end
  end
  return nil
end

local function point_in_rect(px, py, r)
  return px >= r.x and px < r.x + r.w and py >= r.y and py < r.y + r.h
end

function M.new_game(opts)
  opts = opts or {}
  local room = room_def
  local presenter = opts.presenter or presenter_mod.new()
  local game = {
    room = room,
    scripts = scripts,
    presenter = presenter,
    flags = {},
    actors = {},
    player_id = "alex",
    verb = "WALK",
    path = nil,          -- current A* waypoint queue for player
    pending_action = nil,-- { script_id, face_id } run on arrival
    dialog = { active = false, steps = nil, index = 0, current = nil },
    show_debug = true,
    sprite_cache = {},
    last_click = nil,
  }

  for _, sp in ipairs(room.spawns) do
    game.actors[sp.id] = {
      id = sp.id,
      name = sp.name,
      x = sp.x,
      y = sp.y,
      dir = sp.dir or "DOWN",
      state = "idle",
      speed = sp.speed or 120,
      reach = sp.reach or 60,
      w = sp.w or 32,
      h = sp.h or 56,
      sprites = sp.sprites,
      talk_script = sp.talk_script,
      look_script = sp.look_script,
    }
  end

  function game:player()
    return self.actors[self.player_id]
  end

  function game:start_dialog(script_id)
    local steps = self.scripts[script_id]
    if not steps then return false end
    self.dialog.active = true
    self.dialog.steps = steps
    self.dialog.index = 0
    return self:advance_dialog()
  end

  function game:stop_dialog()
    if self.dialog.current and self.dialog.current.speaker then
      local sp = self.actors[self.dialog.current.speaker]
      if sp then sp.state = "idle" end
    end
    self.dialog.active = false
    self.dialog.steps = nil
    self.dialog.index = 0
    self.dialog.current = nil
    if self.presenter.clear_say then self.presenter.clear_say({}) end
  end

  function game:advance_dialog()
    if not self.dialog.active then return false end
    if self.dialog.current and self.dialog.current.speaker then
      local prev = self.actors[self.dialog.current.speaker]
      if prev then prev.state = "idle" end
    end
    while true do
      self.dialog.index = self.dialog.index + 1
      local step = self.dialog.steps[self.dialog.index]
      if not step then
        self:stop_dialog()
        return false
      end
      if step.require_flag then
        if self.flags[step.require_flag] ~= (step.expected ~= nil and step.expected or true) then
          local spk = step.else_speaker or self.player_id
          local a = self.actors[spk]
          self.dialog.current = { speaker = spk, text = step.else_text or "Can't do that." }
          if a then a.state = "talk" end
          if self.presenter.say then
            self.presenter.say({
              speaker = spk,
              speaker_name = a and a.name or spk,
              text = self.dialog.current.text,
              style = step.style or "bubble",
              speaker_pos = a and { x = a.x, y = a.y } or nil,
            })
          end
          self.dialog.index = #self.dialog.steps
          return true
        end
      elseif step.set_flag then
        self.flags[step.set_flag] = (step.value == nil) and true or step.value
      elseif step.text then
        local spk = step.speaker or self.player_id
        local a = self.actors[spk]
        self.dialog.current = { speaker = spk, text = step.text, style = step.style }
        if a then a.state = "talk" end
        if self.presenter.say then
          self.presenter.say({
            speaker = spk,
            speaker_name = a and a.name or spk,
            text = step.text,
            style = step.style or "bubble",
            speaker_pos = a and { x = a.x, y = a.y } or nil,
          })
        end
        return true
      end
    end
  end

  function game:pick(px, py)
    -- Actors (front-most)
    local best, best_y = nil, -math.huge
    for _, a in pairs(self.actors) do
      if a.id ~= self.player_id then
        local s = depth_scale(a.y, self.room.scale)
        local w, h = a.w * s, a.h * s
        if point_in_rect(px, py, { x = a.x - w / 2, y = a.y - h, w = w, h = h }) and a.y > best_y then
          best, best_y = a, a.y
        end
      end
    end
    if best then return { kind = "actor", id = best.id, target = best } end
    -- Hotspots
    for i = #self.room.hotspots, 1, -1 do
      local hs = self.room.hotspots[i]
      if point_in_rect(px, py, hs.rect) then
        return { kind = "hotspot", id = hs.id, target = hs }
      end
    end
    return { kind = "floor" }
  end

  function game:on_click(x, y, verb_override)
    self.last_click = { x = x, y = y }
    if self.dialog.active then
      self:advance_dialog()
      return "dialog_advance"
    end
    local bv = verb_at(x, y)
    if bv then
      self.verb = bv
      return "verb:" .. bv
    end

    local pl = self:player()
    local hit = self:pick(x, y)
    local v = verb_override or self.verb
    if not verb_override and v == "WALK" then
      if hit.kind == "actor" then v = "TALK"
      elseif hit.kind == "hotspot" then v = (hit.target.default_verb or "LOOK"):upper() end
    end

    if hit.kind == "floor" then
      self.path = pathfind.find_path(pl.x, pl.y, x, y, self.room, 20)
      self.pending_action = nil
      return "walk"
    elseif hit.kind == "actor" then
      local t = hit.target
      local script_id = (v == "LOOK") and (t.look_script or "look_" .. t.id) or (t.talk_script or "talk_" .. t.id)
      local dist = math.sqrt((t.x - pl.x)^2 + (t.y - pl.y)^2)
      if v == "TALK" and dist > pl.reach then
        local stand_x = t.x + (pl.x < t.x and -pl.reach * 0.7 or pl.reach * 0.7)
        self.path = pathfind.find_path(pl.x, pl.y, stand_x, t.y, self.room, 20)
        self.pending_action = { script_id = script_id, face_id = t.id }
      else
        self.path = nil
        pl.dir = dir_from_delta(t.x - pl.x, t.y - pl.y, pl.dir)
        self:start_dialog(script_id)
      end
      return v:lower() .. ":" .. t.id
    elseif hit.kind == "hotspot" then
      local hs = hit.target
      local script_id = (v == "USE") and (hs.use_script or "use_" .. hs.id) or (hs.look_script or "look_" .. hs.id)
      if v == "USE" and hs.walk_to then
        self.path = pathfind.find_path(pl.x, pl.y, hs.walk_to[1], hs.walk_to[2], self.room, 20)
        self.pending_action = { script_id = script_id }
      else
        self.path = nil
        self:start_dialog(script_id)
      end
      return v:lower() .. ":" .. hs.id
    end
    return "none"
  end

  function game:update(raw_dt)
    local dt = math.min(0.05, math.max(0, tonumber(raw_dt) or 0))
    local pl = self:player()
    if self.path and #self.path > 0 then
      local wp = self.path[1]
      local dx, dy = wp.x - pl.x, wp.y - pl.y
      local dist = math.sqrt(dx * dx + dy * dy)
      local step = pl.speed * dt
      pl.state = "walk"
      pl.dir = dir_from_delta(dx, dy, pl.dir)
      if dist <= step or dist <= 2 then
        pl.x, pl.y = wp.x, wp.y
        table.remove(self.path, 1)
        if #self.path == 0 then
          self.path = nil
          pl.state = "idle"
          if self.pending_action then
            local act = self.pending_action
            self.pending_action = nil
            if act.face_id and self.actors[act.face_id] then
              local t = self.actors[act.face_id]
              pl.dir = dir_from_delta(t.x - pl.x, t.y - pl.y, pl.dir)
            end
            self:start_dialog(act.script_id)
          end
        end
      else
        pl.x = pl.x + (dx / dist) * step
        pl.y = pl.y + (dy / dist) * step
      end
    end
  end

  local function load_img(rel)
    if not rel or not (pyro and pyro.game and pyro.game.load_sprite) then return nil end
    local c = game.sprite_cache[rel]
    if c ~= nil then return c or nil end
    local ok, sp = pcall(pyro.game.load_sprite, SELF_DIR .. "/" .. rel)
    if ok and sp then
      game.sprite_cache[rel] = sp
      return sp
    end
    game.sprite_cache[rel] = false
    return nil
  end

  function game:render()
    if not (pyro and pyro.game) then return end
    local g = pyro.game
    local W, H = self.room.width, self.room.height
    g.clear("#181C2B")

    local bg = load_img(self.room.bg)
    if bg then g.sprite(bg, 0, 0) end

    if self.show_debug then
      for _, ob in ipairs(self.room.obstacles or {}) do
        g.rect(ob.x, ob.y, ob.w, ob.h, "#E76F51")
      end
      for _, hs in ipairs(self.room.hotspots) do
        local r = hs.rect
        local col = (hs.kind == "door") and "#4EA8DE" or "#52B788"
        g.rect(r.x, r.y, r.w, r.h, col)
        g.text(r.x + 4, r.y - 12, hs.label, col, { scale = 1 })
      end
      if self.path then
        local px, py = self:player().x, self:player().y
        for _, wp in ipairs(self.path) do
          g.line(math.floor(px), math.floor(py), math.floor(wp.x), math.floor(wp.y), "#FFD166")
          px, py = wp.x, wp.y
        end
      end
    end

    -- Depth-sorted actors with 4-direction static sprites
    local list = {}
    for _, a in pairs(self.actors) do list[#list + 1] = a end
    table.sort(list, function(a, b) return a.y < b.y end)
    for _, a in ipairs(list) do
      local s = depth_scale(a.y, self.room.scale)
      local w, h = a.w * s, a.h * s
      local rel = a.sprites and (a.sprites[a.dir] or a.sprites.DOWN)
      local sp = load_img(rel)
      if sp then
        g.sprite(sp, math.floor(a.x - w / 2), math.floor(a.y - h), { sx = s, sy = s })
      else
        g.fill(math.floor(a.x - w / 2), math.floor(a.y - h), math.floor(w), math.floor(h), "#3A86FF")
      end
      g.text(math.floor(a.x - 24), math.floor(a.y - h - 12), a.name .. "[" .. a.dir .. "]", "#FFFFFF", { scale = 1 })
    end

    -- Verb bar HUD
    g.fill(0, 0, W, VERB_BAR_H, "#0F111A")
    local bw = 64
    for i, v in ipairs(VERBS) do
      local bx = 6 + (i - 1) * (bw + 4)
      g.fill(bx, 4, bw, 18, (self.verb == v) and "#3A86FF" or "#262B3D")
      g.text(bx + 10, 8, v, "#FFFFFF", { scale = 1 })
    end
    local status = self.room.title .. (self.flags.room_cleared and " [CLEAR]" or "")
    g.text(292, 8, status, "#A8DADC", { scale = 1 })

    if self.presenter.draw then
      self.presenter.draw(g, W, H)
    end
  end

  return game
end

function M.launch(opts)
  opts = opts or {}
  local game = M.new_game(opts)
  if pyro and pyro.debug_output and pyro.debug_output.open then
    pcall(pyro.debug_output.open, { title = "Debug Output: adm-dummy-quest" })
    pcall(pyro.debug_output.log, "info", "[adq] started room_01 (640x360 x2)")
  end
  if not (pyro and pyro.game and pyro.game.start) then
    return false, "pyro.game API unavailable"
  end
  return pyro.game.start({
    title = "adm-dummy-quest",
    w = game.room.width,
    h = game.room.height,
    scale = opts.scale or 2,
    fps = 60,
    backend = opts.backend or "gpu",
    on_frame = function(dt)
      game:update(dt)
      game:render()
    end,
    on_mouse = function(x, y, btn, pressed)
      if not pressed then return end
      game:on_click(x, y, btn == "right" and "USE" or nil)
    end,
    on_key = function(key, _mods, pressed)
      if not pressed then return end
      local k = tostring(key or ""):lower()
      if k == "1" then game.verb = "WALK"
      elseif k == "2" then game.verb = "TALK"
      elseif k == "3" then game.verb = "LOOK"
      elseif k == "4" then game.verb = "USE"
      elseif k == "space" or k == "enter" or k == "return" then game:advance_dialog()
      elseif k == "f1" then game.show_debug = not game.show_debug end
    end,
  })
end

if pyro and type(pyro.command) == "function" then
  pyro.command("adq:play", function()
    M.launch()
  end, "ADQ: Play adm-dummy-quest")
end

return M
