<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  A disenchanting addon for <b>World of Warcraft: Forever</b> (1.60.1).<br>
  It finds gear selling for less than its disenchanted materials are worth,<br>
  then buys or disenchants one item per key press.
</p>

<p align="center">
  <b>English</b> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>Download:</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">Manual</a>
</p>

## How to use

### At the auction house

<img src="docs/images/en/ah-panel.png" width="681" alt="The DustFlip tab under the auction house window and the DustFlip panel beside it, with buttons 1 to 3 marked">

*Korean game client, addon in English: item names come from the game, so they stay Korean.*

1. Open the auction house. The DustFlip panel opens beside it. If it isn't there, press the **[DustFlip]** tab under the window.
2. Press **[All]**. It fetches material prices and lists the gear selling for less than its disenchant value.
3. Press **[Open next deal]** to open the top deal. The button then reads **Buy 2.50g**, and each press buys one auction. Only deals with a green price (within your buy rules) are opened.

### At your bags

<img src="docs/images/bag-button.png" width="560" alt="The bag window with the DustFlip button at its top left, marked 4">

4. Open your bags. The bag panel opens beside them. If it isn't there, press **[DustFlip]** at the top left of the bags.

<img src="docs/images/en/bag-panel.png" width="448" alt="The DustFlip bag panel beside the bags, with buttons 5 and 6 marked">

5. Press **[Queue recs]**. Every item worth more disenchanted than sold to a vendor goes into the queue.
6. Place the Arcane Salvager and get its buff. The big button then reads **Disenchant (3 queued)**: press it once per item.

### Selling gear

Even if you never disenchant, DustFlip can tell you what to ask for the gear you loot.

<img src="docs/images/en/tooltip.png" width="547" alt="The DustFlip part of an item's tooltip; 8 marks the green buy cap line">

7. At the auction house, press **[Mats]** once. The material prices are saved, so from then on item tooltips show DustFlip's values anywhere.
8. Hover over the item you want to sell. The green **Buy cap** is a price a disenchanter can pay and still make a profit. At or below that price, the item is worth buying to disenchant. If a vendor pays more, sell to the vendor.

<img src="docs/images/en/buy-rules.png" width="416" alt="The Buy rules window; 1 to 3 mark the rules that set the buy cap">

The buy cap is the highest price that meets all three rules in **[Buy rules]** (1 to 3 in the picture). The math is in the [manual](docs/MANUAL.md#buy-cap-and-selling-gear).

## Install

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **By hand:** download this repository (Code → Download ZIP), copy its `DustFlip` folder into `World of Warcraft\_forever_\Interface\AddOns`, then restart the game.

The addon uses your game client's language. To pick another, open Options → AddOns → DustFlip and press **[Language]** at the top right.

## More

- [Manual](docs/MANUAL.md): every feature, the settings, the commands and how the values are worked out
- [Changelog](CHANGELOG.md) (Korean) · License: MIT ([LICENSE](LICENSE))
