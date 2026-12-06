-- Pure text for the Waylaid Crates tab: turns a planned path into display
-- lines. No WoW API calls here (tests/view_test.lua). Tab.lua draws the lines.
--
-- A line is { kind = "title"|"detail"|"total"|"warn"|"note", left = string,
--   right = string|nil, sub = string|nil (total only: muted text after "Total cost"),
--   cheapest = bool (total only), button = "checklive"|"buynow"|nil }

local _, ns = ...

local function Plural(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end

local function Unit(cost, count)
    return ns.FormatMoney(math.floor(cost / count + 0.5))
end

-- "5 crates @ 6s", "5 crates (2 in bags) — buy 3 @ 6s", "1 crate — all in bags"
local function BuyText(label, total, toBuy, cost)
    if total == 0 then
        return label .. " — none listed"
    end
    if toBuy == 0 then
        return label .. " — all in bags"
    end
    local inBags = total - toBuy
    if inBags > 0 then
        return label .. " (" .. inBags .. " in bags) — buy " .. toBuy .. " @ " .. Unit(cost, toBuy)
    end
    return label .. " @ " .. Unit(cost, toBuy)
end

local function Title(path, rank)
    local first = path.legs[1]
    if path.status == "noprice" then
        return rank .. "  " .. first.crate.short
    end
    local text = rank .. "  " .. first.crate.short .. " — " .. Plural(first.crates, "crate")
    local second = path.legs[2]
    if second then
        text = text .. ", then " .. second.crate.short .. " — " .. Plural(second.crates, "crate")
    end
    return text
end

function ns.PathLines(path, rank, target)
    local lines = {}
    local function add(kind, left, right, extra)
        local line = { kind = kind, left = left, right = right }
        for k, v in pairs(extra or {}) do line[k] = v end
        lines[#lines + 1] = line
        return line
    end

    if path.status == "noprice" then
        add("title", Title(path, rank), "no estimate")
        add("warn", "no estimate, check live", nil, { button = "checklive" })
        return lines
    end
    local nothing = path.favor == 0
    -- Check live sits on the title row; Buy now sits next to the total
    add("title", Title(path, rank), nil, { button = (not path.live) and "checklive" or nil })

    for i, leg in ipairs(path.legs) do
        if i == 2 then
            add("detail", "then, when " .. path.legs[1].crate.short .. " run out:")
        end
        local bought = math.max(leg.crateGot, 0)
        add("detail", BuyText(Plural(leg.crates, "crate"), leg.crates, bought, leg.crateCost),
            bought > 0 and ns.FormatMoney(leg.crateCost) or nil)
        local matTotal = leg.crates * leg.bundle.qty
        add("detail", BuyText("fill: " .. matTotal .. " " .. leg.bundle.name, matTotal,
                math.max(leg.matGot, 0), leg.matCost),
            leg.matGot > 0 and ns.FormatMoney(leg.matCost) or nil)
    end

    -- Favor and price per Favor sit next to "Total cost" in small muted text
    local summary = path.favor .. " Favor"
    if path.favor > 0 then
        summary = summary .. " · " .. ns.FormatMoney(math.ceil(path.cost / path.favor)) .. " per Favor"
    end
    if nothing then
        add("total", "Total cost", "none listed", { sub = summary })
    elseif path.live then
        add("total", "Total cost", ns.FormatMoney(path.cost),
            { cheapest = path.cheapest == true, button = "buynow",
              sub = summary .. " · live AH price" })
    else
        add("total", "Total cost", ns.FormatMoney(path.cost),
            { cheapest = path.cheapest == true, button = "buynow",
              sub = summary .. " · estimate, may change with how many you need" })
    end

    if path.status == "incomplete" then
        add("warn", "reaches " .. path.favor .. " of " .. target .. " Favor — not enough listed")
    end
    for _, leg in ipairs(path.legs) do
        if leg.cratesListed and leg.cratesListed < leg.cratesWanted then
            add("warn", "only " .. leg.cratesListed .. " of " .. leg.cratesWanted .. " "
                .. leg.crate.short .. " crates listed")
        end
        if leg.matListed and leg.matListed < leg.matWanted then
            add("warn", "only " .. leg.matListed .. " of " .. leg.matWanted .. " "
                .. leg.bundle.name .. " listed")
        end
    end

    for _, leg in ipairs(path.legs) do
        if leg.crate.unconfirmed then
            add("note", "(Favor value unconfirmed)")
            break
        end
    end
    return lines
end

-- Item IDs a live check of this path needs. A path with no price checks its
-- crate and every bundle material, since no bundle has been chosen yet.
function ns.PathItemIDs(path)
    local ids, seen = {}, {}
    local function add(id)
        if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    if path.status == "noprice" then
        local crate = path.legs[1].crate
        add(crate.id)
        for _, bundle in ipairs(crate.bundles) do add(bundle.itemID) end
    else
        for _, leg in ipairs(path.legs) do
            add(leg.crate.id)
            add(leg.bundle.itemID)
        end
    end
    return ids
end

-- Exact item names to search for with "Buy now": each crate type and fill
-- material the path still needs to buy (skipping what the bags cover).
function ns.PathBuyNames(path)
    local names = {}
    if path.status == "noprice" then return names end
    for _, leg in ipairs(path.legs) do
        if leg.cratesToBuy > 0 then names[#names + 1] = leg.crate.name end
        if leg.matToBuy > 0 then names[#names + 1] = leg.bundle.name end
    end
    return names
end

-- The target box: whole Favor to earn, or nil when the text isn't a usable
-- amount. Spaces and thousands separators are ignored; decimals round up.
local MAX_TARGET = 100000
function ns.ParseTarget(text)
    if type(text) ~= "string" then return nil end
    local n = tonumber((text:gsub("[%s,]", "")))
    if not n or n ~= n or n <= 0 or n > MAX_TARGET then return nil end
    return math.ceil(n)
end
