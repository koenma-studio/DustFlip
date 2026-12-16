<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  <b>World of Warcraft: Forever</b>（1.60.1）用の分解（ディスエンチャント）アドオンです。<br>
  分解で得られる素材の価値より安く出品されている装備をオークションハウスで見つけ、<br>
  キーを押すたびに一件購入、または一個分解します。
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <b>日本語</b>
</p>

<p align="center">
  <b>ダウンロード：</b><a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">マニュアル（英語）</a>
</p>

> **ご注意**：WoW には日本語クライアントがないため、アドオンの表示は英語です。このページのボタン名も、ゲームで見えるとおり英語で書いています。

## 使い方

### オークションハウスで

<img src="docs/images/en/ah-panel.png" width="681" alt="オークションハウスのウィンドウ下の DustFlip タブと、横の DustFlip パネル。ボタン1〜3に番号が付いています">

*画像：英語表示のアドオン（韓国語のゲームクライアント）。アイテム名はゲームが付ける名前なので韓国語のままです。*

1. オークションハウスを開くと、横に DustFlip パネルが開きます。表示されないときは、ウィンドウ下の **[DustFlip]** タブを押します。
2. **[All]** を押します。素材の相場を取得し、分解価値より安い装備（掘り出し物）を一覧にします。
3. **[Open next deal]** を押すと、一覧の一番上の掘り出し物を開きます。ボタンが **Buy 2.50g** に変わり、押すたびにオークションを一件ずつ買います。価格が緑色（購入ルールの範囲内）の掘り出し物だけを開きます。

### バッグで

<img src="docs/images/bag-button.png" width="560" alt="バッグウィンドウの左上にある DustFlip ボタン。ボタン4に番号が付いています">

4. バッグを開くと、横にバッグパネルが開きます。表示されないときは、バッグの左上にある **[DustFlip]** ボタンを押します。

<img src="docs/images/en/bag-panel.png" width="448" alt="バッグの横の DustFlip バッグパネル。ボタン5と6に番号が付いています">

5. **[Queue recs]** を押します。商人に売るより分解したほうが得なアイテムが、すべてキューに入ります。
6. Arcane Salvager を設置してバフを受けます。大きなボタンが **Disenchant (3 queued)** に変わったら、アイテムごとに一回ずつ押します。

### 装備を売るとき

分解しなくても、拾った装備をいくらで売ればよいか DustFlip が教えてくれます。

<img src="docs/images/en/tooltip.png" width="547" alt="アイテムのツールチップの DustFlip 部分。8 が緑の Buy cap の行です">

7. オークションハウスで **[Mats]** を一度押します。素材の相場が保存され、それ以降はどこでもツールチップに DustFlip の値が出ます。
8. 売りたい装備にマウスを乗せます。緑の **Buy cap** は、分解する人がこの値で買っても利益が出る価格です。この値以下で出品すれば、分解する人にとって買う価値があります。商人の買取価格のほうが高ければ、商人に売りましょう。

<img src="docs/images/en/buy-rules.png" width="416" alt="Buy rules ウィンドウ。1〜3 が購入上限を決める三つのルールです">

**Buy cap**（購入上限）は、**[Buy rules]** の三つのルール（画像の 1〜3）をすべて満たすいちばん高い価格です。計算は[マニュアル](docs/MANUAL.md#buy-cap-and-selling-gear)（英語）にあります。

## インストール

- **CurseForge**：[curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **手動**：このリポジトリをダウンロードし（Code → Download ZIP）、中の `DustFlip` フォルダーを `World of Warcraft\_forever_\Interface\AddOns` にコピーして、ゲームを再起動します。

アドオンはゲームクライアントの言語で表示されます。別の言語にするには「Options → AddOns → DustFlip」を開き、右上の **[Language]** を押します。

## その他

- [マニュアル](docs/MANUAL.md)（英語）：全機能、設定、コマンド、値の計算方法
- [変更履歴](CHANGELOG.md)（韓国語） · ライセンス：MIT（[LICENSE](LICENSE)）
