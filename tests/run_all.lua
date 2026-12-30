-- tests/run_all.lua — Headless luajit tests for adm-dummy-quest (adq)

local function script_dir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local src = info and info.source or ""
  if src:sub(1, 1) == "@" then src = src:sub(2) end
  return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local ROOT = script_dir() .. "/.."
package.path = ROOT .. "/?.lua;" .. ROOT .. "/?/init.lua;" .. package.path

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("  [PASS] " .. name)
  else
    failed = failed + 1
    print("  [FAIL] " .. name .. ": " .. tostring(err))
  end
end

local function assert_eq(a, b, msg)
  if a ~= b then error((msg or "assert_eq") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end

local pathfind = require("game.pathfind")
local adq = require("init")

print("=== adm-dummy-quest (adq) v0.1.0 tests ===")

test("pathfind: A* routes around central obstacle inside walk_area", function()
  local room = require("game.room_01")
  local path = pathfind.find_path(120, 256, 520, 256, room, 20)
  assert(#path >= 2, "path should have multiple waypoints")
  for _, wp in ipairs(path) do
    assert(not pathfind.point_in_rect(wp.x, wp.y, room.obstacles[1]), "waypoint must not pass through crate obstacle")
  end
end)

test("e2e: locked door -> A* walk -> talk guide (3 lines) -> look sign -> unlock door", function()
  local g = adq.new_game()
  local alex = g:player()
  assert(alex and g.actors.guide, "both actors spawned")

  -- 1) Locked door before meeting Guide
  assert_eq(g:on_click(560, 150, "USE"), "use:door")
  for _ = 1, 200 do g:update(0.05) end
  assert(g.dialog.active and g.dialog.current.text:find("Locked"), "door should be locked initially")
  g:advance_dialog()
  assert_eq(g.flags.room_cleared, nil)

  -- 2) Click empty floor across crate -> A* pathfind moves alex
  local sx = alex.x
  assert_eq(g:on_click(360, 310, "WALK"), "walk")
  assert(g.path and #g.path > 0, "A* path created")
  for _ = 1, 80 do g:update(0.05) end
  assert(alex.x ~= sx, "alex moved")

  -- 3) Talk to Guide (auto-approach -> 3 bubble lines -> met_guide=true)
  assert_eq(g:on_click(460, 250), "talk:guide")
  for _ = 1, 80 do g:update(0.05) end
  assert(g.dialog.active and g.dialog.current.speaker == "alex")
  g:advance_dialog()
  assert_eq(g.dialog.current.speaker, "guide")
  g:advance_dialog()
  assert_eq(g.dialog.current.speaker, "guide")
  g:advance_dialog()
  assert_eq(g.flags.met_guide, true)
  assert_eq(g.dialog.active, false)

  -- 4) Look at sign (cutscene style)
  assert_eq(g:on_click(220, 140), "look:sign")
  assert(g.dialog.active and g.dialog.current.style == "cutscene")
  g:advance_dialog()

  -- 5) Unlock door
  assert_eq(g:on_click(560, 150, "USE"), "use:door")
  for _ = 1, 100 do g:update(0.05) end
  assert(g.dialog.active and g.dialog.current.text:find("opened"))
  g:advance_dialog()
  assert_eq(g.flags.room_cleared, true)
end)

print(string.format("=== Result: %d passed, %d failed ===", passed, failed))
if failed > 0 then os.exit(1) end
