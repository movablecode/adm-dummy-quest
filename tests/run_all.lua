-- tests/run_all.lua — Headless luajit tests verifying ADQ runs through pyro-adm (`adm`)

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

local adq = require("init")

print("=== adm-dummy-quest (adq) v0.3.0 tests (via pyro-adm 8-dir) ===")

test("manifest declares adm >= 0.2.0 dependency and standalone menu entry", function()
  local f = assert(io.open(ROOT .. "/pyro-plugin.moon", "r"))
  local src = f:read("*a")
  f:close()
  assert(src:find('adm:%s*">=0%.2%.0"'), "pyro-plugin.moon must declare adm >= 0.2.0 dependency")
  assert(src:find("standalone:%s*true"), "pyro-plugin.moon must keep standalone: true for Tools > Plugins menu")
end)

test("adm integration: A* walk routes around crate via ActionQueue", function()
  local inst = adq.new_game()
  assert(inst.loop and inst.room and inst.dialog, "ADQ must return an ADM instance")
  local alex = inst:player()
  assert(alex and inst.actors.guide, "both actors spawned by ADM")
  assert(#inst.room.obstacles == 1, "ADM room preserves crate obstacle")

  -- Queue click through ADM input slot -> ActionQueue -> walk action with A* waypoints
  inst:on_mouse(520, 256, "left", true)
  inst:update(0.05, false)
  local act = alex.queue.active and alex.queue.active[1]
  assert(act and act.kind == "walk", "expected active walk action on ActionQueue")
  assert(act.waypoints and #act.waypoints >= 2, "expected A* waypoints")
  for _, wp in ipairs(act.waypoints) do
    local ob = inst.room.obstacles[1]
    local inside = wp.x >= ob.x and wp.x <= ob.x + ob.w and wp.y >= ob.y and wp.y <= ob.y + ob.h
    assert(not inside, "A* waypoint must not pass through crate obstacle")
  end
end)

test("e2e via ADM 9-slot loop & opts presenter: locked door -> walk -> talk -> look -> unlock", function()
  local said, cleared = {}, 0
  local presenter = {
    contract = "opts",
    say = function(opts) said[#said + 1] = opts end,
    clear_say = function() cleared = cleared + 1 end,
  }
  local inst = adq.new_game({ presenter = presenter })
  local alex = inst:player()

  -- 8-direction static sprites resolve through ADM actor FSM (5 canonical + 3 flip)
  local _, m_fl, fx_fl = alex:resolve_motion("idle", "front_left")
  local _, m_fr, fx_fr = alex:resolve_motion("idle", "front_right")
  local _, m_l, fx_l   = alex:resolve_motion("idle", "left")
  local _, m_r, fx_r   = alex:resolve_motion("idle", "right")
  local _, m_bl, fx_bl = alex:resolve_motion("idle", "back_left")
  local _, m_br, fx_br = alex:resolve_motion("idle", "back_right")
  local _, m_f, fx_f   = alex:resolve_motion("idle", "front")
  local _, m_b, fx_b   = alex:resolve_motion("idle", "back")

  assert(m_f.path and m_f.path:find("alex_down.png") and not fx_f, "alex front sprite")
  assert(m_fl.path and m_fl.path:find("alex_down.png") and not fx_fl, "alex front_left fallback sprite")
  assert(m_fr.path and m_fr.path:find("alex_down.png") and fx_fr, "alex front_right flips front_left")
  assert(m_l.path and m_l.path:find("alex_l.png") and not fx_l, "alex left sprite")
  assert(m_r.path and m_r.path:find("alex_l.png") and fx_r, "alex right flips left")
  assert(m_b.path and m_b.path:find("alex_up.png") and not fx_b, "alex back sprite")
  assert(m_bl.path and m_bl.path:find("alex_up.png") and not fx_bl, "alex back_left fallback sprite")
  assert(m_br.path and m_br.path:find("alex_up.png") and fx_br, "alex back_right flips back_left")

  -- Legacy 4-direction aliases map cleanly to 8-dir equivalents
  local _, m_leg_r, fx_leg_r = alex:resolve_motion("idle", "R")
  local _, m_leg_l, fx_leg_l = alex:resolve_motion("idle", "L")
  local _, m_leg_u, fx_leg_u = alex:resolve_motion("idle", "UP")
  local _, m_leg_d, fx_leg_d = alex:resolve_motion("idle", "DOWN")
  assert(m_leg_r.path and m_leg_r.path:find("alex_l.png") and fx_leg_r, "legacy R maps to right (flip left)")
  assert(m_leg_l.path and m_leg_l.path:find("alex_l.png") and not fx_leg_l, "legacy L maps to left")
  assert(m_leg_u.path and m_leg_u.path:find("alex_up.png") and not fx_leg_u, "legacy UP maps to back")
  assert(m_leg_d.path and m_leg_d.path:find("alex_down.png") and not fx_leg_d, "legacy DOWN maps to front")

  -- 1) Locked door before meeting Guide (via ADM input slot + ActionQueue)
  inst:on_mouse(560, 150, "right", true)
  for _ = 1, 200 do inst:update(0.05, false) end
  assert(inst.dialog.active and said[#said].text:find("Locked"), "door should be locked initially")
  inst.dialog:advance()
  assert_eq(inst.flags.room_cleared, nil)
  assert(cleared >= 1, "clear_say called")

  -- 2) Talk to Guide (auto-approach -> 3 bubble lines -> met_guide=true)
  local before = #said
  inst:on_mouse(460, 250, "left", true)
  for _ = 1, 100 do inst:update(0.05, false) end
  assert(inst.dialog.active and said[#said].speaker == "alex" and #said == before + 1)
  inst.dialog:advance()
  assert_eq(said[#said].speaker, "guide")
  inst.dialog:advance()
  assert_eq(said[#said].speaker, "guide")
  inst.dialog:advance()
  assert_eq(inst.flags.met_guide, true)
  assert_eq(inst.dialog.active, false)

  -- 3) Look at sign (cutscene style)
  inst:on_mouse(220, 140, "left", true)
  inst:update(0.05, false)
  assert(inst.dialog.active and said[#said].style == "cutscene")
  inst.dialog:advance()

  -- 4) Unlock door
  inst:on_mouse(560, 150, "right", true)
  for _ = 1, 120 do inst:update(0.05, false) end
  assert(inst.dialog.active and said[#said].text:find("opened"))
  inst.dialog:advance()
  assert_eq(inst.flags.room_cleared, true)
end)

print(string.format("=== Result: %d passed, %d failed ===", passed, failed))
if failed > 0 then os.exit(1) end
