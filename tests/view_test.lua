-- Run from repo root: luajit tests/view_test.lua
local ns = {}
for _, f in ipairs({ "Parse.lua", "Data.lua", "Planner.lua", "View.lua" }) do
  assert(loadfile(f))("WaylaidCratesMadeEasy", ns)
end

local function check(name, ok, detail)
  print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail) and (" — " .. detail) or ""))
  if not ok then os.exit(1) end
end
-- Strip coin icons so money reads like "4s 62c" in assertions
local function plain(s)
  s = s or ""
  s = s:gsub(" |TInterface\\MoneyFrame\\UI%-GoldIcon[^|]*|t", "g")
  s = s:gsub(" |TInterface\\MoneyFrame\\UI%-SilverIcon[^|]*|t", "s")
  s = s:gsub(" |TInterface\\MoneyFrame\\UI%-CopperIcon[^|]*|t", "c")
  return s
end
local function find(lines, kind, pattern)
  for _, l in ipairs(lines) do
    if (not kind or l.kind == kind) and plain(l.left):find(pattern, 1, true) then return l end
  end
end

-- The first crate row carries the total; the last fill row carries Buy now
local function lastFillLine(lines)
  local last
  for _, l in ipairs(lines) do if l.kind == "detail" and plain(l.left):find("^fill:") then last = l end end
  return last
end
local function firstCrateLine(lines)
  for _, l in ipairs(lines) do if l.kind == "detail" then return l end end
end

local INF = math.huge
local crateA = { id = 1, short = "Journeyman Ingots", name = "Waylaid Crate: Journeyman Ingots", reqLevel = 10, favor = 20, unconfirmed = false,
  bundles = { { itemID = 101, name = "Silver Bar", qty = 10 } } }
local crateB = { id = 2, short = "Expert Fabrics", name = "Waylaid Crate: Expert Fabrics", reqLevel = 10, favor = 30, unconfirmed = false,
  bundles = { { itemID = 102, name = "Cured Heavy Hide", qty = 2 } } }
local crateArt = { id = 3, short = "Artisan Ingots", reqLevel = 10, favor = 40, unconfirmed = true,
  bundles = { { itemID = 103, name = "Thorium Bar", qty = 20 } } }

local function plan(target, crates, market, bags, live)
  return ns.PlanPaths({ target = target, level = 60, crates = crates,
    levelsFor = function(id) return market[id], (live or {})[id] == true end,
    owned = function(id) return (bags or {})[id] or 0 end })
end

do -- single leg, estimate
  local p = plan(100, { crateA }, { [1] = {{price=600, qty=INF}}, [101] = {{price=462, qty=INF}} })[1]
  local lines = ns.PathLines(p, 1, 100)
  check("title", lines[1].kind == "title" and plain(lines[1].left) == "1  Journeyman Ingots — 5 crates",
    plain(lines[1].left))
  check("title has no cost", lines[1].right == nil, tostring(lines[1].right))
  check("title has no button (Check live is in the top bar)", lines[1].button == nil)
  local total = firstCrateLine(lines)
  check("total on the crate row", plain(total.total) == "2g 61s 00c", plain(total.total))
  check("total cheapest flag", total.cheapest == true)
  check("crate subtotal stays", plain(total.right) == "30s 00c", plain(total.right))
  check("no Total cost row", find(lines, nil, "Total cost") == nil)
  check("crate line", find(lines, "detail", "5 crates @ 6s 00c") ~= nil)
  check("fill line", find(lines, "detail", "fill: 50 Silver Bar @ 4s 62c") ~= nil)
  check("no Favor summary row", find(lines, nil, "Favor ·") == nil)
  check("buy now on the fill row", lastFillLine(lines).button == "buynow")
  local btn
  for _, l in ipairs(lines) do if l.button == "checklive" then btn = l end end
  check("no per-path check live button", btn == nil)
end

do -- live, with bags
  local p = plan(100, { crateA }, { [1] = {{price=600, qty=INF}}, [101] = {{price=462, qty=INF}} },
    { [1] = 2, [101] = 15 }, { [1] = true, [101] = true })[1]
  local lines = ns.PathLines(p, 1, 100)
  check("bags crate line", find(lines, "detail", "5 crates (2 in bags) — buy 3 @ 6s 00c") ~= nil)
  check("bags fill line", find(lines, "detail", "fill: 50 Silver Bar (15 in bags) — buy 35 @ 4s 62c") ~= nil)
  check("bags total", plain(firstCrateLine(lines).total) == "1g 79s 70c", plain(firstCrateLine(lines).total))
  local btn
  for _, l in ipairs(lines) do if l.button == "checklive" then btn = l end end
  check("live path has no check live button", btn == nil)
end

do -- everything in bags
  local p = plan(20, { crateA }, { [1] = {{price=600, qty=INF}}, [101] = {{price=462, qty=INF}} },
    { [1] = 1, [101] = 10 })[1]
  local lines = ns.PathLines(p, 1, 20)
  check("crates all in bags", find(lines, "detail", "1 crate — all in bags") ~= nil)
  check("fill all in bags", find(lines, "detail", "fill: 10 Silver Bar — all in bags") ~= nil)
end

do -- two legs
  local p = plan(1900, { crateA, crateB }, { [1] = {{price=100, qty=30}}, [101] = {{price=10, qty=INF}},
    [2] = {{price=200, qty=INF}}, [102] = {{price=10, qty=INF}} })
  local path
  for _, x in ipairs(p) do if x.firstCrateID == 1 then path = x end end
  local lines = ns.PathLines(path, 2, 1900)
  check("two-leg title", plain(lines[1].left) == "2  Journeyman Ingots — 30 crates, then Expert Fabrics — 44 crates",
    plain(lines[1].left))
  check("then line", find(lines, "detail", "then, when Journeyman Ingots run out:") ~= nil)
end

do -- incomplete, with shortfall warning
  local p = plan(1900, { crateA }, { [1] = {{price=100, qty=30}}, [101] = {{price=10, qty=INF}} })[1]
  local lines = ns.PathLines(p, 1, 1900)
  check("reaches warning", find(lines, "warn", "reaches 600 of 1900 Favor — not enough listed") ~= nil)
  check("listed warning", find(lines, "warn", "only 30 of 95 Journeyman Ingots crates listed") ~= nil)
  check("incomplete not cheapest", lines[1].cheapest ~= true)
end

do -- no price
  local p = plan(100, { crateA }, {})[1]
  local lines = ns.PathLines(p, 4, 100)
  check("noprice title", plain(lines[1].left) == "4  Journeyman Ingots" and plain(lines[1].right) == "no estimate")
  check("noprice has no buy now", lines[1].button == nil)
  check("noprice has no total", lastFillLine(lines) == nil)
  local l = find(lines, "warn", "no estimate yet — use Check live")
  check("noprice hint line without button", l ~= nil and l.button == nil)
end

do -- unconfirmed favor
  local p = plan(100, { crateArt }, { [3] = {{price=1, qty=INF}}, [103] = {{price=1, qty=INF}} })[1]
  check("unconfirmed note", find(ns.PathLines(p, 1, 100), "note", "(Favor value unconfirmed)") ~= nil)
end

do -- item IDs a path needs for a live check
  local p = plan(100, { crateA }, {})[1]
  local ids = ns.PathItemIDs(p)
  table.sort(ids)
  check("noprice path ids include all bundles", #ids == 2 and ids[1] == 1 and ids[2] == 101)
end

do -- names to search for "Buy now": only what still needs buying
  local p = plan(100, { crateA }, { [1] = {{price=600, qty=INF}}, [101] = {{price=462, qty=INF}} },
    { [1] = 5 })[1]
  local names = ns.PathBuyNames(p)
  check("buy names skip crates fully in bags", #names == 1 and names[1] == "Silver Bar",
    table.concat(names, ", "))
  local p2 = plan(1900, { crateA, crateB }, { [1] = {{price=100, qty=30}}, [101] = {{price=10, qty=INF}},
    [2] = {{price=200, qty=INF}}, [102] = {{price=10, qty=INF}} })
  local two
  for _, x in ipairs(p2) do if x.firstCrateID == 1 then two = x end end
  local n2 = ns.PathBuyNames(two)
  check("buy names for two legs", #n2 == 4 and n2[1] == "Waylaid Crate: Journeyman Ingots"
    and n2[2] == "Silver Bar" and n2[3] == "Waylaid Crate: Expert Fabrics" and n2[4] == "Cured Heavy Hide",
    table.concat(n2, ", "))
end

-- Target input
local function target(text, want)
  local got = ns.ParseTarget(text)
  check("target " .. string.format("%q", tostring(text)), got == want, "got " .. tostring(got))
end
target("100", 100); target(" 1900 ", 1900); target("1,900", 1900); target("12.2", 13)
target("", nil); target("0", nil); target("-5", nil); target("abc", nil)
target("nan", nil); target("inf", nil); target("1e400", nil); target(nil, nil)
target("99999", 99999); target("1000000", nil)

do -- nothing listed: never reads as free or "all in bags"
  local p = plan(100, { crateA }, { [1] = {}, [101] = {{price=462, qty=INF}} })[1]
  local lines = ns.PathLines(p, 1, 100)
  local t = firstCrateLine(lines)
  check("nothing listed total", t and t.total == "none listed", t and tostring(t.total))
  check("no 'all in bags' when nothing filled", find(lines, nil, "all in bags") == nil)
  check("no buy now when nothing listed", lastFillLine(lines).button == nil)
end
do -- nothing listed after a live check: no pointless Check live button
  local p = plan(100, { crateA }, { [1] = {}, [101] = {{price=462, qty=INF}} }, nil, { [1] = true, [101] = true })[1]
  local lines = ns.PathLines(p, 1, 100)
  check("live empty path has no buttons", lastFillLine(lines).button == nil and lines[1].button == nil)
end

do -- two legs: total on the first crate row, Buy now on the last fill row
  local p = plan(1900, { crateA, crateB }, { [1] = {{price=100, qty=30}}, [101] = {{price=10, qty=INF}},
    [2] = {{price=200, qty=INF}}, [102] = {{price=10, qty=INF}} })
  local path
  for _, x in ipairs(p) do if x.firstCrateID == 1 then path = x end end
  local lines = ns.PathLines(path, 1, 1900)
  local b = lastFillLine(lines)
  check("two-leg buy now on last fill row", b.button == "buynow"
    and plain(b.left):find("Cured Heavy Hide", 1, true) ~= nil, plain(b.left))
  check("two-leg total on first crate row", firstCrateLine(lines).total ~= nil)
  local totals = 0
  for _, l in ipairs(lines) do if l.total then totals = totals + 1 end end
  check("only one total", totals == 1)
end
