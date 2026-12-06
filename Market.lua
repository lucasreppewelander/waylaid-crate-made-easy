-- Price sources for the Waylaid Crates tab.
--
-- Estimates come from Auctionator (lowest price + how many were listed at the
-- last scan). Live prices come from searching the auction house for an item,
-- one search at a time, respecting the AH throttle. Live results last for the
-- current auction house visit only.

local _, ns = ...

local Market = {}
ns.Market = Market

local SEARCH_TIMEOUT = 5     -- seconds to wait for one item's results
local ITEMKEY_TIMEOUT = 2    -- seconds to wait for the client to load an item
local MAX_RETRIES = 2        -- re-sends when the AH returns an empty/partial answer

local live = {}      -- itemID -> levels (from a live search this AH visit)
local done = {}      -- itemID -> true once searched (or given up on) this visit
local queue = {}     -- item IDs waiting to be searched
local queued = {}    -- itemID -> true while in queue/current
local waiters = {}   -- { ids = {...}, onDone = fn }
local current        -- { id, key, phase = "loading"|"sent", since, retries }

-- The tab sets this so searches only run while the tab is visible.
Market.ShouldRun = function() return true end

---------------------------------------------------------------------------
-- Estimates
---------------------------------------------------------------------------

local function AuctionatorListedCount(itemID)
    local db = Auctionator and Auctionator.Database
    if not (db and db.GetPriceHistory) then return nil end
    local ok, history = pcall(db.GetPriceHistory, db, tostring(itemID))
    if ok and type(history) == "table" and history[1] then
        return tonumber(history[1].available)
    end
    return nil
end

-- levels|nil, isLive
function Market.LevelsFor(itemID)
    if live[itemID] then
        return live[itemID], true
    end
    local price = ns.GetAuctionatorPrice and ns.GetAuctionatorPrice(itemID)
    return ns.EstimateLevels(price, price and AuctionatorListedCount(itemID)), false
end

function Market.IsLive(itemID)
    return live[itemID] ~= nil
end

function Market.Pending()
    return #queue + (current and 1 or 0)
end

---------------------------------------------------------------------------
-- Live searches
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local SEARCH_EVENTS = { "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }

local function AddLevel(byPrice, price, qty)
    if price and price > 0 and qty and qty > 0 then
        byPrice[price] = (byPrice[price] or 0) + qty
    end
end

local function SortedLevels(byPrice)
    local levels = {}
    for price, qty in pairs(byPrice) do
        levels[#levels + 1] = { price = price, qty = qty }
    end
    table.sort(levels, function(a, b) return a.price < b.price end)
    return levels
end

local function ReadCommodityLevels(itemID)
    local byPrice = {}
    for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemID) do
        local info = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        if info then
            AddLevel(byPrice, info.unitPrice, info.quantity - (info.numOwnerItems or 0))
        end
    end
    return SortedLevels(byPrice)
end

-- Item (non-commodity) auctions: buyoutAmount is the price of the whole
-- auction and it can only be bought whole, so each auction is its own lot.
local function ReadItemLevels(itemKey)
    local levels = {}
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if info and info.buyoutAmount and info.buyoutAmount > 0
            and (info.quantity or 0) > 0
            and not info.containsOwnerItem and not info.containsAccountItem then
            levels[#levels + 1] = { price = info.buyoutAmount / info.quantity,
                                    qty = info.quantity, lot = true }
        end
    end
    table.sort(levels, function(a, b) return a.price < b.price end)
    return levels
end

local function NotifyWaiters()
    for i = #waiters, 1, -1 do
        local waiter = waiters[i]
        local all = true
        for _, id in ipairs(waiter.ids) do
            if not done[id] then all = false break end
        end
        if all then
            table.remove(waiters, i)
            waiter.onDone()
        end
    end
end

local function Finish(levels)
    for _, event in ipairs(SEARCH_EVENTS) do frame:UnregisterEvent(event) end
    if current then
        if levels then live[current.id] = levels end
        done[current.id] = true
        queued[current.id] = nil
        current = nil
    end
    NotifyWaiters()
end

local function Send()
    for _, event in ipairs(SEARCH_EVENTS) do frame:RegisterEvent(event) end
    current.phase, current.since = "sent", GetTime()
    C_AuctionHouse.SendSearchQuery(current.key,
        { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, true)
end

local function Step()
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        Market.Reset()
        return
    end
    if not Market.ShouldRun() then return end

    if current then
        local waited = GetTime() - current.since
        if current.phase == "loading" then
            if C_AuctionHouse.GetItemKeyInfo(current.key) then
                if C_AuctionHouse.IsThrottledMessageSystemReady() then Send() end
            elseif waited > ITEMKEY_TIMEOUT then
                Finish(nil) -- couldn't load the item; keep the estimate
            end
        elseif waited > SEARCH_TIMEOUT then
            Finish(nil) -- no answer; keep the estimate
        end
        return
    end

    if #queue == 0 then
        frame:SetScript("OnUpdate", nil)
        return
    end
    if not C_AuctionHouse.IsThrottledMessageSystemReady() then return end

    local id = table.remove(queue, 1)
    current = { id = id, key = C_AuctionHouse.MakeItemKey(id), phase = "loading",
                since = GetTime(), retries = 0 }
    if C_AuctionHouse.GetItemKeyInfo(current.key) then Send() end
end

frame:SetScript("OnEvent", function(_, event, arg)
    if not (current and current.phase == "sent") then return end
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" and arg == current.id then
        local id = current.id
        local count = C_AuctionHouse.GetNumCommoditySearchResults(id)
        if count == 0 and not C_AuctionHouse.HasFullCommoditySearchResults(id)
            and current.retries < MAX_RETRIES then
            current.retries = current.retries + 1
            current.phase, current.since = "loading", GetTime()
            return
        end
        Finish(ReadCommodityLevels(id))
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and type(arg) == "table"
        and arg.itemID == current.id then
        local count = C_AuctionHouse.GetNumItemSearchResults(arg)
        if count == 0 and not C_AuctionHouse.HasFullItemSearchResults(arg)
            and current.retries < MAX_RETRIES then
            current.retries = current.retries + 1
            current.phase, current.since = "loading", GetTime()
            return
        end
        Finish(ReadItemLevels(arg))
    end
end)

-- Search the AH for each item not yet searched this visit; call onDone()
-- once all of them have an answer (or were given up on).
function Market.CheckLive(itemIDs, onDone)
    local ids = {}
    for _, id in ipairs(itemIDs) do
        ids[#ids + 1] = id
        if done[id] and not live[id] then
            done[id] = nil -- gave up last time (timeout); try again
        end
        if not done[id] and not queued[id] then
            queued[id] = true
            queue[#queue + 1] = id
        end
    end
    waiters[#waiters + 1] = { ids = ids, onDone = onDone or function() end }
    NotifyWaiters()
    if Market.Pending() > 0 then
        frame:SetScript("OnUpdate", Step)
    end
end

-- Forget live results (for example after buying, which changes the listings);
-- the next check searches again. Searches already queued keep running.
function Market.ClearLive()
    wipe(live); wipe(done)
end

-- Forget live results and stop searching (the AH closed).
function Market.Reset()
    for _, event in ipairs(SEARCH_EVENTS) do frame:UnregisterEvent(event) end
    frame:SetScript("OnUpdate", nil)
    wipe(live); wipe(done); wipe(queue); wipe(queued); wipe(waiters)
    current = nil
end
