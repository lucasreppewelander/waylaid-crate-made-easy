# Waylaid Crates Made Easy

A World of Warcraft Forever addon that shows which bundle is cheapest to fill a Waylaid Crate with, and the cheapest way to earn a target amount of Merchant's Favor.

Hover any Waylaid Crate and a block is added to its tooltip. Each bundle the crate accepts gets its own line, showing how many of that item you have in your bags and what the whole bundle costs at the auction house, using [Auctionator](https://www.curseforge.com/wow/addons/auctionator) prices. The cheapest bundle is shown in green.

![Waylaid Crate tooltip with bundle costs, cheapest bundle in green](screenshots/tooltip-prices.png)

## Features

- **Works on every Waylaid Crate.** It reads the bundle list straight from the crate's tooltip, so new crates work without an update.
- **Total cost per bundle:** quantity × Auctionator's latest price.
- **Cost to buy what you're missing:** if you already have some of the item, the line also shows what the rest would cost, for example `1g 20s (81s to buy)`, or `(have all)` when your bags cover the whole bundle.
- **Cheapest bundle in green:** the bundle that costs the least to buy, counting what's in your bags. Bundles without a price are never marked cheapest.
- **Bag count:** how many of each item you already have in your bags (bank not included).
- **"no price"** appears when Auctionator has no scan data for the item, or the game hasn't loaded that item yet. The addon learns item names from Auctionator scans (including the summary-mode full scan), your bags and item tooltips you see, and remembers them between sessions. After a full scan, give it a few seconds to look up names before hovering a crate.
- **Without Auctionator** you still get the bag counts.

![A crate where Auctionator has no prices yet](screenshots/tooltip.png)

## Waylaid Crates tab

Open the auction house and click the **Waylaid Crates** tab. Type how much Merchant's Favor you want to earn and click **Calculate**.

You get a ranked list of **paths**. Each path is one crate type and the one material to fill it with, for example "5 Journeyman Ingots crates + 50 Silver Bar". It shows how many crates and how much material to buy, what each costs, and the total. The cheapest path is green.

- **Bags count.** Crates and materials you already carry reduce what you need to buy.
- **Buy now.** Each path has a **Buy now** button that opens Auctionator's Shopping tab with a search for exactly the crates and materials that path needs.
- **Big targets.** When one crate type runs out on the auction house, the path continues with a second crate type, for example "30 Journeyman Ingots, then 44 Expert Fabrics".
- **Estimate first, then live prices.** The list appears straight away using Auctionator's prices. The addon then searches the auction house for the top 5 paths and recalculates them by buying through the real listings, cheapest first. Prices shown in grey are still estimates and may change with how many you need. **Check live** (top right) prices every path on screen.
- **Warnings.** A path shows "only X of Y listed" when the auction house doesn't have enough, and "reaches X of Y Favor" when it can't reach your target at all. Such paths rank below complete paths.
- **Your level.** Crates you're too low level to fill are left out.
- **Favor values** come from player reports: white crates give 5, 10 or 15 Favor (Apprentice, Journeyman, Expert) and green crates give 10, 20 or 30. Artisan values (20 and 40) aren't confirmed yet.

Without Auctionator the tab still works, but every path needs a **Check live** first.

## Installation

1. **[Download WaylaidCratesMadeEasy.zip](https://github.com/lucasreppewelander/waylaid-crate-made-easy/releases/latest/download/WaylaidCratesMadeEasy.zip)**
2. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with `AddOns/WaylaidCratesMadeEasy/WaylaidCratesMadeEasy.toc`.
3. Restart the game or type `/reload`.

Don't use GitHub's green **Code → Download ZIP** button. It names the folder `waylaid-crate-made-easy-main`, and WoW won't load the addon from a folder with that name.

For prices, install [Auctionator](https://www.curseforge.com/wow/addons/auctionator) and run a scan at the auction house.

If the addon shows as out of date, tick **Load out of date AddOns** on the character select screen. You can also update the `## Interface:` line in `WaylaidCratesMadeEasy.toc` to your client's version. Run `/dump select(4, GetBuildInfo())` in game to find it.

## Limitations

- English game client only. The addon finds the bundle list by the text "Fill the crate with any bundle from the following list:".

## Development

The tooltip parser has tests that run outside the game:

```sh
luajit tests/parse_test.lua
```
