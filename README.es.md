<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  Un addon de desencantamiento para <b>World of Warcraft: Forever</b> (1.60.1).<br>
  Encuentra equipo que cuesta menos de lo que valen sus materiales al desencantarlo<br>
  y compra o desencanta un objeto por cada pulsación de tecla.
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <b>Español</b> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>Descarga:</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">Manual (inglés)</a>
</p>

## Cómo se usa

### En la casa de subastas

<img src="docs/images/en/ah-panel.png" width="681" alt="La pestaña de DustFlip bajo la casa de subastas y el panel de DustFlip a su lado, con los botones 1 a 3">

*Imágenes: el addon en inglés en un cliente coreano del juego. Los números marcan los botones de los pasos de abajo.*

1. Abre la casa de subastas. El panel de DustFlip se abre a su lado. Si no aparece, pulsa la pestaña **[DustFlip]** debajo de la ventana.
2. Pulsa **[Todo]**. Obtiene los precios de los materiales y muestra el equipo que cuesta menos que su valor de desencantamiento.
3. Pulsa **[Abrir siguiente]** para abrir la primera ganga. Luego el botón muestra **Comprar 2.50g** y cada pulsación compra una subasta. Solo se abren gangas con precio verde (dentro de tus reglas de compra).

### En tus bolsas

<img src="docs/images/bag-button.png" width="560" alt="La ventana de bolsas con el botón DustFlip arriba a la izquierda, con el 4">

4. Abre tus bolsas. El panel de bolsas se abre a su lado. Si no aparece, pulsa **[DustFlip]** arriba a la izquierda de las bolsas.

<img src="docs/images/en/bag-panel.png" width="448" alt="El panel de bolsas de DustFlip junto a las bolsas, con los botones 5 y 6">

5. Pulsa **[Llenar cola]**. Todo objeto que vale más desencantado que vendido a un mercader entra en la cola.
6. Coloca el Recuperador Arcano y recibe su beneficio. Luego el botón grande muestra **Desencantar (3 en cola)**: púlsalo una vez por objeto.

### Al vender equipo

Aunque nunca desencantes, DustFlip te dice cuánto pedir por el equipo que consigues.

<img src="docs/images/en/tooltip.png" width="547" alt="La parte de DustFlip en el tooltip de un objeto; 8 marca la línea verde del tope de compra">

7. En la casa de subastas, pulsa **[Mats]** una vez. Los precios de los materiales se guardan, así que desde entonces los tooltips muestran los valores de DustFlip en cualquier lugar.
8. Pasa el ratón por encima del objeto que quieres vender. La línea verde **Tope de compra** es un precio con el que quien desencanta todavía gana. A ese precio o menos, le sale a cuenta comprarlo para desencantar. Si un mercader paga más, véndelo al mercader.

<img src="docs/images/en/buy-rules.png" width="416" alt="La ventana de reglas de compra; 1 a 3 marcan las reglas que fijan el tope de compra">

El tope de compra es el precio más alto que cumple las tres reglas de **[Reglas]** (1 a 3 en la imagen). El cálculo está en el [manual](docs/MANUAL.md#buy-cap-and-selling-gear) (inglés).

## Instalación

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **A mano:** descarga este repositorio (Code → Download ZIP), copia su carpeta `DustFlip` en `World of Warcraft\_forever_\Interface\AddOns` y reinicia el juego.

El addon usa el idioma de tu cliente del juego. Para elegir otro, abre Opciones → Addons → DustFlip y pulsa **[Idioma]** arriba a la derecha.

## Más

- [Manual](docs/MANUAL.md) (inglés): todas las funciones, los ajustes, los comandos y cómo se calculan los valores
- [Cambios](CHANGELOG.md) (coreano) · Licencia: MIT ([LICENSE](LICENSE))
