-- Run from repo root: luajit tests/planner_test.lua
local ns = {}
assert(loadfile("Parse.lua"))("WaylaidCratesMadeEasy", ns)
assert(loadfile("Data.lua"))("WaylaidCratesMadeEasy", ns)
assert(loadfile("Planner.lua"))("WaylaidCratesMadeEasy", ns)

local function check(name, ok, detail)
  print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail) and (" — " .. detail) or ""))
  if not ok then os.exit(1) end
end

local function buy(name, levels, need, wantCost, wantGot)
  local cost, got = ns.BuyFromLevels(levels, need)
  check(name, cost == wantCost and got == wantGot,
    "got " .. tostring(cost) .. ", " .. tostring(got))
end

-- BuyFromLevels
buy("buys up price levels", {{price=10,qty=3},{price=15,qty=5}}, 5, 60, 5)
buy("runs out of listings", {{price=10,qty=3}}, 5, 30, 3)
buy("unlimited level", {{price=7,qty=math.huge}}, 40, 280, 40)
buy("no listings", {}, 4, 0, 0)
buy("need zero", {{price=10,qty=3}}, 0, 0, 0)
