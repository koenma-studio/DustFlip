<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  <b>World of Warcraft: Forever</b>（1.60.1）的附魔分解插件。<br>
  它在拍卖行找出售价低于分解材料价值的装备，<br>
  每按一次键，购买一件拍卖或分解一件物品。
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <b>简体中文</b> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>下载：</b><a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">使用说明（英文）</a>
</p>

## 使用方法

### 在拍卖行

<img src="docs/images/en/ah-panel.png" width="681" alt="拍卖行窗口下方的 DustFlip 标签和旁边的 DustFlip 面板，标出了按钮 1 到 3">

*图片：英文版插件，韩文游戏客户端。数字标出下面各步骤要按的按钮。*

1. 打开拍卖行，旁边会打开 DustFlip 面板。如果没有出现，点击拍卖行窗口下方的 **[DustFlip]** 标签。
2. 点击 **[全部]**：获取材料价格，并列出售价低于分解价值的装备（好货）。
3. 点击 **[打开下个好货]**，打开列表最上面的好货。按钮随后变为 **购买 2.50g**，每按一次买一件拍卖。只会打开价格为绿色（符合购买规则）的好货。

### 在背包旁

<img src="docs/images/bag-button.png" width="560" alt="背包窗口左上角的 DustFlip 按钮，标出了按钮 4">

4. 打开背包，旁边会打开背包面板。如果没有出现，点击背包左上角的 **[DustFlip]** 按钮。

<img src="docs/images/en/bag-panel.png" width="448" alt="背包旁的 DustFlip 背包面板，标出了按钮 5 和 6">

5. 点击 **[添加推荐]**：分解比卖给商人更值钱的物品都会加入队列。
6. 放置奥术回收器并获得增益。大按钮随后变为 **分解（队列 3件）**：每件物品按一次。

### 出售装备时

即使从不分解，DustFlip 也能告诉你拾到的装备该卖多少钱。

<img src="docs/images/en/tooltip.png" width="547" alt="物品提示中的 DustFlip 部分，8 标出绿色的收购上限一行">

7. 在拍卖行点击一次 **[材料]**。材料价格会保存，之后在任何地方，物品提示都会显示 DustFlip 的数值。
8. 将鼠标移到要卖的装备上。绿色的 **收购上限** 是分解者按这个价格买下仍能赚钱的价格。挂在这个价格或更低，分解者就值得买。如果商人收购价更高，就卖给商人。

<img src="docs/images/en/buy-rules.png" width="416" alt="购买规则窗口，1 到 3 标出决定收购上限的三条规则">

收购上限是同时满足 **[购买规则]** 三条规则（图中 1 到 3）的最高价格。计算方法见[使用说明](docs/MANUAL.md#buy-cap-and-selling-gear)（英文）。

## 安装

- **CurseForge**：[curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **手动安装**：下载本仓库（Code → Download ZIP），把其中的 `DustFlip` 文件夹复制到 `World of Warcraft\_forever_\Interface\AddOns`，然后重启游戏。

插件默认使用游戏客户端的语言。要换成其他语言，打开“选项 → 插件 → DustFlip”，点击右上角的 **[语言]**。

## 更多

- [使用说明](docs/MANUAL.md)（英文）：全部功能、设置、命令，以及数值的计算方法
- [更新记录](CHANGELOG.md)（韩文） · 许可证：MIT（[LICENSE](LICENSE)）
