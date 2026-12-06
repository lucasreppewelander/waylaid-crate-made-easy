-- Pure planning logic for the Waylaid Crates tab: buying up auction house
-- price levels and building Merchant's Favor paths. No WoW API calls here, so
-- it can be tested outside the game (tests/planner_test.lua).

local _, ns = ...

-- levels: array of { price = copper per unit, qty = number (may be math.huge) },
-- sorted by price ascending. Buys the cheapest units first.
-- Returns total cost and how many units could be bought (<= need).
function ns.BuyFromLevels(levels, need)
    local cost, got = 0, 0
    if not levels or need <= 0 then return 0, 0 end
    for _, level in ipairs(levels) do
        local take = math.min(level.qty, need - got)
        if take > 0 then
            cost = cost + take * level.price
            got = got + take
        end
        if got >= need then break end
    end
    return cost, got
end
