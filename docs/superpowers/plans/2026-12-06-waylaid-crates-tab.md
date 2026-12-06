# Waylaid Crates Tab Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a "Waylaid Crates" tab to the auction house. You type a Merchant's Favor target, and it ranks "paths" (one crate type and one fill material, with a second crate type when the first runs out), priced from Auctionator estimates and then refined with live AH listings.

**Architecture:** Pure Lua modules hold the crate data and all the math: price-level buying, bag subtraction, path building and ranking. They are tested with `luajit` outside the game, like `Parse.lua` today. Thin WoW-facing modules feed them prices: Auctionator estimates, and live `C_AuctionHouse` searches through a throttled queue. The UI module registers the AH tab (through Auctionator's `LibAHTab` when present) and renders paths.

**Tech Stack:** WoW Forever Lua (interface 16001), `C_AuctionHouse`, Auctionator API v1 plus `Auctionator.Database:GetPriceHistory`, `LibAHTab-1-0` via `LibStub` (bundled in Auctionator), and luajit for tests.

**Spec:** `docs/superpowers/specs/2026-12-06-waylaid-crates-tab-design.md`

## Global Constraints

- Client is WoW Forever, interface `16001`. `GetCoinTextureString` doesn't exist; use `ns.FormatMoney`.
- Auctionator is an optional dependency. Everything must load and work without it (no estimates, live checks only).
- English client only.
- Favor per crate: quality 1 (white) = 5 × tier; quality 2 (green) = 10 × tier; tier Apprentice 1, Journeyman 2, Expert 3, Artisan 4. Artisan values are marked `unconfirmed = true`.
- The target means Favor to **earn**. Never read or subtract the currency balance.
- At most **two** crate types per path.
- Ranking: complete paths by total cost, ascending. Then incomplete paths, by Favor reached descending, then cost. Then no-price paths. Only the first complete path is green.
- The top **3** paths are shown, with "show all" for the rest. The top **5** are live-checked automatically when Calculate is clicked with the AH open.
- Bags count (`GetItemCount(id)`, bags only) for both crates and materials.
- Paths are hidden when the crate's required level is above `UnitLevel("player")`.
- Pure modules (`Data.lua`, `Planner.lua`) must not call any WoW API, so `luajit tests/*.lua` runs them.
- `.pkgmeta` already ignores `tests`, `screenshots`, `docs`. New addon files must be listed in the `.toc`.
- Don't copy Auctionator code; its license is "All Rights Reserved". Calling its public objects at runtime is fine.

## Review Focus

1. **Bad target input** (empty, 0, negative, decimals, letters, a huge number like 99999). Expect a short message for invalid input. Decimals round up. A huge target still works, with incomplete paths.
2. **A 1900-Favor target with thin supply.** Expect two-leg paths, and incomplete paths ranked below complete ones and never green. Covered by tests in Task 3.
3. **Crates that Auctionator has never seen** (no price at all). They must appear as "no estimate, check live", never as free and never hidden. Covered by tests in Task 3.
4. **Closing the AH, or switching tabs, during live checks.** The queue must stop, leave no Lua errors, and not trap Auctionator's own searches. Manual check in Task 5.
5. **Item-type search results for stackable crates.** Make sure `buyoutAmount` is treated as the per-unit price. Verify in game by comparing against the AH's own Buy screen for one crate (Task 4, step 6). If it turns out to be the stack total, divide by `quantity`.

---

### Task 1: Built-in crate data

**Files:**
- Create: `Data.lua`
- Create: `tests/data_test.lua`
- Modify: `WaylaidCratesMadeEasy.toc` (add `Data.lua` after `Parse.lua`)

**Interfaces:**
- Produces: `ns.CRATES`, an array of 30 entries `{ id=number, name=string ("Waylaid Crate: Apprentice Herbs"), short=string ("Apprentice Herbs"), reqLevel=number, quality=1|2, tier=1..4, favor=number, unconfirmed=boolean, bundles={ {itemID=number, name=string, qty=number}, ... } }`, in the same order as the spec table.
- Produces: `ns.CRATE_BY_ID[id]` → entry.

- [ ] **Step 1: Write the failing test.** In `tests/data_test.lua`:
  - load `Parse.lua` and `Data.lua` with the same `ns` (same pattern as `tests/parse_test.lua`)
  - assert `#ns.CRATES == 30`
  - for each crate, assert `favor == (quality == 1 and 5 or 10) * tier`, and `unconfirmed == (tier == 4)`
  - assert every bundle has `itemID > 0` and `qty > 0`
  - spot checks:
    - `CRATE_BY_ID[248706]` (Journeyman Ingots) has favor 20, with bundles Silver Bar 2842 ×10 and Iron Bar ×20
    - `CRATE_BY_ID[248682]` has 5 bundles, the first being Peacebloom 2447 ×20
    - `CRATE_BY_ID[248707]` contains Gold Power Core 10558 ×45
    - `CRATE_BY_ID[248712]` contains Thorium Bar 12359 ×20
- [ ] **Step 2: Run** `luajit tests/data_test.lua`. Expected: it fails (cannot open `Data.lua`).
- [ ] **Step 3: Create `Data.lua`.** Generate it from the spec table plus the name→ID lookup already produced at `scratchpad/tools/ids.tsv`: 96 bundles, all resolved from the addon's learned names, spot-checked against known IDs. Set `tier` from the name word (Apprentice/Journeyman/Expert/Artisan), `quality` 1 for IDs 248682–248699 and 2 for 248702–248713, and compute `favor` and `unconfirmed` from them. Keep `short` as the name without the `"Waylaid Crate: "` prefix.
- [ ] **Step 4: Run** `luajit tests/data_test.lua && luajit tests/parse_test.lua`. Expected: all PASS.
- [ ] **Step 5: Commit** with message "Add built-in Waylaid Crate data".

### Task 2: Buying up price levels

**Files:**
- Create: `Planner.lua`
- Create: `tests/planner_test.lua`
- Modify: `WaylaidCratesMadeEasy.toc` (add `Planner.lua` after `Data.lua`)

**Interfaces:**
- Produces: `ns.BuyFromLevels(levels, need) -> cost:number, got:number`. `levels` is an array of `{price=copper per unit, qty=number}` sorted by price ascending. `qty` may be `math.huge` for "unknown, assume enough". The function buys the cheapest levels first until `got == need` or the levels run out. `need <= 0` → `0, 0`. Empty `levels` → `0, 0`.

- [ ] **Step 1: Write failing tests** in `tests/planner_test.lua` (same loader pattern):
  - `BuyFromLevels({{price=10,qty=3},{price=15,qty=5}}, 5)` → `60, 5`
  - `BuyFromLevels({{price=10,qty=3}}, 5)` → `30, 3`
  - `BuyFromLevels({{price=7,qty=math.huge}}, 40)` → `280, 40`
  - `BuyFromLevels({}, 4)` → `0, 0`
  - `BuyFromLevels({{price=10,qty=3}}, 0)` → `0, 0`
- [ ] **Step 2: Run** `luajit tests/planner_test.lua`. Expected: FAIL, `BuyFromLevels` is nil.
- [ ] **Step 3: Implement** `ns.BuyFromLevels` in `Planner.lua`.
- [ ] **Step 4: Run** `luajit tests/planner_test.lua`. Expected: PASS.
- [ ] **Step 5: Commit** with message "Add price-level buying".

### Task 3: Path planner

**Files:**
- Modify: `Planner.lua`
- Modify: `tests/planner_test.lua`

**Interfaces:**
- Consumes: `ns.CRATES` (Task 1), `ns.BuyFromLevels` (Task 2).
- Produces: `ns.PlanPaths(opts) -> paths`, where `opts` is:
  - `target`: integer > 0
  - `level`: player level
  - `crates`: defaults to `ns.CRATES`
  - `levelsFor(itemID) -> levels|nil, isLive:boolean`. nil means no price at all.
  - `owned(itemID) -> number`
- Each `path` is:
  - `firstCrateID`
  - `status`: `"complete"|"incomplete"|"noprice"`
  - `cost`: copper, or nil when noprice
  - `favor`: Favor reached
  - `live`: true when every item in the path was priced from live levels
  - `cheapest`: true only on the first complete path
  - `legs`: an array of 1–2 legs. Each leg is `{ crate=entry, bundle=bundle, crates=number (filled), cratesToBuy, crateCost, crateGot, matToBuy, matCost, matGot, favor }`
- `paths` is sorted by the Global Constraints ranking. There is one path per usable crate type, keyed by its first crate.

Algorithm (not determined by the signature alone):

```
for each crate C with reqLevel <= level:
  if levelsFor(C.id) is nil or every bundle's levelsFor(item) is nil → noprice path (legs = {C with its first bundle, no costs})
  leg1 = best option of C for target T:
     for each bundle B with levels: n = ceil(T / C.favor)
        crateGot via BuyFromLevels(crateLevels, max(n - owned(C.id), 0)) ; matGot likewise for n*B.qty - owned(B.itemID)
        fillable = min(owned(C)+crateGot, floor((owned(B)+matGot) / B.qty))  -- capped at n
     pick a complete bundle (fillable == n) with lowest cost; else the bundle with max fillable (tie → lower cost),
     and re-cost that bundle for exactly `fillable` crates (don't pay for unusable extras)
  if leg1 complete → path complete
  elseif leg1.crates == 0 → path incomplete, favor 0
  else R = T - leg1.crates * C.favor
       leg2 = over every other usable crate D ≠ C: best option of D for R (same rule)
       choose complete D with lowest cost; else D with max favor reached
       path complete iff leg2 complete
```

- [ ] **Step 1: Write failing tests.** They use a tiny fake `crates` list and fake `levelsFor`/`owned`:
  - **single complete path:** target 100, crate favor 20, crate price 6s with unlimited supply, material 10/crate at 4s 62c unlimited → 1 leg, 5 crates, cost `5*600 + 50*462`, status complete, cheapest true
  - **overshoot:** target 25, favor 20 → 2 crates, favor 40
  - **bags reduce buying:** own 2 crates and 15 material → `cratesToBuy == 3`, `matToBuy == 35`
  - **cheapest bundle chosen:** two bundles, 10×5c and 20×1c → picks the 20×1c one
  - **level filter:** a crate with reqLevel 35 at level 20 → no path for it
  - **no price:** a crate whose `levelsFor` returns nil → status noprice, sorted after priced ones, never cheapest
  - **second crate type:** target 1900. Crate A has favor 20, only 30 listed (no bags), cheap. Crate B has favor 30 with unlimited supply. The A-first path has 2 legs: leg1 30 A crates (600 Favor), leg2 44 B crates (1320 Favor, 1920 ≥ 1300 remaining). Status complete.
  - **incomplete ranks last among priced:** both types limited so the total < target → status incomplete, favor reached reported, ranked below every complete path even when its cost is lower, and cheapest false
  - **live flag:** `live == true` only when `levelsFor` returned `isLive = true` for every item in the path
- [ ] **Step 2: Run** `luajit tests/planner_test.lua`. Expected: the new tests FAIL (`PlanPaths` is nil).
- [ ] **Step 3: Implement** `ns.PlanPaths` as above.
- [ ] **Step 4: Run** `luajit tests/planner_test.lua && luajit tests/data_test.lua && luajit tests/parse_test.lua`. Expected: all PASS.
- [ ] **Step 5: Commit** with message "Add Merchant's Favor path planner".

### Task 4: Price sources (Auctionator estimates and live AH search)

**Files:**
- Modify: `Planner.lua` (pure helper)
- Modify: `tests/planner_test.lua`
- Create: `Market.lua` (WoW-facing)
- Modify: `WaylaidCratesMadeEasy.lua` (export `GetPrice` as `ns.GetAuctionatorPrice`)
- Modify: `WaylaidCratesMadeEasy.toc` (add `Market.lua`)

**Interfaces:**
- Produces (pure): `ns.EstimateLevels(price, available) -> levels|nil`. nil when price is nil. Otherwise `{{price=price, qty=available or math.huge}}`; if `available` is 0 or nil, use `math.huge`, since a scanned price exists.
- Produces (WoW):
  - `ns.Market.LevelsFor(itemID) -> levels|nil, isLive`. Returns live levels if a live result for that item exists from this AH session, otherwise the estimate. The estimate uses `ns.GetAuctionatorPrice(id)` and `Auctionator.Database:GetPriceHistory(tostring(id))[1].available` (pcall-guarded).
  - `ns.Market.CheckLive(itemIDs, onDone)`: queues live searches for items not yet live-checked this session and calls `onDone()` when all have finished.
  - `ns.Market.Reset()`: clears live results and the queue. Call it on `AUCTION_HOUSE_CLOSED`.
- Live search, for each item in turn:
  - wait for `C_AuctionHouse.IsThrottledMessageSystemReady()`
  - make sure `C_AuctionHouse.GetItemKeyInfo(C_AuctionHouse.MakeItemKey(id))` is non-nil; if not, retry on the next frame, up to 2s, then skip the item
  - `C_AuctionHouse.SendSearchQuery(itemKey, {{sortOrder=Enum.AuctionHouseSortOrder.Price, reverseSort=false}}, true)`
  - listen for `COMMODITY_SEARCH_RESULTS_UPDATED(itemID)` or `ITEM_SEARCH_RESULTS_UPDATED(itemKey)` matching this item
  - build levels from `GetCommoditySearchResultInfo(id, i)` (`unitPrice`, `quantity`) or from `GetItemSearchResultInfo(itemKey, i)` (`buyoutAmount` per unit, `quantity`; skip entries without a buyout or with `containsOwnerItem`)
  - merge equal prices and sort ascending
  - zero results → `levels = {}`, live, which the planner treats as nothing listed
  - time out after 5s per item and keep the estimate

- [ ] **Step 1: Write failing tests** for `EstimateLevels`:
  - `(nil, 5)` → nil
  - `(100, 7)` → `{{price=100, qty=7}}`
  - `(100, nil)` → qty `math.huge`
  - `(100, 0)` → qty `math.huge`
- [ ] **Step 2: Run** `luajit tests/planner_test.lua`. Expected: FAIL.
- [ ] **Step 3: Implement** `ns.EstimateLevels`. Run the tests: PASS.
- [ ] **Step 4: Implement `Market.lua`** as specified above. Also export `ns.GetAuctionatorPrice = GetPrice` from `WaylaidCratesMadeEasy.lua`.
- [ ] **Step 5: Syntax/global check:** `luajit -bl Market.lua` compiles. The global listing (`luajit -bl Market.lua | grep -oE 'G(GET|SET).*"[A-Za-z_]+"'`) shows only WoW API names, `Auctionator`, `Enum` and `C_*`.
- [ ] **Step 6: In-game check** (after Task 5 adds the UI). For one crate, compare the live level price against the AH's own Buy screen. They must match per unit; if not, divide `buyoutAmount` by `quantity`.
- [ ] **Step 7: Commit** with message "Add Auctionator estimates and live AH listings".

### Task 5: The AH tab UI

**Files:**
- Create: `Tab.lua`
- Modify: `WaylaidCratesMadeEasy.toc` (add `Tab.lua` last; add `WaylaidCratesMadeEasyDB.target` use, same SavedVariables)

**Interfaces:**
- Consumes: `ns.PlanPaths`, `ns.Market.LevelsFor`, `ns.Market.CheckLive`, `ns.Market.Reset`, `ns.FormatMoney`, `ns.CRATE_BY_ID`.

Behavior:
- **Creating the tab:** on the first `AUCTION_HOUSE_SHOW`, create the content frame parented to `AuctionHouseFrame`, filling the area under the tabs. Then:
  - if `LibStub and LibStub("LibAHTab-1-0", true)`, call `CreateTab("WaylaidCrates", frame, "Waylaid Crates")`
  - otherwise make a toggle button anchored to the right of the last `AuctionHouseFrame.Tabs` entry that shows/hides the frame, and hide the frame on `AuctionHouseFrame:SetDisplayMode` via `hooksecurefunc`
- **Header:**
  - "Target Merchant's Favor:" with an EditBox (numeric, prefilled from `DB.target`, default 100) and a "Calculate" button. Enter also calculates.
  - Invalid input (empty, ≤ 0, or not a number) → status text "Enter how much Merchant's Favor you want to earn." Decimals round up.
- **When you calculate:** save `DB.target`, run `PlanPaths` with `levelsFor = ns.Market.LevelsFor`, `owned = GetItemCount`, `level = UnitLevel("player")`, then render. After that, `CheckLive` the item IDs of the first 5 priced paths, then re-plan and re-render.
- **Status line:** shows "Checking live prices… (n left)" while checks run, and is empty when done.
- **Each path** is a block in a scroll frame:
  - **Title row:** rank, the first crate's `short` and crate count (for example "Journeyman Ingots — 5 crates"; for two legs, ", then Expert Fabrics — 44 crates"), with the total on the right. Green when `cheapest`.
  - **Per leg:** "N crates @ unit" and its subtotal, then "fill: M <material> @ unit" and its subtotal. If bags covered some, add "(K in bags)" in grey. Unit price is `cost / toBuy`, rounded.
  - **Before leg 2:** the line "then, when <first short> run out:".
  - **Summary line:** "<favor> Favor · <cost per Favor> per Favor", plus "live AH price" or "estimate — approximate, may change with how many you need".
  - **Warnings, in orange:** incomplete → "reaches X of Y Favor — not enough listed"; any leg with `crateGot`/`matGot` below what it needed → "only X of Y <name> listed".
  - **No price** → "no estimate, check live" with a "Check live" button.
  - **Not live yet:** a "Check live" button that calls `CheckLive` for that path's items and then re-renders.
  - Unconfirmed Artisan favor → "(Favor value unconfirmed)" in grey.
- **Show all:** the first 3 paths are shown, then a "Show all (N more)" button that expands the list.
- **Without Auctionator:** a top note "Install Auctionator for instant estimates." The list shows every usable crate as noprice with "Check live".
- **AUCTION_HOUSE_CLOSED:** call `ns.Market.Reset()`.

- [ ] **Step 1: Implement `Tab.lua`** as above.
- [ ] **Step 2: Syntax/global check:** `luajit -bl Tab.lua` compiles, and the global list shows only WoW API, frame templates, `LibStub`, `AuctionHouseFrame` and `hooksecurefunc`.
- [ ] **Step 3: Run all tests** with `for t in tests/*_test.lua; do luajit $t || exit 1; done`. Expected: all PASS.
- [ ] **Step 4: In-game check by the user.** The addon is already symlinked. `/reload` at the AH, then:
  - the tab appears and toggles
  - target 100 gives ranked paths
  - the live checks finish
  - 1900 shows two-leg and incomplete paths correctly
  - closing the AH mid-check gives no errors
  - this covers Review Focus 1, 4 and 5
- [ ] **Step 5: Commit** with message "Add Waylaid Crates auction house tab".

### Task 6: Docs and version

**Files:**
- Modify: `README.md` (new section "Waylaid Crates tab" with what it does and its accuracy notes)
- Modify: `CHANGELOG.md` (v1.1.0 entry)
- Modify: `WaylaidCratesMadeEasy.toc` (`## Version: 1.1.0`)

- [ ] **Step 1: Update the README and CHANGELOG** in the existing house style.
- [ ] **Step 2: Bump the version** to 1.1.0.
- [ ] **Step 3: Commit** with message "Document the Waylaid Crates tab, version 1.1.0". Don't push or release until the user has tested in game and asked for it.
