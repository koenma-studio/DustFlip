<p align="center">
  <img src="docs/images/icon.png" width="96" alt="">
</p>

<h1 align="center">DustFlip</h1>

<p align="center">
  <b>WoW 포에버</b>(1.60.1)용 마법부여 분해 애드온입니다.<br>
  경매장에서 분해 재료 값보다 싸게 나온 장비를 찾고,<br>
  키 한 번에 경매 1건을 사거나 아이템 1개를 분해합니다.
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.de.md">Deutsch</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a> · <a href="README.it.md">Italiano</a> · <a href="README.pt-BR.md">Português (BR)</a> · <a href="README.ru.md">Русский</a> · <b>한국어</b> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.zh-TW.md">繁體中文</a> · <a href="README.ja.md">日本語</a>
</p>

<p align="center">
  <b>다운로드:</b> <a href="https://www.curseforge.com/wow/addons/dustflip">CurseForge</a> · <a href="docs/MANUAL.ko.md">상세 설명서</a>
</p>

## 사용법

### 경매장에서

<img src="docs/images/ko/ah-panel.png" width="681" alt="경매장 창 아래의 DustFlip 탭과 옆의 DustFlip 패널. 1~3번 버튼에 표시가 있습니다">

1. 경매장을 엽니다. 오른쪽에 DustFlip 패널이 열립니다. 안 보이면 창 아래의 **[DustFlip]** 탭을 누릅니다.
2. **[전체]** 버튼을 누릅니다. 재료 시세를 받고, 분해 값보다 싸게 올라온 장비(매물)를 찾습니다.
3. **[다음 매물 열기]** 버튼으로 맨 위 매물을 엽니다. 버튼이 <b>구매 2.50g</b>로 바뀌고, 누를 때마다 경매 1건을 삽니다. 가격이 초록색인 매물(구매 기준 안)만 엽니다.

### 가방에서

<img src="docs/images/bag-button.png" width="560" alt="가방 창 왼쪽 위의 DustFlip 버튼. 4번 표시가 있습니다">

4. 가방을 엽니다. 왼쪽에 가방 패널이 열립니다. 안 보이면 가방 창 왼쪽 위의 **[DustFlip]** 버튼을 누릅니다.

<img src="docs/images/ko/bag-panel.png" width="448" alt="가방 옆 DustFlip 가방 패널. 5번과 6번 버튼에 표시가 있습니다">

5. **[추천 넣기]** 버튼을 누릅니다. 상점에 파는 것보다 분해가 나은 아이템이 모두 큐에 들어갑니다.
6. 비전 수거기를 설치하고 버프를 받습니다. 큰 버튼이 <b>분해 (큐 10개)</b>로 바뀌면 아이템 하나에 한 번씩 누릅니다.

### 장비를 팔 때

분해를 하지 않아도, 얻은 장비를 얼마에 팔지 DustFlip이 알려 줍니다.

<img src="docs/images/ko/tooltip.png" width="409" alt="장비 툴팁의 DustFlip 부분. 8번이 초록색 매입 상한 줄입니다">

7. 경매장에서 **[재료]** 버튼을 한 번 누릅니다. 재료 시세가 저장되어, 그 뒤로는 어디서나 아이템 툴팁에 DustFlip 값이 나옵니다.
8. 팔 장비에 마우스를 올립니다. 초록색 **매입 상한**은 분해하는 사람이 이 값에 사도 이익이 남는 가격입니다. 이 값 이하로 경매장에 올리면 분해하는 사람이 사 갈 만합니다. 상점 판매가가 더 높으면 상점에 팝니다.

<img src="docs/images/ko/buy-rules.png" width="416" alt="구매 기준 창. 1~3번이 매입 상한을 정하는 세 기준입니다">

매입 상한은 **[구매 기준]** 창의 세 기준(그림의 1~3)을 모두 지키는 가장 높은 값입니다. 자세한 셈은 [설명서](docs/MANUAL.ko.md#매입-상한과-장비-판매)에 있습니다.

## 설치

- **CurseForge:** [curseforge.com/wow/addons/dustflip](https://www.curseforge.com/wow/addons/dustflip)
- **직접 설치:** 이 저장소를 내려받아(Code → Download ZIP) 그 안의 `DustFlip` 폴더를 `World of Warcraft\_forever_\Interface\AddOns`에 복사하고, 게임을 다시 시작합니다.

애드온은 게임 클라이언트 언어로 나옵니다. 다른 언어로 바꾸려면 옵션 → 애드온 → DustFlip 화면 오른쪽 위의 **[언어]** 버튼을 누릅니다.

## 더 보기

- [상세 설명서](docs/MANUAL.ko.md): 기능 전체, 설정, 명령어, 값을 계산하는 방식
- [바뀐 것](CHANGELOG.md) · 라이선스: MIT ([LICENSE](LICENSE))
