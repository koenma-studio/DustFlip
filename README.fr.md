<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  Un addon de désenchantement pour <b>World of Warcraft: Forever</b> (1.60.1).<br>
  Il trouve l'équipement vendu moins cher que ses composants une fois désenchanté,<br>
  puis achète ou désenchante un objet par appui sur une touche.
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <b>Français</b> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>Téléchargement :</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">Manuel (anglais)</a>
</p>

## Utilisation

### À l'Hôtel des ventes

<img src="docs/images/en/ah-panel.png" width="681" alt="L'onglet DustFlip sous l'Hôtel des ventes et le panneau DustFlip à côté, avec les boutons 1 à 3">

*Images : l'addon en anglais dans un client du jeu coréen. Les numéros marquent les boutons des étapes ci-dessous.*

1. Ouvrez l'Hôtel des ventes. Le panneau DustFlip s'ouvre à côté. S'il n'apparaît pas, appuyez sur l'onglet **[DustFlip]** sous la fenêtre.
2. Appuyez sur **[Tout]**. Il récupère les prix des composants et liste l'équipement vendu moins cher que sa valeur de désenchantement.
3. Appuyez sur **[Ouvrir la suivante]** pour ouvrir la première affaire. Le bouton affiche alors **Acheter 2.50g**, et chaque appui achète une enchère. Seules les affaires au prix vert (dans vos critères d'achat) sont ouvertes.

### Aux sacs

<img src="docs/images/bag-button.png" width="560" alt="La fenêtre des sacs avec le bouton DustFlip en haut à gauche, avec le 4">

4. Ouvrez vos sacs. Le panneau des sacs s'ouvre à côté. S'il n'apparaît pas, appuyez sur **[DustFlip]** en haut à gauche des sacs.

<img src="docs/images/en/bag-panel.png" width="448" alt="Le panneau des sacs de DustFlip à côté des sacs, avec les boutons 5 et 6">

5. Appuyez sur **[Remplir]**. Chaque objet qui vaut plus désenchanté que vendu à un marchand entre dans la file.
6. Posez le Récupérateur arcanique et obtenez son bonus. Le grand bouton affiche alors **Désenchanter (3 en file)** : appuyez une fois par objet.

### Pour vendre de l'équipement

Même si vous ne désenchantez jamais, DustFlip vous indique quel prix demander pour l'équipement que vous ramassez.

<img src="docs/images/en/tooltip.png" width="547" alt="La partie DustFlip de l'infobulle d'un objet ; 8 marque la ligne verte du plafond d'achat">

7. À l'Hôtel des ventes, appuyez une fois sur **[Compos]**. Les prix des composants sont enregistrés : ensuite, les infobulles affichent les valeurs de DustFlip partout.
8. Survolez l'objet à vendre. La ligne verte **Plafond d'achat** est un prix auquel un désenchanteur gagne encore de l'argent. À ce prix ou moins, l'objet vaut la peine d'être acheté pour le désenchanter. Si un marchand paie plus, vendez au marchand.

<img src="docs/images/en/buy-rules.png" width="416" alt="La fenêtre des critères d'achat ; 1 à 3 marquent les critères qui fixent le plafond d'achat">

Le plafond d'achat est le prix le plus haut qui respecte les trois critères de **[Critères]** (1 à 3 sur l'image). Le calcul est dans le [manuel](docs/MANUAL.md#buy-cap-and-selling-gear) (anglais).

## Installation

- **CurseForge :** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **À la main :** téléchargez ce dépôt (Code → Download ZIP), copiez son dossier `DustFlip` dans `World of Warcraft\_forever_\Interface\AddOns`, puis relancez le jeu.

L'addon utilise la langue de votre client. Pour en choisir une autre, ouvrez Options → AddOns → DustFlip et appuyez sur **[Langue]** en haut à droite.

## Plus

- [Manuel](docs/MANUAL.md) (anglais) : toutes les fonctions, les réglages, les commandes et le calcul des valeurs
- [Changements](CHANGELOG.md) (coréen) · Licence : MIT ([LICENSE](LICENSE))
