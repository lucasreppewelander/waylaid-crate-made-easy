-- Built-in data for the 30 typed Waylaid Crates (WoW Forever).
-- Source: Wowhead tooltip data, fetched 2026-12-06. Material item IDs from the
-- game client (names learned by this addon), spot-checked against known IDs.
-- Favor per crate is player-reported: white (quality 1) = 5 x tier,
-- green (quality 2) = 10 x tier. Artisan (tier 4) values are unconfirmed.

local _, ns = ...

local CRATES = {
    { id = 248682, short = "Apprentice Herbs", reqLevel = 10, quality = 1, tier = 1, bundles = {
        { itemID = 2447, name = "Peacebloom", qty = 20 },
        { itemID = 765, name = "Silverleaf", qty = 20 },
        { itemID = 2449, name = "Earthroot", qty = 10 },
        { itemID = 785, name = "Mageroyal", qty = 10 },
        { itemID = 2450, name = "Briarthorn", qty = 10 },
    } },
    { id = 248683, short = "Apprentice Ore", reqLevel = 10, quality = 1, tier = 1, bundles = {
        { itemID = 2770, name = "Copper Ore", qty = 20 },
        { itemID = 2771, name = "Tin Ore", qty = 20 },
    } },
    { id = 248684, short = "Apprentice Textiles", reqLevel = 10, quality = 1, tier = 1, bundles = {
        { itemID = 2589, name = "Linen Cloth", qty = 40 },
        { itemID = 2318, name = "Light Leather", qty = 20 },
    } },
    { id = 248685, short = "Apprentice Curiosities", reqLevel = 10, quality = 1, tier = 1, bundles = {
        { itemID = 10940, name = "Strange Dust", qty = 20 },
        { itemID = 10939, name = "Greater Magic Essence", qty = 4 },
        { itemID = 10978, name = "Small Glimmering Shard", qty = 6 },
        { itemID = 11084, name = "Large Glimmering Shard", qty = 2 },
    } },
    { id = 248686, short = "Journeyman Herbs", reqLevel = 10, quality = 1, tier = 2, bundles = {
        { itemID = 3820, name = "Stranglekelp", qty = 10 },
        { itemID = 2453, name = "Bruiseweed", qty = 10 },
        { itemID = 3355, name = "Wild Steelbloom", qty = 10 },
        { itemID = 3369, name = "Grave Moss", qty = 10 },
        { itemID = 3356, name = "Kingsblood", qty = 10 },
    } },
    { id = 248687, short = "Journeyman Ore", reqLevel = 10, quality = 1, tier = 2, bundles = {
        { itemID = 2775, name = "Silver Ore", qty = 10 },
        { itemID = 2772, name = "Iron Ore", qty = 20 },
    } },
    { id = 248688, short = "Journeyman Textiles", reqLevel = 10, quality = 1, tier = 2, bundles = {
        { itemID = 2592, name = "Wool Cloth", qty = 20 },
        { itemID = 4306, name = "Silk Cloth", qty = 40 },
        { itemID = 2319, name = "Medium Leather", qty = 20 },
    } },
    { id = 248689, short = "Journeyman Curiosities", reqLevel = 10, quality = 1, tier = 2, bundles = {
        { itemID = 11083, name = "Soul Dust", qty = 20 },
        { itemID = 11082, name = "Greater Astral Essence", qty = 4 },
        { itemID = 11138, name = "Small Glowing Shard", qty = 6 },
        { itemID = 11139, name = "Large Glowing Shard", qty = 2 },
    } },
    { id = 248690, short = "Earthly Expert Herbs", reqLevel = 20, quality = 1, tier = 3, bundles = {
        { itemID = 3357, name = "Liferoot", qty = 20 },
        { itemID = 3818, name = "Fadeleaf", qty = 10 },
        { itemID = 3821, name = "Goldthorn", qty = 10 },
        { itemID = 3358, name = "Khadgar's Whisker", qty = 10 },
    } },
    { id = 248691, short = "Flowering Expert Herbs", reqLevel = 20, quality = 1, tier = 3, bundles = {
        { itemID = 3819, name = "Wintersbite", qty = 10 },
        { itemID = 4625, name = "Firebloom", qty = 10 },
        { itemID = 8831, name = "Purple Lotus", qty = 20 },
        { itemID = 8836, name = "Arthas' Tears", qty = 10 },
    } },
    { id = 248692, short = "Expert Ore", reqLevel = 20, quality = 1, tier = 3, bundles = {
        { itemID = 2776, name = "Gold Ore", qty = 10 },
        { itemID = 3858, name = "Mithril Ore", qty = 20 },
    } },
    { id = 248693, short = "Expert Textiles", reqLevel = 20, quality = 1, tier = 3, bundles = {
        { itemID = 4338, name = "Mageweave Cloth", qty = 40 },
        { itemID = 4234, name = "Heavy Leather", qty = 20 },
    } },
    { id = 248694, short = "Expert Curiosities", reqLevel = 20, quality = 1, tier = 3, bundles = {
        { itemID = 11137, name = "Vision Dust", qty = 20 },
        { itemID = 11135, name = "Greater Mystic Essence", qty = 4 },
        { itemID = 11177, name = "Small Radiant Shard", qty = 6 },
        { itemID = 11178, name = "Large Radiant Shard", qty = 2 },
    } },
    { id = 248695, short = "Earthly Artisan Herbs", reqLevel = 35, quality = 1, tier = 4, bundles = {
        { itemID = 13464, name = "Golden Sansam", qty = 10 },
        { itemID = 8838, name = "Sungrass", qty = 20 },
        { itemID = 8839, name = "Blindweed", qty = 10 },
        { itemID = 8845, name = "Ghost Mushroom", qty = 10 },
        { itemID = 8846, name = "Gromsblood", qty = 10 },
    } },
    { id = 248696, short = "Flowering Artisan Herbs", reqLevel = 35, quality = 1, tier = 4, bundles = {
        { itemID = 13463, name = "Dreamfoil", qty = 20 },
        { itemID = 13465, name = "Mountain Silversage", qty = 20 },
        { itemID = 13466, name = "Plaguebloom", qty = 20 },
        { itemID = 13467, name = "Icecap", qty = 20 },
    } },
    { id = 248697, short = "Artisan Ore", reqLevel = 35, quality = 1, tier = 4, bundles = {
        { itemID = 7911, name = "Truesilver Ore", qty = 10 },
        { itemID = 10620, name = "Thorium Ore", qty = 20 },
        { itemID = 11370, name = "Dark Iron Ore", qty = 20 },
    } },
    { id = 248698, short = "Artisan Textiles", reqLevel = 35, quality = 1, tier = 4, bundles = {
        { itemID = 14047, name = "Runecloth", qty = 40 },
        { itemID = 4304, name = "Thick Leather", qty = 20 },
        { itemID = 8170, name = "Rugged Leather", qty = 20 },
    } },
    { id = 248699, short = "Artisan Curiosities", reqLevel = 35, quality = 1, tier = 4, bundles = {
        { itemID = 11176, name = "Dream Dust", qty = 20 },
        { itemID = 11175, name = "Greater Nether Essence", qty = 4 },
        { itemID = 14343, name = "Small Brilliant Shard", qty = 6 },
        { itemID = 14344, name = "Large Brilliant Shard", qty = 2 },
    } },
    { id = 248702, short = "Apprentice Fabrics", reqLevel = 10, quality = 2, tier = 1, bundles = {
        { itemID = 4231, name = "Cured Light Hide", qty = 2 },
        { itemID = 2996, name = "Bolt of Linen Cloth", qty = 20 },
    } },
    { id = 248703, short = "Apprentice Ingots", reqLevel = 10, quality = 2, tier = 1, bundles = {
        { itemID = 2840, name = "Copper Bar", qty = 20 },
        { itemID = 3576, name = "Tin Bar", qty = 20 },
        { itemID = 2841, name = "Bronze Bar", qty = 10 },
    } },
    { id = 248704, short = "Apprentice Parts", reqLevel = 10, quality = 2, tier = 1, bundles = {
        { itemID = 4359, name = "Handful of Copper Bolts", qty = 16 },
        { itemID = 4361, name = "Copper Tube", qty = 16 },
        { itemID = 4363, name = "Copper Modulator", qty = 4 },
    } },
    { id = 248705, short = "Journeyman Fabrics", reqLevel = 10, quality = 2, tier = 2, bundles = {
        { itemID = 2997, name = "Bolt of Woolen Cloth", qty = 6 },
        { itemID = 4305, name = "Bolt of Silk Cloth", qty = 10 },
        { itemID = 4233, name = "Cured Medium Hide", qty = 2 },
    } },
    { id = 248706, short = "Journeyman Ingots", reqLevel = 10, quality = 2, tier = 2, bundles = {
        { itemID = 2842, name = "Silver Bar", qty = 10 },
        { itemID = 3575, name = "Iron Bar", qty = 20 },
    } },
    { id = 248707, short = "Journeyman Parts", reqLevel = 10, quality = 2, tier = 2, bundles = {
        { itemID = 4371, name = "Bronze Tube", qty = 8 },
        { itemID = 4375, name = "Whirring Bronze Gizmo", qty = 7 },
        { itemID = 4382, name = "Bronze Framework", qty = 4 },
        { itemID = 10558, name = "Gold Power Core", qty = 45 },
    } },
    { id = 248708, short = "Expert Fabrics", reqLevel = 20, quality = 2, tier = 3, bundles = {
        { itemID = 4339, name = "Bolt of Mageweave", qty = 8 },
        { itemID = 4236, name = "Cured Heavy Hide", qty = 2 },
    } },
    { id = 248709, short = "Expert Ingots", reqLevel = 20, quality = 2, tier = 3, bundles = {
        { itemID = 3860, name = "Mithril Bar", qty = 20 },
        { itemID = 3859, name = "Steel Bar", qty = 15 },
        { itemID = 3577, name = "Gold Bar", qty = 10 },
    } },
    { id = 248710, short = "Expert Parts", reqLevel = 20, quality = 2, tier = 3, bundles = {
        { itemID = 4387, name = "Iron Strut", qty = 8 },
        { itemID = 10559, name = "Mithril Tube", qty = 5 },
        { itemID = 10560, name = "Unstable Trigger", qty = 12 },
        { itemID = 10561, name = "Mithril Casing", qty = 5 },
    } },
    { id = 248711, short = "Artisan Fabrics", reqLevel = 35, quality = 2, tier = 4, bundles = {
        { itemID = 14048, name = "Bolt of Runecloth", qty = 8 },
        { itemID = 8172, name = "Cured Thick Hide", qty = 2 },
    } },
    { id = 248712, short = "Artisan Ingots", reqLevel = 35, quality = 2, tier = 4, bundles = {
        { itemID = 11371, name = "Dark Iron Bar", qty = 2 },
        { itemID = 6037, name = "Truesilver Bar", qty = 10 },
        { itemID = 12359, name = "Thorium Bar", qty = 20 },
    } },
    { id = 248713, short = "Artisan Parts", reqLevel = 35, quality = 2, tier = 4, bundles = {
        { itemID = 15994, name = "Thorium Widget", qty = 5 },
        { itemID = 18631, name = "Truesilver Transformer", qty = 5 },
        { itemID = 16000, name = "Thorium Tube", qty = 2 },
    } },
}

for _, crate in ipairs(CRATES) do
    crate.name = "Waylaid Crate: " .. crate.short
    crate.favor = (crate.quality == 1 and 5 or 10) * crate.tier
    crate.unconfirmed = crate.tier == 4
end

ns.CRATES = CRATES
ns.CRATE_BY_ID = {}
for _, crate in ipairs(CRATES) do
    ns.CRATE_BY_ID[crate.id] = crate
end
