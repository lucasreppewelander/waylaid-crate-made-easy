-- Run from repo root: luajit tests/data_test.lua
local ns = {}
assert(loadfile("Parse.lua"))("WaylaidCratesMadeEasy", ns)
assert(loadfile("Data.lua"))("WaylaidCratesMadeEasy", ns)

local function check(name, ok, detail)
  print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail) and (" — " .. detail) or ""))
  if not ok then os.exit(1) end
end

check("30 crates", #ns.CRATES == 30, "got " .. #ns.CRATES)

for _, c in ipairs(ns.CRATES) do
  local want = (c.quality == 1 and 5 or 10) * c.tier
  check(c.short .. " favor rule", c.favor == want, "got " .. tostring(c.favor) .. " want " .. want)
  check(c.short .. " unconfirmed iff Artisan", c.unconfirmed == (c.tier == 4))
  check(c.short .. " name prefix", c.name == "Waylaid Crate: " .. c.short)
  check(c.short .. " has bundles", #c.bundles > 0)
  for _, b in ipairs(c.bundles) do
    check(c.short .. " / " .. b.name .. " ids", b.itemID > 0 and b.qty > 0)
  end
end

local ingots = ns.CRATE_BY_ID[248706]
check("Journeyman Ingots favor 20", ingots and ingots.favor == 20)
check("Journeyman Ingots Silver Bar", ingots.bundles[1].itemID == 2842 and ingots.bundles[1].qty == 10 and ingots.bundles[1].name == "Silver Bar")
check("Journeyman Ingots Iron Bar x20", ingots.bundles[2].name == "Iron Bar" and ingots.bundles[2].qty == 20)

local herbs = ns.CRATE_BY_ID[248682]
check("Apprentice Herbs 5 bundles", #herbs.bundles == 5)
check("Apprentice Herbs Peacebloom first", herbs.bundles[1].itemID == 2447 and herbs.bundles[1].qty == 20)

local function has(crateID, itemID, qty)
  for _, b in ipairs(ns.CRATE_BY_ID[crateID].bundles) do
    if b.itemID == itemID and b.qty == qty then return true end
  end
  return false
end
check("Journeyman Parts Gold Power Core x45", has(248707, 10558, 45))
check("Artisan Ingots Thorium Bar x20", has(248712, 12359, 20))
check("Artisan reqLevel 35", ns.CRATE_BY_ID[248712].reqLevel == 35)
check("Expert reqLevel 20", ns.CRATE_BY_ID[248692].reqLevel == 20)
