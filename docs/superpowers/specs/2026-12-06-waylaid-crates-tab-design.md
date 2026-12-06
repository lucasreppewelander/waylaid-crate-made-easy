# Waylaid Crates tab: cheapest path to a Merchant's Favor target

Design for a new feature in the Waylaid Crates Made Easy addon (WoW Forever, interface 16001). Date: 2026-12-06.

## Intent

In WoW Forever you earn Merchant's Favor (currency 3402) by filling Waylaid Crates with a bundle of materials and turning the sealed crate in. The user wants to set a target amount of Favor and be told, without any calculating or guessing, **what to buy on the auction house and what it will cost**. They buy both the empty crates and the materials to fill them.

They want the answer as a few simple **paths**, not a mixed shopping list. Each path is "buy N crates of this one type and enough of this one material to fill them, total cost X". They then pick a path and go shopping for just two things.

Accuracy matters: the numbers should be as close as possible to what the purchase will really cost.

## Goals

- A **"Waylaid Crates" tab** on the auction house window, toggled like the other AH tabs.
- An input for the **target Merchant's Favor** and a Calculate button.
- A list of **paths ranked cheapest first**. Each path uses exactly one crate type and one bundle (fill material).
- Each path shows (layout "grouped by crate", see mockup below):
  - title: crate type and number of crates, plus the total cost
  - line: number of crates to buy × price per crate = crate subtotal
  - line: fill material, quantity to buy × price per unit = fill subtotal
  - Favor you'll get and cost per Favor
  - warnings, such as "only 6 of 10 crates listed on the AH"
  - whether the numbers are an **estimate** or a **live AH price**
- The cheapest path is highlighted in green. The top 3 paths are shown, and the rest are behind "show all".
- Prices use the same coin-icon style as the existing tooltip (`ns.FormatMoney`).

## Non-goals

- Mixing crate types freely. A path uses one crate type and adds a second only when the first runs out on the AH, never more than two.
- Buying anything automatically. The addon only tells you what to buy.
- Counting the bank, or alts' bags.
- Crafting costs. A crafted material, such as Silver Bar, is priced at its AH price; the addon doesn't work out the cost of smelting it yourself.
- Unlabeled "Waylaid Crate" (248549), Sealed crates, Elite crates, the one-time Shipping Label bonus, and the silver payout from turn-ins. None of these go into the math.

## Anti-goals (would make it a failure even if it works)

- Totals that look precise but are badly wrong because they assume every unit costs the lowest listed price.
- A plan that tells you to shop for many different things.
- Treating a crate or material with no price as free.

## How paths are worked out

For every crate type that the character can use, and for every bundle option of that crate:

- `favorPerCrate` comes from the built-in data (see below).
- `cratesNeeded = ceil(target / favorPerCrate)`. Overshooting the target is fine.
- `cratesToBuy = max(cratesNeeded − crates of that type in bags, 0)`
- `materialNeeded = cratesNeeded × bundle quantity`
- `materialToBuy = max(materialNeeded − that material in bags, 0)`
- `cost = cost of buying cratesToBuy crates + cost of buying materialToBuy units of the material`

A path is one crate type with its **cheapest** bundle, measured by the cost to buy for this target. Only that bundle is shown, so each crate type appears at most once in the list.

### Big targets: a second crate type when the first runs out

Targets can be any size, for example 1900 Favor. At that size the first crate type, or its material, often runs out of AH listings.

The user decided: **when the first crate type runs out, the path continues with a second crate type** for the remaining Favor.

- The path buys as many of the first crate type as can actually be bought and filled. The limit is whichever runs out first, the crates or the material, plus what's in your bags.
- The remaining Favor is covered by a second crate type, chosen as the one with the cheapest cost per Favor for that remainder, using its own cheapest bundle and the same buy-up-the-price-levels costing.
- **My call:** at most **two** crate types per path, so a path is at most four things to buy. If both run out, the path is incomplete: it ranks below complete paths and shows "reaches X of Y Favor".
- Each path is still named after its first crate type, so each crate type leads at most one path. A path shows its second crate type as a second group, under a line like "then, when Journeyman Ingots run out:".
- **During estimates:** "runs out" comes from Auctionator's listed count. **During live checks:** it comes from the actual listings. The live check of a two-type path searches all four items.

Paths are dropped when the crate's required level is above the character's level.

**Paths with no price (my call):** a path whose crate or material has no Auctionator price is not hidden and never treated as free. It is listed **below all priced paths** as "no estimate, check live", with a live-check button. That covers crate items that Auctionator's scans never saw.

**Without Auctionator (my call):** every path is listed unpriced, in crate-table order, with a live-check button on each. The tab shows "Install Auctionator for instant estimates". There is no automatic live check of everything, because that would be about 130 throttled searches.

**Incomplete paths (my call):** a path where not enough is listed on the AH, even at higher prices, ranks **below every complete path** and is never the green "cheapest". It shows its partial cost and the "only X of Y listed" warning.

### Accuracy: estimate first, then live AH check

1. **Estimate.** Clicking Calculate ranks all paths straight away using Auctionator's data:
   - The lowest price comes from `Auctionator.API.v1.GetAuctionPriceByItemID`.
   - Auctionator also stores how many were listed on the day of the last scan (`priceData.a[day]` in its database). If that is lower than the number you need, the path shows a warning that not enough may be listed.
   - These paths are marked **estimate**, with a note that the numbers are approximate and may change with how many you need.
2. **Live check.** While the AH is open, the addon then searches the auction house for the crate and the material of the **top ~5 paths**, using `C_AuctionHouse` item and commodity search, as Auctionator does on this client:
   - It works out the real cost by buying up the price levels, cheapest first, until it has enough.
   - Those paths switch to **live AH price** and the list re-ranks.
   - If not enough is listed at any price, it shows "only X of Y listed". The path stays in the list, priced for what is available, and is clearly marked as incomplete.
3. **Manual check.** Any path below the top 5 has a button to live-check it.

Searches must respect the AH's throttle (`C_AuctionHouse` throttling, as Auctionator does it) and must not break Auctionator's own searches or the default AH UI.

## Built-in crate data

The addon ships a data table of the 30 typed Waylaid Crates. It can't read tooltips of crates you don't own, so this data has to be built in. Source: Wowhead tooltip data, fetched 2026-12-06 (raw JSON per item kept locally during research).

Favor per crate (player-reported, not official):
- White (gathered) crates, item quality 1: 5 × tier.
- Green (crafted) crates, item quality 2: 10 × tier.
- Tier: Apprentice = 1, Journeyman = 2, Expert = 3, Artisan = 4.
- Artisan values (20 / 40) are unconfirmed. **My call:** use them, and mark them as unconfirmed in the data so they're easy to fix.

Each bundle needs the **item ID** of its material, not just the name, because prices and AH searches use IDs. The builder looks these up (for example from Wowhead or game data) and bakes them into the table.

| ID | Crate | Req lvl | Favor | Bundles (any one) |
|---|---|---|---|---|
| 248682 | Apprentice Herbs | 10 | 5 | 20 Peacebloom; 20 Silverleaf; 10 Earthroot; 10 Mageroyal; 10 Briarthorn |
| 248683 | Apprentice Ore | 10 | 5 | 20 Copper Ore; 20 Tin Ore |
| 248684 | Apprentice Textiles | 10 | 5 | 40 Linen Cloth; 20 Light Leather |
| 248685 | Apprentice Curiosities | 10 | 5 | 20 Strange Dust; 4 Greater Magic Essence; 6 Small Glimmering Shard; 2 Large Glimmering Shard |
| 248686 | Journeyman Herbs | 10 | 10 | 10 Stranglekelp; 10 Bruiseweed; 10 Wild Steelbloom; 10 Grave Moss; 10 Kingsblood |
| 248687 | Journeyman Ore | 10 | 10 | 10 Silver Ore; 20 Iron Ore |
| 248688 | Journeyman Textiles | 10 | 10 | 20 Wool Cloth; 40 Silk Cloth; 20 Medium Leather |
| 248689 | Journeyman Curiosities | 10 | 10 | 20 Soul Dust; 4 Greater Astral Essence; 6 Small Glowing Shard; 2 Large Glowing Shard |
| 248690 | Earthly Expert Herbs | 20 | 15 | 20 Liferoot; 10 Fadeleaf; 10 Goldthorn; 10 Khadgar's Whisker |
| 248691 | Flowering Expert Herbs | 20 | 15 | 10 Wintersbite; 10 Firebloom; 20 Purple Lotus; 10 Arthas' Tears |
| 248692 | Expert Ore | 20 | 15 | 10 Gold Ore; 20 Mithril Ore |
| 248693 | Expert Textiles | 20 | 15 | 40 Mageweave Cloth; 20 Heavy Leather |
| 248694 | Expert Curiosities | 20 | 15 | 20 Vision Dust; 4 Greater Mystic Essence; 6 Small Radiant Shard; 2 Large Radiant Shard |
| 248695 | Earthly Artisan Herbs | 35 | 20* | 10 Golden Sansam; 20 Sungrass; 10 Blindweed; 10 Ghost Mushroom; 10 Gromsblood |
| 248696 | Flowering Artisan Herbs | 35 | 20* | 20 Dreamfoil; 20 Mountain Silversage; 20 Plaguebloom; 20 Icecap |
| 248697 | Artisan Ore | 35 | 20* | 10 Truesilver Ore; 20 Thorium Ore; 20 Dark Iron Ore |
| 248698 | Artisan Textiles | 35 | 20* | 40 Runecloth; 20 Thick Leather; 20 Rugged Leather |
| 248699 | Artisan Curiosities | 35 | 20* | 20 Dream Dust; 4 Greater Nether Essence; 6 Small Brilliant Shard; 2 Large Brilliant Shard |
| 248702 | Apprentice Fabrics | 10 | 10 | 2 Cured Light Hide; 20 Bolt of Linen Cloth |
| 248703 | Apprentice Ingots | 10 | 10 | 20 Copper Bar; 20 Tin Bar; 10 Bronze Bar |
| 248704 | Apprentice Parts | 10 | 10 | 16 Handful of Copper Bolts; 16 Copper Tube; 4 Copper Modulator |
| 248705 | Journeyman Fabrics | 10 | 20 | 6 Bolt of Woolen Cloth; 10 Bolt of Silk Cloth; 2 Cured Medium Hide |
| 248706 | Journeyman Ingots | 10 | 20 | 10 Silver Bar; 20 Iron Bar |
| 248707 | Journeyman Parts | 10 | 20 | 8 Bronze Tube; 7 Whirring Bronze Gizmo; 4 Bronze Framework; 45 Gold Power Core |
| 248708 | Expert Fabrics | 20 | 30 | 8 Bolt of Mageweave; 2 Cured Heavy Hide |
| 248709 | Expert Ingots | 20 | 30 | 20 Mithril Bar; 15 Steel Bar; 10 Gold Bar |
| 248710 | Expert Parts | 20 | 30 | 8 Iron Strut; 5 Mithril Tube; 12 Unstable Trigger; 5 Mithril Casing |
| 248711 | Artisan Fabrics | 35 | 40* | 8 Bolt of Runecloth; 2 Cured Thick Hide |
| 248712 | Artisan Ingots | 35 | 40* | 2 Dark Iron Bar; 10 Truesilver Bar; 20 Thorium Bar |
| 248713 | Artisan Parts | 35 | 40* | 5 Thorium Widget; 5 Truesilver Transformer; 2 Thorium Tube |

\* unconfirmed

"45 Gold Power Core" is verbatim from the tooltip, even though it looks out of line.

**My call:** the existing tooltip feature keeps reading bundles from the tooltip, so it still works on crates that aren't in this table. The tab uses the table.

## Decisions the user made

- The tab lives on the auction house window and is toggled like the other AH tabs.
- The target is an amount of Merchant's Favor that the user types in. It means **Favor to earn**, not a balance to reach. The Favor you already have is not subtracted, and the tab doesn't read the currency balance.
- The plan shows the cost and the amounts to buy, for both crates and materials.
- Results are **paths**: one crate type and one material each, ranked by cost, grouped by crate as in mockup A. There are few options and no mixed shopping lists.
- Targets can be any size, for example 1900. When a path's crate type runs out on the AH, the path continues with a second crate type.
- When more is needed than is listed at the lowest price, the plan uses the next price up where possible and shows a warning. Where it can't, it says the numbers are approximate and may change with how many you need. Accuracy is the priority.
- The plan uses Auctionator's data.
- The addon is symlinked into the Forever AddOns folder for testing; this is already done.

## Calls I made (the user can override)

- Crates and materials already in your bags count toward the plan and reduce what you buy.
- Paths are hidden when the crate's required level is above your character's level.
- Paths with no price are listed last as "no estimate, check live", not hidden.
- Paths that can't be completed from what's listed rank below all complete paths and are never green.
- Without Auctionator, all paths are listed unpriced with live-check buttons.
- Overshooting the target is allowed.
- Artisan Favor values are 20 and 40, marked unconfirmed.
- The turn-in silver payout is not subtracted.
- The live check covers the top ~5 paths automatically; others are checked by button.
- The top 3 paths are shown, with "show all" for the rest.
- The target is remembered between sessions.

## Constraints

- **Client:** WoW Forever, interface 16001. It uses Auctionator's modern-AH code path (`Source_ModernAH`) and `C_AuctionHouse` (item/commodity searches, browse results). Some globals that other clients have are missing here, for example `GetCoinTextureString`.
- **Auctionator:** optional dependency. Without it, the tab can still run live AH checks, but there are no estimates. It's acceptable to show a message like "Install Auctionator for estimates" and offer live checks only.
- **English client only**, like the rest of the addon.
- **Code layout:** pure logic goes in files that can be tested with `luajit` outside the game, as is done today with `Parse.lua` and `tests/parse_test.lua`. That includes path math, buying up price levels, and the bag subtraction.
- **Packaging:** the release zip and `.pkgmeta` must include any new files.

## Left to the builder

- How the tab is added to the AH frame (for example, how Auctionator adds its own tab, or `LibAHTab` if it's available), and the exact frame layout and sizes, following the mockup.
- How AH searches are queued and throttled, and how results are matched back to paths.
- Exact wording of warnings and labels, in the house style of the existing tooltip.
- Looking up material item IDs and the data file format.

## Mockup

The user chose the "grouped by crate" layout, then asked for single-crate paths:

```
Target Merchant's Favor: [100]  [Calculate]

1  Journeyman Ingots — 5 crates                 2g 61s 00c   (green, live AH price)
     5 crates @ 6s                                    30s
     fill: 50 Silver Bar @ 4s 62c                 2g 31s
     100 Favor · 2s 61c per Favor

2  Apprentice Fabrics — 10 crates               2g 86s 00c   (estimate)
     10 crates @ 4s                                   40s
     fill: 20 Cured Light Hide @ 12s 30c          2g 46s
     only 6 of 10 crates listed on the AH

3  Journeyman Herbs — 10 crates                 3g 96s 00c   (estimate)
     ...
+ 14 more paths (show all)
```
