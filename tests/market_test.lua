-- Run from repo root: luajit tests/market_test.lua
-- Market.lua against a fake auction house API.

---------------------------------------------------------------------------
-- Fake WoW environment
---------------------------------------------------------------------------
local frames = {}
function CreateFrame()
  local f = { scripts = {}, events = {} }
  function f:SetScript(name, fn) self.scripts[name] = fn end
  function f:RegisterEvent(e) self.events[e] = true end
  function f:UnregisterEvent(e) self.events[e] = nil end
  frames[#frames + 1] = f
  return f
end
local now = 0
function GetTime() return now end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
Enum = { AuctionHouseSortOrder = { Price = 0 } }
AuctionHouseFrame = { IsShown = function() return true end }

local sent = {}           -- item IDs searched, in order
local itemResults = {}    -- itemID -> array of { buyoutAmount, quantity }
local commodityResults = {} -- itemID -> array of { unitPrice, quantity }
C_AuctionHouse = {
  IsThrottledMessageSystemReady = function() return true end,
  MakeItemKey = function(id) return { itemID = id } end,
  GetItemKeyInfo = function() return {} end,
  SendSearchQuery = function(key) sent[#sent + 1] = key.itemID end,
  GetNumItemSearchResults = function(key) return #(itemResults[key.itemID] or {}) end,
  GetItemSearchResultInfo = function(key, i) return itemResults[key.itemID][i] end,
  HasFullItemSearchResults = function() return true end,
  GetNumCommoditySearchResults = function(id) return #(commodityResults[id] or {}) end,
  GetCommoditySearchResultInfo = function(id, i) return commodityResults[id][i] end,
  HasFullCommoditySearchResults = function() return true end,
}

local ns = {}
for _, f in ipairs({ "Parse.lua", "Data.lua", "Planner.lua", "Market.lua" }) do
  assert(loadfile(f))("WaylaidCratesMadeEasy", ns)
end
local estimates = { [248706] = 700, [2842] = 500 }
ns.GetAuctionatorPrice = function(id) return estimates[id] end

local frame = frames[#frames]
local function step() frame.scripts.OnUpdate(frame, 0.1) end
local function fire(event, arg) frame.scripts.OnEvent(frame, event, arg) end

local function check(name, ok, detail)
  print((ok and "PASS " or "FAIL ") .. name .. ((not ok and detail) and (" — " .. detail) or ""))
  if not ok then os.exit(1) end
end

---------------------------------------------------------------------------
-- Tests
---------------------------------------------------------------------------
local CRATE, BAR = 248706, 2842

do -- item auctions become whole lots priced per unit
  itemResults[CRATE] = { { buyoutAmount = 30, quantity = 5 }, { buyoutAmount = 8, quantity = 1 } }
  local finished = false
  ns.Market.CheckLive({ CRATE }, function() finished = true end)
  step()
  fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = CRATE })
  local levels, isLive = ns.Market.LevelsFor(CRATE)
  check("item search finished", finished and isLive)
  check("item lots per unit, cheapest first", #levels == 2
    and levels[1].price == 6 and levels[1].qty == 5 and levels[1].lot == true
    and levels[2].price == 8 and levels[2].qty == 1 and levels[2].lot == true,
    #levels .. " levels")
  local cost, got = ns.BuyFromLevels(levels, 2)
  check("buying 2 from a stack of 5 pays for the stack", cost == 30 and got == 5)
end

do -- commodities stay per-unit levels (not lots)
  commodityResults[BAR] = { { unitPrice = 462, quantity = 20 }, { unitPrice = 470, quantity = 100 } }
  ns.Market.CheckLive({ BAR })
  step()
  fire("COMMODITY_SEARCH_RESULTS_UPDATED", BAR)
  local levels = ns.Market.LevelsFor(BAR)
  check("commodity levels", #levels == 2 and levels[1].price == 462 and not levels[1].lot)
end

do -- clearing live results falls back to estimates and searches again
  ns.Market.ClearLive()
  local levels, isLive = ns.Market.LevelsFor(CRATE)
  check("estimate after clear", not isLive and levels[1].price == 700)
  local before = #sent
  ns.Market.CheckLive({ CRATE })
  step()
  check("searches again after clear", #sent == before + 1)
  fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = CRATE })
end

do -- an item that timed out can be checked again
  local before = #sent
  ns.Market.CheckLive({ BAR })     -- live from earlier? no: cleared above
  step()                           -- sends
  now = now + 10
  step()                           -- times out, keeps the estimate
  local _, isLive = ns.Market.LevelsFor(BAR)
  check("timed out keeps estimate", not isLive)
  ns.Market.CheckLive({ BAR })
  step()
  check("timed-out item searched again", #sent == before + 2, "sent " .. (#sent - before))
end
