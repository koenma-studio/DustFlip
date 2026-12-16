<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  Un addon di disincantamento per <b>World of Warcraft: Forever</b> (1.60.1).<br>
  Trova l'equipaggiamento in vendita a meno del valore dei suoi materiali disincantati,<br>
  poi compra o disincanta un oggetto a ogni pressione di tasto.
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <b>Italiano</b> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>Download:</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">Manuale (inglese)</a>
</p>

## Come si usa

### Alla Casa d'Aste

<img src="docs/images/en/ah-panel.png" width="681" alt="La scheda DustFlip sotto la Casa d'Aste e il pannello di DustFlip accanto, con i pulsanti da 1 a 3">

*Immagini: l'addon in inglese in un client di gioco coreano. I numeri indicano i pulsanti dei passi qui sotto.*

1. Apri la Casa d'Aste. Accanto si apre il pannello di DustFlip. Se non c'è, premi la scheda **[DustFlip]** sotto la finestra.
2. Premi **[Tutto]**. Recupera i prezzi dei materiali ed elenca l'equipaggiamento che costa meno del suo valore di disincantamento.
3. Premi **[Apri prossimo]** per aprire il primo affare. Poi il pulsante mostra **Compra 2.50g** e ogni pressione compra un'asta. Si aprono solo gli affari con il prezzo verde (entro le tue regole di acquisto).

### Alle borse

<img src="docs/images/bag-button.png" width="560" alt="La finestra delle borse con il pulsante DustFlip in alto a sinistra, con il 4">

4. Apri le borse. Accanto si apre il pannello borse. Se non c'è, premi **[DustFlip]** in alto a sinistra delle borse.

<img src="docs/images/en/bag-panel.png" width="448" alt="Il pannello borse di DustFlip accanto alle borse, con i pulsanti 5 e 6">

5. Premi **[Riempi coda]**. Ogni oggetto che vale di più disincantato che venduto al mercante entra in coda.
6. Piazza l'Arcane Salvager e prendi il suo beneficio. Poi il pulsante grande mostra **Disincanta (3 in coda)**: premilo una volta per oggetto.

### Quando vendi l'equipaggiamento

Anche se non disincanti mai, DustFlip ti dice quanto chiedere per l'equipaggiamento che trovi.

<img src="docs/images/en/tooltip.png" width="547" alt="La parte di DustFlip nel tooltip di un oggetto; 8 indica la riga verde del tetto d'acquisto">

7. Alla Casa d'Aste, premi una volta **[Prezzi]**. I prezzi dei materiali vengono salvati, così da quel momento i tooltip mostrano i valori di DustFlip ovunque.
8. Passa il mouse sull'oggetto da vendere. La riga verde **Tetto acquisto** è un prezzo a cui chi disincanta guadagna ancora. A quel prezzo o meno, conviene comprarlo per disincantarlo. Se un mercante paga di più, vendi al mercante.

<img src="docs/images/en/buy-rules.png" width="416" alt="La finestra delle regole d'acquisto; da 1 a 3 le regole che fissano il tetto d'acquisto">

Il tetto d'acquisto è il prezzo più alto che rispetta tutte e tre le regole in **[Regole]** (da 1 a 3 nell'immagine). Il calcolo è nel [manuale](docs/MANUAL.md#buy-cap-and-selling-gear) (inglese).

## Installazione

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **A mano:** scarica questo repository (Code → Download ZIP), copia la sua cartella `DustFlip` in `World of Warcraft\_forever_\Interface\AddOns` e riavvia il gioco.

L'addon usa la lingua del client di gioco. Per sceglierne un'altra, apri Opzioni → AddOn → DustFlip e premi **[Lingua]** in alto a destra.

## Altro

- [Manuale](docs/MANUAL.md) (inglese): tutte le funzioni, le impostazioni, i comandi e come si calcolano i valori
- [Modifiche](CHANGELOG.md) (coreano) · Licenza: MIT ([LICENSE](LICENSE))
