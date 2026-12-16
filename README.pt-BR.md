<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  Um addon de desencantamento para <b>World of Warcraft: Forever</b> (1.60.1).<br>
  Ele encontra equipamentos que custam menos do que valem seus materiais depois de desencantados<br>
  e compra ou desencanta um item a cada tecla pressionada.
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <b>Português (BR)</b> · <a href="README.ru.md">Русский</a> · <a href="README.ko.md">한국어</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>Download:</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.md">Manual (inglês)</a>
</p>

## Como usar

### Na Casa de Leilões

<img src="docs/images/en/ah-panel.png" width="681" alt="A aba do DustFlip embaixo da Casa de Leilões e o painel do DustFlip ao lado, com os botões 1 a 3">

*Imagens: o addon em inglês num cliente coreano do jogo. Os números marcam os botões dos passos abaixo.*

1. Abra a Casa de Leilões. O painel do DustFlip abre ao lado. Se não aparecer, aperte a aba **[DustFlip]** embaixo da janela.
2. Aperte **[Tudo]**. Ele busca os preços dos materiais e lista os equipamentos que custam menos do que o valor de desencantamento.
3. Aperte **[Abrir próxima]** para abrir a primeira oferta. Aí o botão mostra **Comprar 2.50g**, e cada aperto compra um leilão. Só abre ofertas com preço verde (dentro das suas regras de compra).

### Nas bolsas

<img src="docs/images/bag-button.png" width="560" alt="A janela das bolsas com o botão DustFlip no canto superior esquerdo, com o 4">

4. Abra as bolsas. O painel de bolsas abre ao lado. Se não aparecer, aperte **[DustFlip]** no canto superior esquerdo das bolsas.

<img src="docs/images/en/bag-panel.png" width="448" alt="O painel de bolsas do DustFlip ao lado das bolsas, com os botões 5 e 6">

5. Aperte **[Enfileirar]**. Todo item que vale mais desencantado do que vendido ao vendedor entra na fila.
6. Coloque o Recuperador Arcano e receba o bônus. Aí o botão grande mostra **Desencantar (3 na fila)**: aperte uma vez por item.

### Ao vender equipamentos

Mesmo que você nunca desencante, o DustFlip diz quanto pedir pelos equipamentos que você conseguir.

<img src="docs/images/en/tooltip.png" width="547" alt="A parte do DustFlip na dica de um item; 8 marca a linha verde do teto de compra">

7. Na Casa de Leilões, aperte **[Mats]** uma vez. Os preços dos materiais ficam salvos, então a partir daí as dicas dos itens mostram os valores do DustFlip em qualquer lugar.
8. Passe o mouse sobre o item que quer vender. A linha verde **Teto de compra** é um preço em que quem desencanta ainda lucra. Por esse preço ou menos, vale a pena comprar o item para desencantar. Se o vendedor pagar mais, venda para o vendedor.

<img src="docs/images/en/buy-rules.png" width="416" alt="A janela de regras de compra; 1 a 3 marcam as regras que definem o teto de compra">

O teto de compra é o maior preço que cumpre as três regras em **[Regras]** (1 a 3 na imagem). O cálculo está no [manual](docs/MANUAL.md#buy-cap-and-selling-gear) (inglês).

## Instalação

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **Manualmente:** baixe este repositório (Code → Download ZIP), copie a pasta `DustFlip` dele para `World of Warcraft\_forever_\Interface\AddOns` e reinicie o jogo.

O addon usa o idioma do cliente do jogo. Para escolher outro, abra Opções → AddOns → DustFlip e aperte **[Idioma]** no canto superior direito.

## Mais

- [Manual](docs/MANUAL.md) (inglês): todas as funções, as configurações, os comandos e como os valores são calculados
- [Mudanças](CHANGELOG.md) (coreano) · Licença: MIT ([LICENSE](LICENSE))
