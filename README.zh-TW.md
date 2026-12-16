<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  <b>World of Warcraft: Forever</b>（1.60.1）的附魔分解插件。<br>
  它在拍賣場找出售價低於分解材料價值的裝備，<br>
  每按一次鍵，就購買一件拍賣或分解一件物品。
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <b>繁體中文</b> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>下載：</b><a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">使用說明（英文）</a>
</p>

## 使用方法

### 在拍賣場

<img src="docs/images/en/ah-panel.png" width="681" alt="拍賣場視窗下方的 DustFlip 標籤和旁邊的 DustFlip 面板，標出了按鈕 1 到 3">

*圖片：英文版插件，韓文遊戲用戶端。數字標出下面各步驟要按的按鈕。*

1. 打開拍賣場，旁邊會開啟 DustFlip 面板。如果沒有出現，點擊拍賣場視窗下方的 **[DustFlip]** 標籤。
2. 點擊 **[全部]**：取得材料價格，並列出售價低於分解價值的裝備（好貨）。
3. 點擊 **[開啟下一件]**，開啟清單最上面的好貨。按鈕接著會變成 **購買 2.50g**，每按一次買一件拍賣。只會開啟價格為綠色（符合購買規則）的好貨。

### 在背包旁

<img src="docs/images/bag-button.png" width="560" alt="背包視窗左上角的 DustFlip 按鈕，標出了按鈕 4">

4. 打開背包，旁邊會開啟背包面板。如果沒有出現，點擊背包左上角的 **[DustFlip]** 按鈕。

<img src="docs/images/en/bag-panel.png" width="448" alt="背包旁的 DustFlip 背包面板，標出了按鈕 5 和 6">

5. 點擊 **[加入推薦]**：分解比賣給商人划算的物品都會加入佇列。
6. 放置秘法回收機並取得增益。大按鈕接著會變成 **分解（佇列 3）**：每件物品按一次。

### 出售裝備時

即使從不分解，DustFlip 也能告訴你撿到的裝備該賣多少錢。

<img src="docs/images/en/tooltip.png" width="547" alt="物品提示中的 DustFlip 部分，8 標出綠色的購買上限一行">

7. 在拍賣場點擊一次 **[材料]**。材料價格會儲存，之後在任何地方，物品提示都會顯示 DustFlip 的數值。
8. 將滑鼠移到要賣的裝備上。綠色的 **購買上限** 是分解者以這個價格買下仍能賺錢的價格。掛在這個價格或更低，分解者就值得買。如果商人收購價更高，就賣給商人。

<img src="docs/images/en/buy-rules.png" width="416" alt="購買規則視窗，1 到 3 標出決定購買上限的三條規則">

購買上限是同時符合 **[購買規則]** 三條規則（圖中 1 到 3）的最高價格。計算方法見[使用說明](docs/MANUAL.md#buy-cap-and-selling-gear)（英文）。

## 安裝

- **CurseForge**：[curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **手動安裝**：下載這個儲存庫（Code → Download ZIP），把其中的 `DustFlip` 資料夾複製到 `World of Warcraft\_forever_\Interface\AddOns`，然後重新啟動遊戲。

插件預設使用遊戲用戶端的語言。要換成其他語言，請開啟「選項 → 插件 → DustFlip」，點擊右上角的 **[語言]**。

## 更多

- [使用說明](docs/MANUAL.md)（英文）：所有功能、設定、指令，以及數值的計算方式
- [更新紀錄](CHANGELOG.md)（韓文） · 授權：MIT（[LICENSE](LICENSE)）
