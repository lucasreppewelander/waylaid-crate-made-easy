-- The "Waylaid Crates" auction house tab: type a Merchant's Favor target and
-- see the cheapest paths (Planner.lua), described by View.lua, priced by
-- Market.lua (Auctionator estimates, then live AH listings).

local ADDON_NAME, ns = ...

local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

local TOP_SHOWN = 3        -- paths shown before "Show all"
local AUTO_LIVE = 5        -- paths live-checked automatically
local DEFAULT_TARGET = 100
local LINE_HEIGHT = 16
local BUTTON_WIDTH = 90
local TOTAL_COLUMN = 150   -- width of the right column (path totals only)

local COLORS = {
    title = "|cffffffff", cheapest = "|cff40ff40", noprice = "|cff9d9d9d",
    detail = "|cffd0d0d0", warn = "|cffff8040", note = "|cff9d9d9d",
    total = "|cffffd100",
}
local FONTS = {
    title = "GameFontHighlight", total = "GameFontNormal",
    detail = "GameFontHighlightSmall", warn = "GameFontHighlightSmall", note = "GameFontHighlightSmall",
}
local LINE_HEIGHTS = { total = 18, separator = 9 }
local SEARCH_CALLER = "Waylaid Crates"

local panel, scrollFrame, content, editBox, statusText, noteText
local linePool = {}
local state = { paths = nil, target = nil, showAll = false, requested = {} }

local function HasAuctionator()
    return Auctionator and Auctionator.API and Auctionator.API.v1 and true or false
end

local function DB()
    WaylaidCratesMadeEasyDB = WaylaidCratesMadeEasyDB or {}
    return WaylaidCratesMadeEasyDB
end

---------------------------------------------------------------------------
-- Planning
---------------------------------------------------------------------------

local Render, BuyNow -- forward

local function Replan()
    if not state.target then return end
    state.paths = ns.PlanPaths({
        target = state.target,
        level = UnitLevel("player"),
        levelsFor = ns.Market.LevelsFor,
        owned = function(id) return GetItemCount(id) or 0 end,
    })
end

local function UpdateStatus()
    if not statusText then return end
    local pending = ns.Market.Pending()
    statusText:SetText(pending > 0 and ("Checking live prices… (" .. pending .. " left)") or "")
end

-- Live-check the items of the top priced paths; re-plan when done. The new
-- ranking may bring other paths into the top, so repeat until nothing new.
local function AutoLive()
    if not (state.paths and HasAuctionator()) then return end
    local ids, n = {}, 0
    for _, path in ipairs(state.paths) do
        if path.status ~= "noprice" then
            n = n + 1
            if n > AUTO_LIVE then break end
            for _, id in ipairs(ns.PathItemIDs(path)) do
                if not state.requested[id] then
                    state.requested[id] = true
                    ids[#ids + 1] = id
                end
            end
        end
    end
    if #ids == 0 then return end
    ns.Market.CheckLive(ids, function()
        Replan()
        Render()
        AutoLive()
    end)
    UpdateStatus()
end

local function CheckPath(path)
    local ids = ns.PathItemIDs(path)
    for _, id in ipairs(ids) do state.requested[id] = true end
    ns.Market.CheckLive(ids, function()
        Replan()
        Render()
    end)
    UpdateStatus()
end

-- Open Auctionator's Shopping tab with an exact search for each item name.
function BuyNow(names)
    local ok, err = pcall(Auctionator.API.v1.MultiSearchExact, SEARCH_CALLER, names)
    if not ok then
        Render("Couldn't start the Auctionator search: " .. tostring(err))
    end
end

local function Calculate()
    local target = ns.ParseTarget(editBox:GetText())
    if not target then
        state.target, state.paths = nil, nil
        Render("Enter how much Merchant's Favor you want to earn (1 to 100000).")
        return
    end
    state.target = target
    state.showAll = false
    -- Listings change as you buy, so every Calculate starts from fresh searches
    ns.Market.ClearLive()
    state.requested = {}
    editBox:SetText(tostring(state.target))
    editBox:ClearFocus()
    DB().target = state.target
    Replan()
    Render()
    AutoLive()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function GetLine(i)
    local line = linePool[i]
    if line then return line end
    line = CreateFrame("Frame", nil, content)
    line:SetHeight(LINE_HEIGHT)
    line.left = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    line.left:SetPoint("LEFT", 4, 0)
    line.left:SetJustifyH("LEFT")
    line.right = line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    line.right:SetPoint("RIGHT", -4, 0)
    -- Muted text right after "Total cost" (Favor, price per Favor, estimate/live)
    line.sub = line:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    line.sub:SetPoint("LEFT", line.left, "RIGHT", 10, 0)
    line.sub:SetJustifyH("LEFT")
    line.right:SetJustifyH("RIGHT")
    -- Middle column: crate and material subtotals, kept apart from the total
    line.mid = line:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.mid:SetPoint("RIGHT", line, "RIGHT", -TOTAL_COLUMN, 0)
    line.mid:SetJustifyH("RIGHT")
    line.sep = line:CreateTexture(nil, "ARTWORK")
    line.sep:SetHeight(1)
    line.sep:SetPoint("LEFT", 4, 0)
    line.sep:SetPoint("RIGHT", -4, 0)
    line.sep:SetColorTexture(0.6, 0.5, 0.25, 0.6)
    line.button = CreateFrame("Button", nil, line, "UIPanelButtonTemplate")
    line.button:SetSize(BUTTON_WIDTH, LINE_HEIGHT + 2)
    linePool[i] = line
    return line
end

local function DrawLine(i, y, spec)
    local line = GetLine(i)
    local height = LINE_HEIGHTS[spec.kind] or LINE_HEIGHT
    line:SetHeight(height)
    line.sep:SetShown(spec.kind == "separator")
    local font = FONTS[spec.kind] or "GameFontHighlight"
    line.left:SetFontObject(font)
    line.right:SetFontObject(font)
    line.mid:SetFontObject(font)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    line:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    local indent = spec.indent and "      " or ""
    line.left:SetText(indent .. (spec.color or COLORS.detail) .. (spec.left or "") .. "|r")
    line.sub:SetText(spec.sub or "")
    -- Detail lines (crate/material subtotals) go in the middle column; the
    -- right column is reserved for each path's total
    local money = spec.right and ((spec.color or COLORS.detail) .. spec.right .. "|r") or ""
    if spec.kind == "detail" then
        line.mid:SetText(money)
        line.right:SetText("")
    else
        line.mid:SetText("")
        line.right:SetText(money)
    end
    if spec.onClick then
        -- Buy now sits in the middle column, beside the total; other buttons
        -- (Check live, Show all) sit at the right edge
        line.button:ClearAllPoints()
        if spec.kind == "total" then
            line.button:SetPoint("RIGHT", line, "RIGHT", -TOTAL_COLUMN, 0)
        else
            line.button:SetPoint("RIGHT", line, "RIGHT", -4, 0)
        end
        line.button:SetText(spec.buttonText or "Check live")
        line.button:SetScript("OnClick", spec.onClick)
        line.button:Show()
    else
        line.button:Hide()
    end
    line:Show()
    return height
end

function Render(message)
    if not panel then return end
    UpdateStatus()
    noteText:SetText(HasAuctionator() and ""
        or "Install Auctionator for instant estimates. Use \"Check live\" to price a path.")

    local specs = {}
    if message then
        specs[#specs + 1] = { left = message, color = COLORS.warn }
    elseif state.paths then
        if #state.paths == 0 then
            specs[#specs + 1] = { left = "No crates you can fill at your level.", color = COLORS.warn }
        end
        local limit = state.showAll and #state.paths or math.min(TOP_SHOWN, #state.paths)
        for rank = 1, limit do
            local path = state.paths[rank]
            for _, l in ipairs(ns.PathLines(path, rank, state.target)) do
                local color = COLORS[l.kind]
                if l.kind == "title" and path.status == "noprice" then
                    color = COLORS.noprice
                elseif l.kind == "total" and l.cheapest then
                    color = COLORS.cheapest
                end
                local spec = { kind = l.kind, left = l.left, right = l.right, sub = l.sub, color = color,
                    indent = l.kind ~= "title" and l.kind ~= "total" }
                if l.button == "checklive" then
                    spec.onClick = function() CheckPath(path) end
                elseif l.button == "buynow" then
                    local names = ns.PathBuyNames(path)
                    if HasAuctionator() and #names > 0 then
                        spec.buttonText = "Buy now"
                        spec.onClick = function() BuyNow(names) end
                    end
                end
                specs[#specs + 1] = spec
            end
            specs[#specs + 1] = { kind = "separator" }
        end
        if limit < #state.paths then
            specs[#specs + 1] = {
                left = (#state.paths - limit) .. " more paths", color = COLORS.note,
                buttonText = "Show all", right = "",
                onClick = function() state.showAll = true; Render() end,
            }
        end
    end

    local y = 0
    for i, spec in ipairs(specs) do
        y = y + DrawLine(i, y, spec) + 2
    end
    for i = #specs + 1, #linePool do linePool[i]:Hide() end
    content:SetHeight(math.max(y, 1))
end

---------------------------------------------------------------------------
-- Frames and the AH tab
---------------------------------------------------------------------------

local function CreatePanel()
    panel = CreateFrame("Frame", "WaylaidCratesMadeEasyTab", AuctionHouseFrame)
    panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 12, -60)
    panel:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -12, 32)
    panel:Hide()


    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", 12, -4)
    label:SetText("Target Merchant's Favor:")

    editBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    editBox:SetSize(80, 22)
    editBox:SetPoint("LEFT", label, "RIGHT", 12, 0)
    editBox:SetAutoFocus(false)
    editBox:SetText(tostring(DB().target or DEFAULT_TARGET))
    editBox:SetScript("OnEnterPressed", Calculate)
    editBox:SetScript("OnEscapePressed", editBox.ClearFocus)

    local calc = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    calc:SetSize(100, 22)
    calc:SetPoint("LEFT", editBox, "RIGHT", 8, 0)
    calc:SetText("Calculate")
    calc:SetScript("OnClick", Calculate)

    statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("LEFT", calc, "RIGHT", 12, 0)

    noteText = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    noteText:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)

    scrollFrame = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 8, -38)
    scrollFrame:SetPoint("BOTTOMRIGHT", -30, 8)

    -- Dark background only behind the list of paths, so the target row sits
    -- above it rather than looking attached to the first path
    local listBg = panel:CreateTexture(nil, "BACKGROUND")
    listBg:SetPoint("TOPLEFT", scrollFrame, "TOPLEFT", -6, 6)
    listBg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    listBg:SetColorTexture(0, 0, 0, 0.45)
    content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(1, 1)
    scrollFrame:SetScrollChild(content)
    scrollFrame:SetScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)

    -- Keep the "(n left)" counter moving while live checks run
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed > 0.25 then elapsed = 0; UpdateStatus() end
    end)
    panel:SetScript("OnShow", function()
        content:SetWidth(scrollFrame:GetWidth())
        if not state.paths then Calculate() else Render() end
    end)

    -- Only search the AH while this tab is visible
    ns.Market.ShouldRun = function() return panel:IsShown() end
end

local function CreateFallbackTab()
    -- Used only without Auctionator (which bundles LibAHTab)
    local tabs = AuctionHouseFrame.Tabs
    local button = CreateFrame("Button", "WaylaidCratesMadeEasyTabButton", AuctionHouseFrame,
        "AuctionHouseFrameDisplayModeTabTemplate")
    button:SetText("Waylaid Crates")
    PanelTemplates_TabResize(button, 20, nil, 70)
    button:SetPoint("TOPLEFT", tabs[#tabs], "TOPRIGHT", 3, 0)
    PanelTemplates_DeselectTab(button)
    button:SetScript("OnClick", function()
        AuctionHouseFrame:SetDisplayMode({})
        for _, tab in ipairs(tabs) do PanelTemplates_DeselectTab(tab) end
        PanelTemplates_SelectTab(button)
        panel:Show()
    end)
    hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", function(_, mode)
        if mode and #mode > 0 then
            panel:Hide()
            PanelTemplates_DeselectTab(button)
        end
    end)
end

local function CreateTab()
    CreatePanel()
    local LibAHTab = LibStub and LibStub("LibAHTab-1-0", true)
    if LibAHTab then
        LibAHTab:CreateTab("WaylaidCratesMadeEasy", panel, "Waylaid Crates")
    else
        CreateFallbackTab()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        if not panel and AuctionHouseFrame then CreateTab() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.Market.Reset()
        state.paths, state.requested = nil, {}
    end
end)
