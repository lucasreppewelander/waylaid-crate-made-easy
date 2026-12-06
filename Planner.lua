-- Pure planning logic for the Waylaid Crates tab: buying up auction house
-- price levels and building Merchant's Favor paths. No WoW API calls here, so
-- it can be tested outside the game (tests/planner_test.lua).

local _, ns = ...

-- levels: array of { price = copper per unit, qty = number (may be math.huge),
-- lot = true for an item auction that can only be bought whole }, sorted by
-- price ascending. Buys the cheapest units first.
-- Returns total cost and how many units were bought. That is at most `need`,
-- except that a whole lot can overshoot it.
function ns.BuyFromLevels(levels, need)
    local cost, got = 0, 0
    if not levels or need <= 0 then return 0, 0 end
    for _, level in ipairs(levels) do
        local take = math.min(level.qty, need - got)
        if level.lot and take > 0 then take = level.qty end
        if take > 0 then
            cost = cost + take * level.price
            got = got + take
        end
        if got >= need then break end
    end
    return cost, got
end

---------------------------------------------------------------------------
-- Paths
---------------------------------------------------------------------------

-- Cost of filling exactly n crates of `crate` with `bundle`, buying what the
-- bags don't cover. Returns a leg table.
local function CostLeg(crate, bundle, n, crateLevels, matLevels, owned)
    local ownedCrates, ownedMat = owned(crate.id), owned(bundle.itemID)
    local cratesToBuy = math.max(n - ownedCrates, 0)
    local matToBuy = math.max(n * bundle.qty - ownedMat, 0)
    local crateCost, crateGot = ns.BuyFromLevels(crateLevels, cratesToBuy)
    local matCost, matGot = ns.BuyFromLevels(matLevels, matToBuy)
    local fillable = math.min(n, ownedCrates + crateGot,
        math.floor((ownedMat + matGot) / bundle.qty))
    return {
        crate = crate, bundle = bundle, crates = fillable,
        cratesToBuy = cratesToBuy, crateCost = crateCost, crateGot = crateGot,
        matToBuy = matToBuy, matCost = matCost, matGot = matGot,
        cost = crateCost + matCost, favor = fillable * crate.favor,
        complete = fillable == n,
    }
end

-- Best way to earn `favor` with one crate type: the cheapest complete bundle,
-- or else the bundle that fills the most crates (tie: cheaper). An incomplete
-- leg is re-costed for the crates it can actually fill, and remembers how
-- many it wanted versus how many were listed (for warnings).
local function BestLeg(crate, favor, levelsFor, owned)
    local crateLevels = levelsFor(crate.id)
    if not crateLevels then return nil end
    local n = math.ceil(favor / crate.favor)
    local best
    for _, bundle in ipairs(crate.bundles) do
        local matLevels = levelsFor(bundle.itemID)
        if matLevels then
            local leg = CostLeg(crate, bundle, n, crateLevels, matLevels, owned)
            if not best
                or (leg.complete and (not best.complete or leg.cost < best.cost))
                or (not leg.complete and not best.complete
                    and (leg.crates > best.crates
                         or (leg.crates == best.crates and leg.cost < best.cost))) then
                best = leg
            end
        end
    end
    if best and not best.complete then
        local wanted = best
        best = CostLeg(crate, wanted.bundle, wanted.crates,
            crateLevels, levelsFor(wanted.bundle.itemID), owned)
        best.complete = false
        best.cratesWanted, best.cratesListed = wanted.cratesToBuy, wanted.crateGot
        best.matWanted, best.matListed = wanted.matToBuy, wanted.matGot
    end
    return best
end

local function BetterSecondLeg(a, b)
    if not a then return true end
    if b.complete ~= a.complete then return b.complete end
    if b.complete then return b.cost < a.cost end
    if b.favor ~= a.favor then return b.favor > a.favor end
    return b.cost < a.cost
end

local STATUS_RANK = { complete = 1, incomplete = 2, noprice = 3 }

-- opts: target, level, crates (default ns.CRATES),
--       levelsFor(itemID) -> levels|nil, isLive ; owned(itemID) -> number
function ns.PlanPaths(opts)
    local target, crates = opts.target, opts.crates or ns.CRATES
    local levelsFor, owned = opts.levelsFor, opts.owned
    -- Ask for each item's levels once per plan (price lookups aren't free)
    local levelsCache, liveCache = {}, {}
    local function levels(id)
        if liveCache[id] == nil then
            local l, isLive = levelsFor(id)
            levelsCache[id], liveCache[id] = l, isLive == true
        end
        return levelsCache[id]
    end

    local usable = {}
    for _, crate in ipairs(crates) do
        if crate.reqLevel <= opts.level then usable[#usable + 1] = crate end
    end

    local paths = {}
    for order, crate in ipairs(usable) do
        local path = { firstCrateID = crate.id, order = order, cheapest = false }
        local leg1 = BestLeg(crate, target, levels, owned)
        if not leg1 then
            path.status = "noprice"
            path.favor = 0
            path.legs = { { crate = crate, bundle = crate.bundles[1] } }
        else
            path.legs = { leg1 }
            if leg1.complete then
                path.status = "complete"
            elseif leg1.crates > 0 then
                local remaining = target - leg1.favor
                local leg2
                for _, other in ipairs(usable) do
                    if other ~= crate then
                        local candidate = BestLeg(other, remaining, levels, owned)
                        if candidate and BetterSecondLeg(leg2, candidate) then
                            leg2 = candidate
                        end
                    end
                end
                if leg2 and leg2.favor > 0 then path.legs[2] = leg2 else leg2 = nil end
                path.status = (leg2 and leg2.complete) and "complete" or "incomplete"
            else
                path.status = "incomplete"
            end
            path.cost, path.favor = 0, 0
            for _, leg in ipairs(path.legs) do
                path.cost = path.cost + leg.cost
                path.favor = path.favor + leg.favor
            end
        end
        local live = path.status ~= "noprice"
        for _, leg in ipairs(path.legs) do
            if not (liveCache[leg.crate.id] and liveCache[leg.bundle.itemID]) then
                live = false
            end
        end
        path.live = live
        paths[#paths + 1] = path
    end

    table.sort(paths, function(a, b)
        if a.status ~= b.status then return STATUS_RANK[a.status] < STATUS_RANK[b.status] end
        if a.status == "complete" and a.cost ~= b.cost then return a.cost < b.cost end
        if a.status == "incomplete" then
            if a.favor ~= b.favor then return a.favor > b.favor end
            if a.cost ~= b.cost then return a.cost < b.cost end
        end
        return a.order < b.order
    end)
    if paths[1] and paths[1].status == "complete" then paths[1].cheapest = true end
    return paths
end

-- One price level from Auctionator's data: its lowest price, and how many were
-- listed at the last scan (unknown or 0 -> assume enough). nil without a price.
function ns.EstimateLevels(price, available)
    if not price then return nil end
    if not available or available <= 0 then available = math.huge end
    return { { price = price, qty = available } }
end
