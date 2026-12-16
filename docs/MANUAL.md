# DustFlip manual

Start with [How to use](../README.md#how-to-use) in the README. This manual covers every feature, the install options, key bindings, commands and how the values are worked out. The Korean manual ([MANUAL.ko.md](MANUAL.ko.md)) goes further into each panel.

[Overview](#overview) · [How to use in detail](#how-to-use-in-detail) · [Buy cap and selling gear](#buy-cap-and-selling-gear) · [Selling mats: bait guard](#selling-mats-bait-guard) · [Install](#install) · [Language](#language) · [Key bindings](#key-bindings) · [Commands](#commands) · [How the numbers work](#how-the-numbers-work) · [Blizzard's rules](#blizzards-rules) · [Known limits](#known-limits)

## Overview

- **Disenchant value where you need it:** beside the auction house, beside your bags, in item tooltips and on auction list rows. Values count the Arcane Salvager bonus and the auction house cut (faction 5%, neutral 15%).
- **Finds deals:** [All] fetches material prices, reads every armor and weapon auction of the qualities you pick, and lists the ones selling below their disenchant value. [Deals] scans again with the saved prices. Nothing scans until you press a button; **Auto-scan on open** is off by default.
- **One purchase per key press:** the buy button opens the next deal from the top of the list, then each press buys one auction, and only deals within your buy rules (shown with a green price). Defaults: at most 90% of the value, at least 0.5 gold profit, at most 10 gold per item.
- **One disenchant per key press:** [Queue recs] queues every bag item worth more disenchanted than sold to a vendor. Each press of [Disenchant] (or its key) disenchants the next one.
- **What you paid and what you got:** remembers what you paid for gear at the auction house. This is account-wide, so the price follows items mailed to your enchanter. It shows what each disenchant actually gave, net profit and gold per hour for the session, and a log by date.
- **Material prices over time:** daily candles, a 7-day median, listing counts and a weekday effect, plus a view by hour, all from your own scans. A sudden spike from someone buying out a material is counted near its usual price.
- **Safeguards:** a never-disenchant list. Equipped items are never queued, and items in equipment sets are left out. Items the game refuses to disenchant are remembered.
- **Tips on first use:** the first time you open each panel, callouts point out the buttons to press, in order. [?] on the panel's title bar shows them again.

## How to use in detail

Buy gear for less than its disenchant materials are worth, then disenchant it.

1. **Find deals:** open the auction house. The DustFlip panel sits to the right of it. If you hid it, the **[DustFlip]** tab under the auction house window shows it again. Press **[All]** to fetch material prices and find deals. Once you have prices, **[Deals]** alone scans for deals again. While a scan runs, an orange "AH may lag" shows beside the spinner on the panel: the auction house takes one request at a time, so its own window's searches and purchases may lag or fail until the scan ends. The running scan button reads **[Stop]**; press it to stop. Prices and deals found so far stay.
2. **Arcane Salvager:** if you disenchant under the Arcane Salvager buff, leave **Count Salvager bonus** on (the default). If not, turn it off.
3. **Buy:** a green price means the deal is within your buy rules. Press the buy button, **[Open next deal]**: it opens the next such deal from the top. The button then reads **Buy 2.50g**, and each press buys one auction. When that item is done, it moves on to the next deal. Bind it to a key (see [Key bindings](#key-bindings)).
4. **Fill the queue:** open your bags. The bag panel sits to their left. If you closed it, press **[DustFlip]** at the top left of the bags. **[Queue recs]** queues every item worth more disenchanted than vendored. If you bought on an alt, mail the items to your enchanter; the price paid goes with them.
5. **Disenchant:** place the Arcane Salvager and get its buff, then press **[Disenchant]** once per item. Drag the icon just left of it to an action bar to press it with a key. **Lock without Arcane Salvager buff** stops [Disenchant] while the buff is missing.

![The DustFlip bag panel before and after disenchanting ten items bought at the auction house](images/bag-panel-before-after.png)

*Korean client. **Left:** ten items bought at the auction house, expected to disenchant into 39.52 gold of materials. They cost 31.54 gold. **Right:** after disenchanting them, the materials came to 36.26 gold, a net profit of 4.72 gold. Six of the ten came out below their cost (red) and four above (green), so judge by the batch, not by single items.*

The tips walk through these steps once per panel. To see them again, use **[?]** on a panel's title bar, `/df guide`, or **[Show tips again]** in the options. `/df help` prints these steps in chat, and `/df help all` lists every command.

## Buy cap and selling gear

![The Buy rules window: the lowest result of rules 1 to 3 is the buy cap](images/en/buy-rules.png)

The **Buy cap** is the most the buy button pays for an item it opens itself (deals you click are bought whenever they cost less than their value). It is the lowest of three numbers, one per rule in **[Buy rules]**, the window behind the button at the bottom right of the auction house panel:

1. disenchant value × the cap % (default 90%)
2. disenchant value − the minimum profit (default 0.50 gold)
3. the max per item (default 10 gold). For no limit, raise it past 500 gold to "no limit" in the window, or type `/df max 0`.

With the rules in the picture (93%, 0.50 gold, 16 gold), a value of 1.00 gold gives a buy cap of 0.50 gold (rule 2), 4.00 gold gives 3.50 gold (rule 2) and 15.00 gold gives 13.95 gold (rule 1). The window shows the same example under the rules.

- **Minimum profit and minimum salvager profit are one setting.** With **Count Salvager bonus** on, the value includes the Arcane Salvager bonus and the rules read "Cap: % of salvager value" and "Min salvager profit". With it off they read "Cap: % of value" and "Min profit".
- **Disenchant value:** for each material, chance × average count × price, added up, then × (1 − auction house cut). The price follows your price basis (the lowest price, or the cheapest 10% or 20%). See [How the numbers work](#how-the-numbers-work).
- **Where it shows:** every item tooltip (bags, auction house, chat links) has a DustFlip part with "Disenchant value (… · no buff)" and the green **Buy cap** line. With the Arcane Salvager bonus counted, one more value line shows it. Deal tooltips on the panel show the buy cap and which rule set it.
- **It needs material prices:** open the auction house once and press **[Mats]**, or turn on **Auto-scan on open**. Prices are saved, so tooltips work away from the auction house too.

**Selling gear.** At or below the buy cap, an item is worth buying to disenchant: a disenchanter who pays the cap still keeps the minimum profit. Above the disenchant value, no disenchanter buys it. If a vendor pays more, sell to the vendor. The tooltip follows your own settings, so take it as a guide.

## Selling mats: bait guard

When you put a mat into the auction house's Sell tab, the price box is filled with the cheapest listing. If someone has listed 1 unit far below the market (bait), your stack goes up at that price and sells cheap.

- If the unit price is below this auction house's scanned lowest price (24-hour median) by the threshold (50% by default) or more, DustFlip covers the post button with a red box ("Bait? · 3s") for 3 seconds, so clicks don't post. Hover the box for the price, the scanned lowest price, how much lower it is and the threshold.
- Editing the price releases it at once. After 3 seconds you can post at that price. The next stack you put in is held again.
- Only mats you scanned with [Mats] in the last 24 hours are checked. Other items and gear are not.
- Turn it off or set the threshold with [-] [+] (10-90%, 5% steps) in the second row of the **Materials to scan** window (the gear left of [Mats]), or under **Selling mats** at the top of the options window (`/df options`). A higher threshold holds only deep bait; a lower one also holds more often when prices really fall within a day.

## Install

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **By hand:** copy the `DustFlip` folder into `World of Warcraft\_forever_\Interface\AddOns`. If an old `DisenchantHelper` folder is there, delete it (its settings don't carry over).
- **From this repository (Windows):** double-click `tools\install.cmd`. It finds the Forever folder and copies `DustFlip` there; run it again to update. `tools\uninstall.cmd` removes only the addon folder and keeps your settings. Options, typed in a terminal:
  - `-ResetSettings`: also deletes saved settings, the queue, the never list, sessions, the log and prices paid. Works only with the game closed.
  - `-AddOnsPath "<path>"`: gives the `Interface\AddOns` folder when it can't be found.

If the game is running, restart it after a first install. After an update, `/reload` is enough, unless files were added or the `.toc` changed.

## Language

DustFlip uses your game client's language. To change it, open Options → AddOns → DustFlip, press **[Language]** at the top right and pick one, or type `/df lang` with a code (`/df lang auto` follows the client again). DustFlip then asks to reload the UI. Item names come from the game, so they stay in the client's language. Quality names (Uncommon, Rare, Epic) follow the language you pick.

## Key bindings

Bind them in Options → Keybindings → AddOns → DustFlip:

- Disenchant queue: next item
- Auction house: buy next deal
- Auction house: skip to the next deal

The disenchant key works with the bag panel closed. To put it on an action bar, drag the icon left of [Disenchant] there (it creates the macro `DustFlip`). The crate icon left of that does the same for [Queue recs] (macro `DustFlip Add`). If a key won't bind, make a macro: `/click DustFlipDEButton` (disenchant), `/click DustFlipAddButton` (queue), `/click DustFlipBuyButton` (buy), `/click DustFlipSkipButton` (skip).

## Commands

If `/df` clashes with another addon, use `/dflip` or `/dustflip`.

| Command | What it does |
|---|---|
| `/df` | Show or hide the bag panel |
| `/df ah` | Show or hide the auction house panel |
| `/df help` · `/df help all` | The steps in short · every command |
| `/df guide` | Show the tips again |
| `/df scan` · `/df scan mats` · `/df scan all` · `/df scan stop` | [Deals] · [Mats] · [All] · stop |
| `/df rules` | Show the buy rules (at the auction house: the [Buy rules] window) |
| `/df cap 90` · `/df minprofit 0.5` · `/df max 10` | Buy cap in % of the value · minimum profit in gold · most per item in gold (0 = no limit) |
| `/df price min\|10\|20` | Price basis: lowest, lowest 10% (default), lowest 20% |
| `/df salv on\|off` · `/df sell faction\|neutral` | Count the Arcane Salvager bonus · which auction house cut to count (5% / 15%) |
| `/df log` · `/df stats` | Disenchant log by date · this session's net profit and gold per hour |
| `/df trend [material]` | Material price trend window |
| `/df protect [item]` | Never disenchant an item (no item: open the list) |
| `/df options` · `/df lang en` | Options · language |

`/df help all` lists every command in the game.

## How the numbers work

- **Expected value** = Σ chance × (average count + Arcane Salvager bonus) × material price × (1 − auction house cut). The chances follow the classic disenchant table (item-level bands from the game's own data), corrected for item level 56 and up from 1,707 logged disenchants. Green weapons of item level 21–30 give Greater Magic Essence, not Astral Essence (logged disenchants, v0.6.20). Rare items give one shard, except at item level 5–20, where they give the same results as green items (Wowhead's WoW Forever data, v0.6.21). Epic items of item level 56 and up give a Nexus Crystal 75–80% of the time and 2–4 Large Brilliant Shards otherwise. Epics from Hyjal Summit and The Barrow Deeps also give one Malleable Essence of Nature (95%) (Wowhead's WoW Forever data, v0.6.22). The Arcane Salvager bonus (at most one more dust or essence, 0.5 on average) was measured over 1,772.
- **Material prices** come only from DustFlip's own scans of your auction house, not from other addons or websites. The price basis is the lowest price, or the average of the cheapest 10% or 20% of listings (default: 10%). Your own listings are left out. A material with no listings keeps its last price and is marked as old. A sudden price spike from hoarding counts near the usual price. To turn that off, clear **Count spiking mats lower** at the top of the material picker (the gear left of **[Mats]**), clear "Count price spikes near the usual price" in the options, or type `/df spike off`. All three are one setting. Off, a spiking material counts at its auction house price.
- **Buy cap** = the lowest of value × 90%, value − 0.5 gold, and 10 gold. These defaults come from the author's log of 4,325 purchases (December 9–15, 2026): items bought above 94% of their value broke even or lost money, and items expected to earn under 0.3 gold lost money overall. Change them in [Buy rules]. See [Buy cap and selling gear](#buy-cap-and-selling-gear).
- **Net profit** = what a bought item's materials were worth − what you paid. Items you got yourself count toward the results but not toward net profit. A `~` means an estimated price paid is included.
- **Gold per hour** = the session's net profit ÷ the session's time. A session starts with your first disenchant, and a 30-minute break starts a new one.

The Korean manual ([MANUAL.ko.md](MANUAL.ko.md#계산-방식)) has the full calculation.

## Blizzard's rules

The game allows one purchase or one disenchant per click or key press, and DustFlip stays inside that: one press, one action, nothing in combat. Software that repeats key presses for you can get your account banned.

## Known limits

- The auction house takes one request at a time, for all addons. While DustFlip scans, the auction house window's own searches and purchases may lag or fail. The panel shows "AH may lag" beside its spinner meanwhile. The running scan button's **[Stop]**, or `/df scan stop`, ends the scan.
- With bag addons (Bagnon, ArkInventory and others), the bag panel may not dock beside the bags. Open it with `/df`. Queue marks on bag slots show only in the default bags.
- [Disenchant] hides in combat (a Blizzard rule) and comes back afterwards.
- Prices are only as fresh as your last scan. Hold Shift over an item tooltip to see when they were seen.
- Made for World of Warcraft: Forever 1.60.1 only. Other versions of the game are not supported.

## More

- Changes by version (Korean): [CHANGELOG.md](../CHANGELOG.md)
- License: MIT ([LICENSE](../LICENSE)).
- Tests: `lua tests/run.lua` and `lua tests/overlay.lua` (Lua 5.1) from the repository root. Lint: `luacheck DustFlip`.
