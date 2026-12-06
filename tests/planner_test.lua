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

-------------------------------------------------------------------------
-- PlanPaths
-------------------------------------------------------------------------
local INF = math.huge
local function crate(id, favor, matID, qty, opts)
  opts = opts or {}
  return { id = id, short = "Crate " .. id, name = "Waylaid Crate: Crate " .. id,
    reqLevel = opts.reqLevel or 10, favor = favor, unconfirmed = false,
    bundles = opts.bundles or { { itemID = matID, name = "Mat " .. matID, qty = qty } } }
end
-- market: itemID -> levels ; live: itemID -> true ; bags: itemID -> count
local function plan(target, crates, market, opts)
  opts = opts or {}
  return ns.PlanPaths({
    target = target, level = opts.level or 60, crates = crates,
    levelsFor = function(id) return market[id], (opts.live or {})[id] == true end,
    owned = function(id) return (opts.bags or {})[id] or 0 end,
  })
end
local function pathFor(paths, crateID)
  for _, p in ipairs(paths) do if p.firstCrateID == crateID then return p end end
end

do -- single complete path
  local paths = plan(100, { crate(1, 20, 101, 10) },
    { [1] = {{price=600, qty=INF}}, [101] = {{price=462, qty=INF}} })
  local p = paths[1]
  check("single path complete", p.status == "complete" and #p.legs == 1)
  check("single path 5 crates", p.legs[1].crates == 5 and p.legs[1].cratesToBuy == 5)
  check("single path cost", p.cost == 5*600 + 50*462, "got " .. tostring(p.cost))
  check("single path favor 100", p.favor == 100)
  check("single path cheapest", p.cheapest == true)
end

do -- overshoot
  local p = plan(25, { crate(1, 20, 101, 10) },
    { [1] = {{price=1, qty=INF}}, [101] = {{price=1, qty=INF}} })[1]
  check("overshoot 2 crates, 40 favor", p.legs[1].crates == 2 and p.favor == 40)
end

do -- bags reduce buying
  local p = plan(100, { crate(1, 20, 101, 10) },
    { [1] = {{price=600, qty=INF}}, [101] = {{price=10, qty=INF}} },
    { bags = { [1] = 2, [101] = 15 } })[1]
  check("bags: buy 3 crates", p.legs[1].cratesToBuy == 3, "got " .. tostring(p.legs[1].cratesToBuy))
  check("bags: buy 35 material", p.legs[1].matToBuy == 35, "got " .. tostring(p.legs[1].matToBuy))
  check("bags: cost", p.cost == 3*600 + 35*10, "got " .. tostring(p.cost))
end

do -- cheapest bundle chosen
  local c = crate(1, 20, nil, nil, { bundles = {
    { itemID = 101, name = "Pricey", qty = 10 }, { itemID = 102, name = "Cheap", qty = 20 } } })
  local p = plan(20, { c }, { [1] = {{price=1, qty=INF}},
    [101] = {{price=5, qty=INF}}, [102] = {{price=1, qty=INF}} })[1]
  check("cheapest bundle chosen", p.legs[1].bundle.itemID == 102)
end

do -- level filter
  local paths = plan(20, { crate(1, 20, 101, 10, { reqLevel = 35 }), crate(2, 20, 102, 10) },
    { [1] = {{price=1, qty=INF}}, [101] = {{price=1, qty=INF}},
      [2] = {{price=1, qty=INF}}, [102] = {{price=1, qty=INF}} }, { level = 20 })
  check("level filter hides crate", #paths == 1 and paths[1].firstCrateID == 2)
end

do -- no price
  local paths = plan(20, { crate(1, 20, 101, 10), crate(2, 20, 102, 10) },
    { [2] = {{price=1, qty=INF}}, [102] = {{price=1, qty=INF}} })
  local np = pathFor(paths, 1)
  check("no price path listed", np and np.status == "noprice" and np.cost == nil)
  check("no price ranked last", paths[#paths] == np)
  check("no price never cheapest", not np.cheapest)
end

do -- second crate type when the first runs out
  local paths = plan(1900, { crate(1, 20, 101, 10), crate(2, 30, 102, 5) },
    { [1] = {{price=100, qty=30}}, [101] = {{price=10, qty=INF}},
      [2] = {{price=200, qty=INF}}, [102] = {{price=10, qty=INF}} })
  local p = pathFor(paths, 1)
  check("two legs", #p.legs == 2, "got " .. #p.legs)
  check("leg1 30 crates / 600", p.legs[1].crates == 30 and p.legs[1].favor == 600)
  check("leg2 crate 2, 44 crates", p.legs[2].crate.id == 2 and p.legs[2].crates == 44,
    "got " .. tostring(p.legs[2].crates))
  check("two-leg favor 1920", p.favor == 1920)
  check("two-leg complete", p.status == "complete")
  check("two-leg cost", p.cost == 30*100 + 300*10 + 44*200 + 220*10, "got " .. tostring(p.cost))
end

do -- incomplete: nothing can complete the target
  local paths = plan(1900, { crate(1, 20, 101, 10), crate(2, 30, 102, 5) },
    { [1] = {{price=1, qty=30}}, [101] = {{price=1, qty=INF}},
      [2] = {{price=1, qty=10}}, [102] = {{price=1, qty=INF}} })
  local a = pathFor(paths, 1)
  check("limited path incomplete", a.status == "incomplete")
  check("incomplete favor reached", a.favor == 600 + 300, "got " .. tostring(a.favor))
  check("incomplete never cheapest", not paths[1].cheapest and not paths[2].cheapest)
  check("incomplete shows shortfall", a.legs[1].cratesListed == 30 and a.legs[1].cratesWanted == 95,
    "got " .. tostring(a.legs[1].cratesListed) .. "/" .. tostring(a.legs[1].cratesWanted))
end

do -- first crate not listed at all ranks below complete paths, even when cheaper
  local paths = plan(100, { crate(1, 20, 101, 10), crate(3, 10, 103, 1) },
    { [1] = {}, [101] = {{price=1, qty=INF}},
      [3] = {{price=10000, qty=INF}}, [103] = {{price=10000, qty=INF}} })
  local a, c3 = pathFor(paths, 1), pathFor(paths, 3)
  check("unlisted first crate incomplete", a.status == "incomplete" and a.favor == 0 and a.cost == 0)
  check("complete ranked first", paths[1] == c3 and c3.status == "complete")
  check("expensive complete path is cheapest", c3.cheapest == true)
  check("unlisted path never cheapest", not a.cheapest)
end

do -- live flag
  local market = { [1] = {{price=1, qty=INF}}, [101] = {{price=1, qty=INF}} }
  local p1 = plan(20, { crate(1, 20, 101, 10) }, market, { live = { [1] = true } })[1]
  local p2 = plan(20, { crate(1, 20, 101, 10) }, market, { live = { [1] = true, [101] = true } })[1]
  check("not live when one item is an estimate", p1.live == false)
  check("live when all items are live", p2.live == true)
end

do -- real data smoke test: every usable crate gets a path
  local market = setmetatable({}, { __index = function() return {{price=100, qty=INF}} end })
  local paths = ns.PlanPaths({ target = 100, level = 60, levelsFor = function(id) return market[id], false end,
    owned = function() return 0 end })
  check("real data: 30 paths", #paths == 30, "got " .. #paths)
  check("real data: all complete", paths[30].status == "complete")
end

-- EstimateLevels (Auctionator lowest price + listed count -> one price level)
check("estimate: no price", ns.EstimateLevels(nil, 5) == nil)
local e1 = ns.EstimateLevels(100, 7)
check("estimate: price and count", #e1 == 1 and e1[1].price == 100 and e1[1].qty == 7)
check("estimate: unknown count", ns.EstimateLevels(100, nil)[1].qty == math.huge)
check("estimate: zero count", ns.EstimateLevels(100, 0)[1].qty == math.huge)

-------------------------------------------------------------------------
-- Review fixes
-------------------------------------------------------------------------
-- Item auctions (non-commodities) can only be bought whole
buy("whole lot when needing part of it", {{price=6,qty=5,lot=true}}, 2, 30, 5)
buy("lots then commodity level", {{price=5,qty=1,lot=true},{price=6,qty=5,lot=true}}, 3, 35, 6)

do -- levelsFor is asked once per item per plan
  local calls = 0
  local paths = ns.PlanPaths({ target = 1900, level = 60,
    levelsFor = function(id) calls = calls + 1; return {{price=100, qty=5}}, false end,
    owned = function() return 0 end })
  local unique = 0
  for _, c in ipairs(ns.CRATES) do unique = unique + 1 + #c.bundles end
  check("levelsFor memoized", calls <= unique, "calls " .. calls .. " > items " .. unique)
end

do -- a second leg that fills nothing is dropped
  local paths = plan(1900, { crate(1, 20, 101, 10), crate(2, 30, 102, 5) },
    { [1] = {{price=1, qty=30}}, [101] = {{price=1, qty=INF}},
      [2] = {}, [102] = {{price=1, qty=INF}} })
  local a = pathFor(paths, 1)
  check("empty second leg dropped", #a.legs == 1 and a.status == "incomplete", "legs " .. #a.legs)
end
