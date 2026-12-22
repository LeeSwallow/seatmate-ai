# 마켓 조사: 비슷한 상점과 장터 (2026-12-22)

`docs/DECISIONS.md`의 "마켓에서 지킬 것"에 따라, 만들기 전에 종류가 다른 상점과 장터를 고루 살폈다.
웹 조사와 공개 문서 확인까지 했다. 다른 서비스에 가입하거나 돈을 내고 써 보지는 않았다.
우리 마켓은 직접 켜서 화면을 찍고 시험을 돌려 보았다(7장).
같은 날 1차, 2차 심사에서 지적받은 것을 고쳤다. 무엇을 고쳤는지는 맨 끝 "고친 내역"에 있다.

근거 옆의 표시:

- [문서]: 만든 쪽의 공식 문서, 상점 페이지, 보도자료
- [남]: 기사, 위키, 공략처럼 만든 쪽이 아닌 사람이 쓴 것
- [법]: 법령과 규제 기관 자료, 그것을 옮긴 기사
- [우리]: 우리 코드와 화면을 직접 보고 확인한 것(main `0bd56e5` 기준)

**겉모습은 베끼지 않는다.** 여기 적은 것은 "무엇을 보여 주는가, 어떤 차례로 하는가"뿐이다.
색, 배치, 아이콘, 글꼴, 말투는 우리 테마 모듈(`modules/theme`)과 `docs/tone-guide.md`를 따른다.
다른 서비스의 화면을 캡처해 넣거나, 이름과 로고를 쓰거나, 단추 문구를 그대로 옮기지 않는다.

## 1. 결론

1. **사기 전에 입어 보기가 기본이 됐다.** 동물의 숲 옷 가게의 탈의실, FF14의 Dreamfitting, VRChat 아바타 장터가 모두 "사기 전에 내 캐릭터로 입어 본다"를 내세운다. 우리는 이것을 모든 갈래로 넓힌다. 옷은 하린이 입고 돌려 보고, 동작과 표정은 그 자리에서 재생하고, 미니게임은 시연하고, 노트 서식과 테마는 진짜 화면으로, 목소리는 들어 본다.
2. **장터에서 믿음을 주는 것은 만든 이와 조건이다.** VRoid Hub와 VRM은 상업 이용, 수정, 재배포, 표기를 칸마다 따로 적는다. Sketchfab은 모델이 가는 곳마다 만든 이와 조건을 함께 보이라고 한다. 우리 `item.json`의 `credits`와 `license`가 같은 일을 한다. **연 때의 판과 조건을 기록해 두는 것**과 **만든 이의 주소를 누를 수 있게 하는 것**이 빠져 있다.
3. **창작마당은 "넣으면 나온다"가 핵심이다.** Steam 창작마당은 구독하면 알아서 받고, Lively는 끌어다 놓으면 라이브러리에 들어가고, Shimeji-ee는 그림 폴더를 넣으면 캐릭터가 하나 생긴다. 우리는 `item.json`이 든 폴더 하나로 같은 일을 한다. **사용자가 그 폴더를 찾아가는 길**이 화면에 없다.
4. **앱 장터는 사기 전에 알아야 할 것을 늘 같은 자리에 둔다**(크기, 판, 개인정보, 불리한 점). F-Droid는 불리한 점을 딱지로 붙인다. 우리는 "광고 없음, 결제 없음, 무작위 없음"을 지키고, 지키는지를 시험과 낱말 검사로 잰다.
5. **짝 앱의 상점은 세 갈래다.** 집중한 시간으로 버는 곳(Spirit City, Focus Friend), 돈으로 사는 곳(Desktop Mate DLC), 무작위로 떨어뜨리는 곳(Bongo Cat). 우리는 지금 전부 무료다. 나중에 포인트를 켜도 집중으로만 벌고, 무작위와 거래는 넣지 않는다.
6. **쓰지 않을 것:** 남은 시간, 한정, 뽑기, 확률, 매일 바뀌는 진열, 캐릭터가 사 달라고 조르는 말, 한 번 눌러 바로 빠지는 결제, 숨긴 취소, 안에 없는 것을 약속하는 글, 일부러 기다리게 하고 돈으로 풀어 주기. 미국 FTC는 이런 화면 때문에 Epic에 2억 4,500만 달러를 돌려주게 했고, 한국은 2025년 2월 14일부터 다크패턴 여섯 가지를 전자상거래법으로 막는다(5장).

## 2. 살펴본 것

| 갈래 | 서비스 | 왜 봤나 |
|---|---|---|
| 게임 속 옷 가게 | 동물의 숲(New Horizons) 에이블 시스터즈 | 탈의실에서 그날 물건을 색깔별로 모두 입어 본다 |
| | FINAL FANTASY XIV, Dreamfitting | 유료 상점 물건을 게임 안에서 입어 보고 염색도 미리 본다 |
| | Minecraft 캐릭터 꾸미기(Dressing Room) | 무료로 꾸미고, 산 것과 함께 한 옷장에서 고른다. 뽑기 상자가 없다고 밝힌다 |
| | Infinity Nikki | 옷 꾸미기 게임의 뽑기. 쓰지 않을 것의 예 |
| 캐릭터·모델 장터 | VRoid Hub, VRM 1.0 메타 | 조건을 칸마다 나눠 적고 보여 준다 |
| | BOOTH | 0엔 항목, 갈래별 수, "VRoid용 의상" 같은 맞춤 꼬리표 |
| | VRChat 아바타 장터 | 사기 전 입어 보기. 입어 보는 모습은 나만 본다 |
| | Sketchfab | 살아 있는 3D 보기, 조건으로 거르기, 만든 이 표기 규칙. 무료와 유료가 섞인 찾기 결과 |
| | Unity Asset Store | 크기, 판, 맞는 환경 표. 카드에 붙는 판매 마감 시계는 쓰지 않을 것의 예 |
| 데스크톱 꾸미기 창작마당 | Steam 창작마당 | 구독하면 알아서 받고 판을 맞춘다 |
| | Wallpaper Engine | 앱 안 거르기, 사람이 본 것만 보기, 전체 화면이면 멈춤 |
| | Lively Wallpaper | 끌어다 놓아 넣기, 프로그램형 배경은 경고 |
| | Shimeji-ee | 폴더를 넣으면 캐릭터가 생긴다. 빠진 설정은 기본값 |
| | VPet | 창작마당 갈래(동작, 음식, 대사, 테마). 코드 플러그인은 쓰지 않을 것의 예 |
| | The Sims 4 갤러리 | 받은 것이 쓰는 콘텐츠가 없으면 빠진 채 온다고 알리기 |
| | Nexus Mods | "필요한 것" 탭. 무료 회원의 받기 속도 제한은 쓰지 않을 것의 예 |
| 앱 장터 | Apple App Store | 받기 전에 보이는 개인정보 표시, 무작위 상자 확률 공개 규칙 |
| | F-Droid | 불리한 점(광고, 추적)을 딱지로 붙인다 |
| | 카카오 이모티콘샵 | 실제 쓰이는 모습으로 미리 보기, 찜 |
| | Steam 포인트 상점 | 포인트로 여는 꾸미기, 미리 보고 연다, 되팔 수 없다. 세일 기간의 하루 한 장 스티커는 쓰지 않을 것의 예 |
| 데스크톱 짝·집중 앱 | Desktop Mate | 무료 본체와 캐릭터 DLC, 판매 기간이 정해진 콜라보 |
| | Spirit City: Lofi Sessions | 집중한 시간으로 꾸미기를 연다 |
| | Focus Friend | 집중하면 콩이 뜨개질하고, 그것으로 방을 꾸민다 |
| | Bongo Cat | 30분마다 무작위 모자, Steam 장터에서 거래. 쓰지 않을 것의 예 |
| | MateEngine | 자기 VRM을 넣어 쓰는 짝. 남의 모델은 바깥 사이트에서 받아 오게 한다 |

## 3. 갈래별로 배운 점과 쓰지 않을 점

### 3.1 게임 속 옷 가게

**동물의 숲 에이블 시스터즈** [남]

- 탈의실에서 그날 파는 옷을 색깔별로 모두 입어 보고 여러 벌을 한 번에 산다. 입은 채로 나가거나 집으로 보낸다. ([Nookipedia](https://nookipedia.com/wiki/Able_Sisters), [Nintendo Life](https://www.nintendolife.com/guides/animal-crossing-new-horizons-able-sisters-how-to-unlock-the-clothing-shop))
- 배울 점: 입어 보기는 가게 안의 따로 된 방에서 하고, 나오면 원래 옷이다. 우리 미리보기 무대(`modules/market/preview/doll_preview.gd`)가 하린 본체를 건드리지 않고 따로 인형을 세우는 것과 같다.
- 배울 점: 색 바꾸기를 입어 보기 안에서 한다. 우리 옷 항목의 `payload.variants`(색 견본)를 미리보기 조작으로 둔다.
- 쓰지 않을 점: 그날 물건만 파는 진열. 우리는 진열을 날짜로 바꾸지 않는다.

**FINAL FANTASY XIV, Dreamfitting** [남]

- 여관 침대에서 들어가 유료 상점 물건을 하나씩 또는 한 벌로 입어 보고, 염색도 미리 본다. 입어 보는 중에도 물건을 찾을 수 있다. ([Console Games Wiki](https://ffxiv.consolegameswiki.com/wiki/Dreamfitting))
- 배울 점: 한 벌로 보기와 하나씩 보기를 둘 다 둔다. 우리 옷 항목에는 `covers`(위, 아래, 신발 등)가 있으니, 나중에 지금 입은 옷 위에 하나만 겹쳐 보는 것도 할 수 있다.
- 배울 점: 미리보기 안에서도 다른 항목을 찾을 수 있다. 우리는 자세히 보기의 "어울리는 것"을 누르면 그 자리에서 다음 미리보기로 넘어간다.
- 쓰지 않을 점: 미리보기를 보려면 정한 장소까지 가야 하는 것. 우리는 카드를 누르면 바로 뜬다.

**Minecraft 캐릭터 꾸미기** [문서]

- 캐릭터 꾸미기는 무료로 쓴다. 몸 모양을 100가지 넘게 고르고, 많은 항목을 20가지 넘는 색으로 물들인다. 꾸미기 항목은 게임에서 벌거나 사는데, FAQ는 뽑기 상자를 두지 않고 무엇을 받는지 알고 얻게 한다고 답한다. 꾸미기는 보이는 것뿐이고 능력이 없다. 무료 꾸미기도 때때로 같은 옷장(Dressing Room)에 들어온다. ([Minecraft FAQ](https://www.minecraft.net/en-us/article/character-creator-faq), [Windows 블로그 2021](https://blogs.windows.com/windowsexperience/2021/11/09/free-character-creator-items-now-available-for-fashion-conscious-minecrafters/))
- 배울 점: 무엇을 받는지 알고 연다. 우리 카드 하나는 항목 하나이고, 자세히 보기에서 미리 본 것이 그대로 열린다.
- 배울 점: 가진 것과 새로 열 것을 같은 이름표로 다룬다. 마켓의 "연 항목"과 옷장 모듈(`modules/wardrobe`)이 같은 항목 id(`outfit.campus` 등)를 쓰는 것이 이것이다.
- 배울 점: 꾸미기에 능력을 붙이지 않는다. 옷이 집중 효율이나 포인트를 올리는 식으로 만들지 않는다.
- 쓰지 않을 점: 따로 사는 화폐(Minecoins).

**Infinity Nikki (쓰지 않을 것의 예)** [남]

- 옷 조각을 뽑기(Resonance)로 얻는다. 기간 한정 뽑기와 상시 뽑기가 있고, 일정 횟수 안에 반드시 나오는 장치(천장)가 있다. 한 벌이 아홉 조각이라 다 모으려면 여러 번 뽑아야 한다. ([PC Gamer](https://www.pcgamer.com/games/adventure/infinity-nikki-current-resonance-banner), [ONE Esports](https://www.oneesports.gg/gaming/infinity-nikki-pity-system-work/))
- 배울 점: 한 벌을 부위별 조각으로 나눠 따로 입히는 구조 자체는 쓸 만하다. 우리 옷 항목의 `covers`(위, 아래, 신발 등)가 같은 일을 한다. 다만 조각을 따로 얻게 하지 않는다.
- 쓰지 않을 점: 뽑기, 조각 모으기, 기간 한정, 천장. 우리 옷 한 벌은 항목 하나이고, 한 번 눌러 통째로 연다.

### 3.2 캐릭터·모델 장터

**VRoid Hub와 VRM 1.0 메타** [문서]

- VRM 파일 안에 조건이 칸마다 들어 있다. 누가 이 아바타로 연기해도 되는지(`avatarPermission`), 과한 폭력, 과한 성적 표현, 정치·종교, 반사회 표현을 허용하는지, 상업 이용 범위(`personalNonProfit`, `personalProfit`, `corporation`), 표기가 필요한지(`creditNotation`), 재배포(`allowRedistribution`), 수정(`prohibited`, `allowModification`, `allowModificationRedistribution`), 조건 전문 주소. ([three-vrm Meta 1.0](https://pixiv.github.io/three-vrm/docs/interfaces/types-vrmc-vrm-1.0.Meta.html), [VRM 라이선스 설명](https://vrm.dev/en/vrm/meta/license/))
- VRoid 개발 지침은 이 값을 칸마다 "허용 / 허용 안 함 / 필요"로 보여 주고, 상업 이용 하나에서 "법인 이용"과 "개인 상업 이용" 두 칸을 만든다. ([VRoid 조건 표시 지침](https://developer.vroid.com/en/guidelines/conditions_of_use.html))
- 배울 점: 조건을 칸마다 "가능 / 불가"로 나눈다. 우리 `license`도 `commercial`, `modify`, `redistribute`, `attribution`을 나눠 두었고, 자세히 보기(`ui/detail.gd`의 `_maker`)가 "상업 이용 가능, 수정 가능, 재배포 무료로만 가능"처럼 보여 준다. [우리]
- 배울 점: 캐릭터 항목은 VRM 안의 조건과 `item.json`의 조건이 어긋나면 안 된다. 지금은 맞춰 보지 않는다(6장 M6).
- 쓰지 않을 점: 조건 칸을 카드에까지 늘어놓는 것. 열 칸이 넘으면 읽지 않는다. 카드에는 두지 않고 자세히 보기에만 둔다.

**BOOTH** [문서]

- 갈래마다 항목 수를 함께 보여 주고, "VRoid용 의상" 같은 꼬리표로 무엇에 맞는지 알린다. 카드에는 그림, 이름, 갈래, 가게 이름(만든 이), 값이 있다. 무료 항목은 0엔으로 올라온다. ([BOOTH 찾기 화면](https://booth.pm/en/search/VRoid))
- 배울 점: 카드에 만든 이를 적는다. 우리 카드는 지금 "새 항목 · 무료"만 적는다. 남이 만든 항목이 생기면 카드 둘째 줄에 만든 이를 적는다(M10).
- 쓰지 않을 점: 행사 딱지처럼 기간을 떠올리게 하는 표시.

**VRChat 아바타 장터** [문서]

- 아바타를 눌러 입어 보고(내 몸 비율과 맞는지 본다) 그다음 산다. 입어 보는 동안은 나만 본다. 만든 이가 판매를 내려도 이미 산 사람에게서 빼앗지 않는다. ([VRChat 아바타 장터](https://hello.vrchat.com/avatar-marketplace), [VRChat 위키](https://wiki.vrchat.com/wiki/Avatar_Marketplace))
- 배울 점: 미리보기는 남에게 닿지 않는다. 우리로 치면 저장과 다른 모듈에 닿지 않는 것이고, `core/sandbox.gd`가 맡는다. [우리]
- 배울 점: 연 것은 빼앗지 않는다. 항목 폴더가 잠깐 사라져도 `shelf`의 기록은 지우지 않고, 다시 넣으면 연 상태로 돌아와야 한다. 지금 `core/shelf.gd`는 모르는 값을 지우지 않는다. [우리]
- 쓰지 않을 점: 따로 사는 화폐(VRChat Credits).

**Sketchfab** [문서]

- "내려받기 가능"과 조건으로 거른다. 모델 페이지는 살아 있는 3D 보기 아래에 내려받기 단추를 둔다. 만든 이가 나중에 조건을 바꿔도 받은 때의 조건이 남는다. ([Sketchfab 도움말](https://help.sketchfab.com/en/articles/16152217), [조건 거르기](https://sketchfab.com/blogs/community/refine-downloadable-model-searches-with-new-license-filters))
- 다른 앱이 Sketchfab 모델을 보여 줄 때는 모델마다 조건과 만든 이 이름을 보이고, 만든 이는 이름과 모델 페이지 주소로 밝힌다. 그 모델로 만든 것을 다른 사람이 볼 때도 만든 이가 보여야 한다. ([Download API 지침](https://sketchfab.com/developers/download-api/guidelines))
- 배울 점: 연 때의 판과 조건 이름을 함께 적어 둔다. 지금은 연 시각과 값만 적는다(M5).
- 배울 점: `credits`의 `url`을 누를 수 있게 한다. 지금은 이름만 글로 나온다(M4).
- Sketchfab은 2021년 4월에 "유료와 무료 내려받기가 찾기 결과에 섞여 있다"는 불만을 들었다며, 무료 조건(CC0, CC BY 등)과 상점 조건(Standard, Editorial)만 골라 보는 거르기를 더했다. ([조건 거르기](https://sketchfab.com/blogs/community/refine-downloadable-model-searches-with-new-license-filters))
- 쓰지 않을 점: 무료와 값이 있는 것을 기본 찾기 결과에 섞는 것. 지금 우리는 모두 무료라 섞일 것이 없다. 나중에 포인트를 켜도 값이 있는 항목은 카드에서 처음부터 값을 보이고(X15), "무료만" 거르기를 둔다.

**Unity Asset Store** [문서]

- 상품 페이지마다 파일 크기, 최신 판, 어떤 엔진 판과 그리기 방식에서 되는지 표가 있다. ([예: The Rooms](https://assetstore.unity.com/packages/3d/environments/the-rooms-421090))
- 배울 점: "맞는 것"과 "어울리는 것"을 나눈다. 우리 자세히 보기의 "입을 수 있는 캐릭터"가 맞는 것(`payload.fits`)이고, "어울리는 것"(`goes_with`)은 추천이다. 둘을 섞지 않는다. [우리]
- 2026-12-22에 본 목록에서는 할인 중인 상품 카드에 "Sale ends in 5h 11m", "Sale ends in 7d 18h"처럼 판매가 끝날 때까지 남은 시간이 붙어 있었다. 새 상품 묶음은 "한동안만 할인"(for a limited time)이라고 알린다. 이 화면은 날마다 바뀐다. ([Asset Store 목록](https://assetstore.unity.com/?orderBy=6), [Asset Store 할인 미리보기](https://assetstore.unity.com/black-friday-preview))
- 쓰지 않을 점: 카드에 붙는 판매 마감 시계와 "한동안만" 할인(X1). 우리 카드와 자세히 보기에는 시간이 붙지 않고, 값은 언제 와도 같다.

### 3.3 데스크톱 꾸미기 창작마당

**Steam 창작마당** [문서]

- 구독하면 Steam이 알아서 내려받고, 게임을 켜기 전에 고친 판으로 바꾼다. 항목은 "설치됨", "고친 판 있음" 같은 상태를 갖고, 다 받은 뒤에야 파일을 읽으라고 한다. 구독을 끊으면 게임을 끈 뒤에 지운다. ([Steamworks 창작마당 구현 안내](https://partner.steamgames.com/doc/features/workshop/implementation), [Steamworks 창작마당](https://partner.steamgames.com/doc/features/workshop))
- 배울 점: 연 것은 바로 쓸 수 있어야 한다. 우리는 내려받기가 없으니 "열기"를 누르면 끝난다. 무거운 것(옷 장면, 동작)은 쓸 때 불러오므로, 미리보기가 그 불러오기를 미리 한 번 겪게 해 둔다.
- 배울 점: 쓰던 항목이 사라지면 그 자리에서 깨지지 말고, 다음에 켤 때 갈래의 기본값(`schema/kinds.json`의 `default`)으로 돌아간다.
- 쓰지 않을 점: 인기순("가장 인기", "가장 많이 구독"). 우리는 사용 수를 모으지 않으니 셀 수 없다. 가짜 인기 숫자를 만들지 않는다.

**Wallpaper Engine** [문서]

- 창작마당 웹보다 앱 안에서 거르기가 낫다고 스스로 안내한다. 종류, 연령 등급, 장르, 해상도로 거르고, 사람이 직접 본 것만 보는 "Approved" 꼬리표가 있다. 연령 등급은 두 겹(Steam 설정, 앱 안 거르기)이다. ([창작마당](https://steamcommunity.com/app/431960/workshop/), [거르기 도움말](https://help.wallpaperengine.io/en/interface/exclude.html))
- 다른 앱이 전체 화면이면 배경을 멈추고 메모리를 비우는 설정("Stop (free memory)")이 있다. ([성능 도움말](https://help.wallpaperengine.io/en/performance/game.html))
- 배울 점: 걸러 보기는 앱 안에 있고, 켜면 결과 수가 바로 바뀐다. 우리 목록은 "4개"처럼 결과 수와 "조건 지우기"를 보인다. [우리]
- 배울 점: 마켓에서 3D 미리보기를 띄우는 동안 하린 본 화면을 쉬게 한다. 우리는 `market.preview` 소식으로 본 앱에 알린다(`market.gd`의 `tell_preview`). [우리]
- 쓰지 않을 점: 연령 등급 거르기. 우리 항목은 모두 같은 등급이고(캐릭터는 모두 22살 이상, `character.age`), 성인용을 받지 않는다. 등급을 나눌 일이 없게 만든다.

**Lively Wallpaper** [문서]

- 파일이나 웹 주소를 창에 끌어다 놓으면 배경이 된다. 묶음 zip을 끌어다 놓으면 라이브러리에 들어가고 미리보기와 자세한 정보가 함께 나온다. 프로그램형 배경(Unity, Godot 등)은 켜기 전에 경고한다. ([Lively](https://github.com/rocksdanister/lively), [Lively 묶음 파일](https://github.com/rocksdanister/lively/wiki/Lively-Wallpaper-File))
- 배울 점: 넣는 길이 화면에 있다. 우리는 폴더를 넣으면 되지만 그 폴더가 어디인지 화면에서 알려 주지 않는다. 지금은 "문제 있는 항목"에만 "폴더 열기"가 있다(M3). [우리]
- 배울 점: 코드가 든 것은 다르게 다룬다. 우리는 사용자가 넣은 폴더의 장면 파일을 아예 열지 않는다(`schema/validator.gd`, 시험 `test_user_folder_runs_no_code`). 경고보다 안전하다. 유지한다. [우리]
- 쓰지 않을 점: 웹 페이지를 끌어다 놓으면 그대로 배경으로 띄우고(Lively는 "미디어나 웹 페이지를 끌어다 놓으면 배경이 된다"고 소개한다), 게임 프로그램을 경고 한 번 뒤에 돌리는 것. 우리 마켓은 인터넷 주소를 받지 않는다. 훑는 곳은 앱 폴더와 사용자 폴더뿐이다(`core/catalog.gd`의 `ROOTS`, `USER_ROOT`). 사용자 폴더의 코드는 경고를 띄우고 돌리는 것이 아니라 아예 돌리지 않는다. [우리]

**Shimeji-ee** [문서]

- 그림 묶음 폴더를 img 폴더에 넣으면 켤 때 캐릭터가 하나씩 생기고, 그 캐릭터의 동작 설정 파일이 없으면 기본 것을 쓴다. 그림 묶음이 많으면 메모리를 많이 쓰니 조심하라고 알린다. ([Shimeji-ee 안내](https://www.deviantart.com/shimejis/journal/Shimeji-English-Enhanced-223147187))
- 같은 안내에 따르면 "장난꾸러기"(Mischievous)판은 스스로 나뉘어 늘어나고 전체 화면이 아닌 브라우저 창을 집어 던진다. 어떤 동작을 끄려면 설정 파일에서 그 동작의 빈도를 0으로 고친다.
- 배울 점: 빠진 설정은 기본값으로 채운다. "불러오지 못해도 정해 둔 기본값으로 넘어간다"(`docs/MODULE-CONTRACT.md`)와 같다.
- 배울 점: 넣은 것이 많아도 메모리를 지킨다. 우리는 카드 그림 48MB, 미리보기 하나 192MB, 모두 288MB 한도가 있다(`modules/market/config.json`의 `preview`). [우리]
- 쓰지 않을 점: 스스로 늘어나거나 사용자의 다른 창을 건드리는 동작, 그리고 그것을 끄려면 설정 파일을 고쳐야 하는 것. 마켓의 동작 묶음은 하린의 몸 안에서만 움직이고, 끄고 켜는 것은 화면에서 한다. 메모리도 "조심하라"는 글 대신 한도로 막는다.

**VPet** [문서]

- 무료이고, 창작마당으로 동작, 음식과 물건, 일, 대사, 테마를 더한다. 창작마당 항목에는 "코드를 써서 데스크톱 펫에 기능을 더하는" 코드 플러그인도 있다. ([VPet Simulator](https://store.steampowered.com/app/1920960/VPet_Simulator/))
- 배울 점: 더할 것을 갈래로 나눠 받는다. 우리 갈래(`schema/kinds.json`: 옷, 캐릭터, 동작, 표정, 미니게임, 노트 서식, 테마, 방과 계절, 목소리)와 같은 생각이다. [우리]
- 쓰지 않을 점: 남이 쓴 코드를 창작마당 항목으로 받아 돌리는 것. 우리는 사용자 폴더의 항목이 장면 파일(코드가 들 수 있다)을 가리키면 열지 않고 "문제 있는 항목"으로 보낸다(시험 `test_user_folder_runs_no_code`). 미니게임처럼 코드가 있어야 하는 갈래는 앱과 함께 온 것만 마켓에 올린다(`providers/games.gd`). [우리]

**The Sims 4 갤러리** [문서]

- 남이 만든 집과 심을 받는데, 그것이 쓰는 맞춤 콘텐츠나 독점 콘텐츠가 내 컴퓨터에 없으면 그 부분이 빠진 채 온다고 알린다. 찾을 때 맞춤 콘텐츠를 넣을지 뺄지 고르는 칸이 있다. 받은 것은 "My Library"에 모인다. ([EA 도움말](https://help.ea.com/en/help/the-sims/the-sims-4/the-sims-4-gallery/))
- 같은 도움말에 따르면 갤러리의 문신은 누구나 찜할 수 있지만, 게임에서 쓰려면 Businesses & Hobbies 확장팩이 있어야 한다.
- 배울 점: 받기 전에 무엇이 빠질 수 있는지 알린다. 우리 "필요한 것" 표시(M2)가 같은 일을 한다.
- 쓰지 않을 점: 가지지 않은 유료 팩이 있어야 쓸 수 있는 것을 무료 갤러리에 섞어 보이는 것. 빠진 것을 알리는 자리가 파는 자리가 된다. 우리 M2의 "필요한 것"은 까닭과 함께 여는 길만 보이고, 무언가를 사게 하는 데 쓰지 않는다.

**Nexus Mods** [문서]

- 만든 이가 적은 "필요한 것"을 파일 페이지의 Requirements 탭에 링크로 보인다. ([Nexus Mods 새 기능](https://www.nexusmods.com/news/3400))
- 무료 회원은 받기 속도가 광고 차단을 쓰면 1.5MB/s쯤, 쓰지 않으면 3MB/s쯤으로 묶이고, 유료(Premium) 회원은 묶이지 않는다. ([Nexus Mods 도움말](https://help.nexusmods.com/article/96-download-speed-caps-adblockers-and-different-types-of-membership))
- 배울 점: 우리 스키마에는 `requires`(필요한 항목과 모듈)가 있지만 화면에 나오지 않고, 없어도 그냥 열린다. 자세히 보기에 "필요한 것"을 적고, 빠진 것이 있으면 무엇이 빠졌는지 쉬운 말로 알리고, 필요한 항목은 함께 연다(M2). [우리]
- 쓰지 않을 점: 일부러 느리게 하거나 기다리게 하고, 돈을 내면 풀어 주는 것(X17). 우리는 여는 데 기다림을 일부러 두지 않는다. 미리보기를 불러오는 시간은 줄일 대상이지 팔 대상이 아니다.

### 3.4 앱 장터

**Apple App Store** [문서]

- 제품 페이지에 개발자가 밝힌 개인정보 처리(무엇을 모으는지, 나와 연결하는지, 추적하는지)를 받기 전에 보여 준다. ([App privacy details](https://developer.apple.com/app-store/app-privacy-details/))
- 2017년부터 무작위 아이템 상자를 파는 앱은 사기 전에 항목별 확률을 밝혀야 한다(심사 지침 3.1.1). ([심사 지침](https://developer.apple.com/app-store/review/guidelines/), [PC Gamer 2017](https://www.pcgamer.com/apple-now-requires-app-store-games-to-disclose-loot-box-odds/))
- 배울 점: 사기 전에 알아야 할 것을 늘 같은 자리, 같은 차례로 둔다. 우리 자세히 보기는 오른쪽 "정보" 아래에 맞는 캐릭터, 크기, 나온 날, 판을 같은 차례로 둔다. [우리]
- 배울 점: 목소리 항목은 `origin`(합성 또는 본인 동의 녹음)을 자세히 보기에 적는다. 개인정보 표시와 같은 성격이다. 지금 "컴퓨터 목소리"의 자세히 보기에는 이 줄이 없다(M13). [우리]
- 쓰지 않을 점: "확률만 밝히면 된다"는 방식. 우리는 무작위 상자 자체를 두지 않는다.

**F-Droid** [문서]

- 사용자에게 불리한 점(광고, 추적, 알려진 취약점 등)을 "Anti-Features" 딱지로 붙인다. 추적(Tracking) 딱지가 붙은 앱은 기본으로 목록에 나오지 않고, 설정의 Anti-Features 칸에서 켜야 보인다. ([F-Droid Anti-Features](https://f-droid.org/en/docs/Anti-Features/))
- 배울 점: 불리한 점을 숨기지 않고 딱지로 붙인다. 우리 항목에 생길 수 있는 불리한 점은 "그래픽 메모리를 많이 씀", "직접 넣음(앱이 검사하지 않음)"이다. "직접 넣음" 딱지는 이미 있다. [우리] 큰 항목에 그래픽 메모리 딱지를 더한다(M8).
- 쓰지 않을 점: 말없이 감추기. 추적 앱을 감추는 것은 이용자를 지키려는 뜻이지만, 목록만 보는 사람은 감춘 것이 있는지 모른다. 우리가 항목을 감출 일이 생기면(맞지 않는 캐릭터, 읽지 못한 폴더) 몇 개를 감췄는지와 다시 보는 길을 같은 화면에 둔다. 지금 "지금 캐릭터에 맞는 것"은 사용자가 켜는 칩이고, 읽지 못한 폴더는 왼쪽 메뉴의 "문제 있는 항목"에 수와 함께 나온다. [우리]

**카카오 이모티콘샵** [문서]

- 이모티콘을 누르면 카카오톡에서 어떻게 움직이는지 영상과 소리로 미리 보게 했고, 인기순과 최신순으로 보여 주고, 사기 전에 찜하고 찾게 했다. ([카카오 보도자료](https://www.kakaocorp.com/page/detail/8216))
- 배울 점: 실제로 쓰이는 자리에서 미리 보여 준다. 우리 표정 미리보기는 하린 얼굴에 바로 띄우고, 찜("찜" 메뉴)도 있다. [우리]
- 쓰지 않을 점: 월정액처럼 끊으면 쓰던 것이 사라지는 방식.

**Steam 포인트 상점** [문서, 남]

- Steam에서 쓴 돈만큼 쌓이는 포인트로 프로필 꾸미기를 연다. 누르면 내 프로필에 어떻게 보이는지 미리 보고 연다. 포인트로 연 것은 거래하거나 팔 수 없다. 포인트는 사라지지 않는다. ([Steamworks 포인트 상점 항목](https://partner.steamgames.com/doc/marketing/pointsshopitems), [PC Gamer](https://www.pcgamer.com/steam-launches-a-permanent-points-shop))
- 배울 점: 나중에 `free_mode`를 끄더라도 포인트는 사라지지 않고, 연 것은 거래하지 않는다. 우리 포인트는 집중으로만 번다.
- 세일 기간에는 상점 띠에서 무료 스티커를 하루에 한 장씩 받게 했다. 2022년 겨울 세일을 다룬 기사는 "하루에 한 장뿐이니 세일이 끝날 때까지 날마다 Steam에 돌아오라"고 안내한다. 같은 세일에서 Steam Awards에 표를 던지면 세일 카드가 무작위로 한 장씩 나왔다. ([ComicBook 2022](https://comicbook.com/gaming/news/steam-games-winter-sale-free-stickers-cards))
- 쓰지 않을 점: 기간 안에 날마다 와야 받는 보상(X4, X1)과 무작위로 나오는 카드(X3). 우리 마켓의 항목은 언제 와도 같고, 날마다 들러야 얻는 것이 없다.

### 3.5 데스크톱 짝·집중 앱의 상점

**Desktop Mate** [문서]

- 본체는 무료이고 캐릭터를 DLC로 판다(상점 페이지에 50개쯤). 몇몇 콜라보 캐릭터는 "2027년 3월 4일까지 판매"처럼 판매 기간이 정해져 있다. ([Desktop Mate](https://store.steampowered.com/app/3301060/Desktop_Mate/), [산리오 묶음](https://store.steampowered.com/bundle/77231/))
- 배울 점: 캐릭터마다 전용 동작과 목소리를 묶는다. 우리 캐릭터 항목도 동작·표정 묶음과 `goes_with`로 잇는다.
- 쓰지 않을 점: 판매 기간. 라이선스 때문일 수 있지만 사용자에게는 마감으로 보인다. 우리는 남의 캐릭터를 쓰지 않으니 이런 기간이 생길 까닭도 없다.

**Spirit City: Lofi Sessions** [문서, 남]

- 집중 도구를 쓸수록 경험치가 쌓여 꾸미기를 연다. 게임 안 화폐는 레벨이 오를 때 500, 켜 둔 1분마다 1씩 생기고 가구, 옷, 정령 겉모습을 연다. 겨울 꾸미기 같은 DLC도 판다. ([Steam](https://store.steampowered.com/app/2113850/Spirit_City_Lofi_Sessions/), [GameGrin](https://www.gamegrin.com/articles/how-do-you-get-spirit-credits-in-spirit-city-lofi-session/))
- 배울 점: 집중한 시간이 곧 포인트다. 우리 `market.gd`의 `_on_focus`가 집중 1분에 1점을 모아 둔다. 지금은 화면에 나오지 않는다. [우리]
- 쓰지 않을 점: 켜 두기만 해도 쌓이는 포인트. 우리는 `focus.finished`로 끝난 집중 시간만 센다.

**Focus Friend** [문서, 남]

- 타이머 동안 휴대폰을 내려놓고 집중하면 콩이 뜨개질을 마치고, 뜬 양말을 방 꾸미기와 바꾼다. 중간에 휴대폰을 들면 콩이 뜨개바늘을 떨어뜨린다. 앱은 무료로 받고, 광고를 두지 않으려 한다. 콩의 다른 겉모습은 돈을 내고 사고, 구독하면 목도리를 떠서 더 고급 꾸미기와 바꾼다. ([NBC News](https://www.nbcnews.com/tech/tech-news/hank-green-focus-friend-app-rcna225967))
- App Store의 앱 안 구매 목록에는 Pro(월 3.99달러, 해마다 19.99달러, 평생 39.99달러)와 콩 겉모습(하나 2.99~4.99달러, 묶음 3.99~5.99달러)이 있다. ([App Store](https://apps.apple.com/us/app/id6742278016))
- 배울 점: 집중한 만큼 꾸미기 재료가 쌓이고, 광고로 집중을 끊지 않는다. 우리 포인트(`market.gd`의 `_on_focus`)도 끝낸 집중으로만 쌓이고, 마켓에는 광고가 없다.
- 쓰지 않을 점: 집중으로 버는 재료를 구독한 사람과 안 한 사람으로 나누는 것(구독해야 목도리를 떠서 고급 꾸미기와 바꾼다). 우리 포인트는 한 가지이고, 버는 속도(`config.json`의 `points_per_focus_minute`)와 쓸 곳이 모두에게 같다.

**Bongo Cat (쓰지 않을 것의 예)** [문서, 남]

- 켜 두고 쓰면 30분마다 무료 상자를 주고, 상자에서 무작위로 모자나 겉모습이 나온다. 상점 페이지는 등급별 확률(흔함 90%, 전설 50만분의 1)을 밝히고, 얻은 것은 Steam에서 주고받고 사고판다. ([Bongo Cat](https://store.steampowered.com/app/3419430/Bongo_Cat/), [mejoress 확률 안내](https://www.mejoress.com/bongo-cat-item-drop-chances-guide/), [games.gg 거래 안내](https://games.gg/bongo-cat/guides/how-to-trade-in-bongo-cat-and-gift-items-to-friends/))
- 배울 점: 무엇을 어떻게 얻는지 상점 페이지에 숨기지 않고 적었다. 우리는 확률 자체가 없지만, 항목을 여는 방법과 조건을 카드와 자세히 보기에 다 적는다는 점은 같다.
- 쓰지 않을 점: 무작위 보상, 등급, 되팔기. 집중을 돕는 짝이 "다음 상자"를 기다리게 만들면 안 된다.

**MateEngine** [문서]

- 자기 VRM을 넣어 쓰는 데스크톱 짝이고, 열린 소스다. 상점 페이지는 맞춤 모델을 쓰려면 .vrm 파일을 주는 웹사이트에서 받아 오라고 하고, 남이 만든 모델의 품질은 책임지지 않는다고 적는다. 창작마당도 있다. ([MateEngine](https://store.steampowered.com/app/3625270/MateEngine/))
- 배울 점: 사용자는 자기 캐릭터를 넣고 싶어 한다. 우리 캐릭터 갈래도 폴더로 넣을 수 있게 두되, 조건(`character.original`, `age`)을 검사한다. 남의 캐릭터를 넣는 일을 마켓이 돕지 않는다.
- 쓰지 않을 점: 남이 만든 캐릭터를 어디서 받을지와 그 조건을 확인하는 일을 모두 사용자와 바깥 사이트에 맡기는 것. 우리는 사용자 폴더에 넣은 캐릭터도 `license`와 `character` 칸을 검사해 모자라면 "문제 있는 항목"으로 보낸다. VRM 파일 안의 조건과 맞춰 보는 것은 아직 없어 M6에 적었다. 바깥 사이트로 가는 길은 마켓에 두지 않는다.

## 4. 화면 요소별로 모은 것

"지금"은 [우리] 표시다. 2026-12-22 main `0bd56e5`에서 마켓을 켜 보고 코드를 읽었다.

| 요소 | 잘하는 곳 | 우리가 가져올 것 | 지금 |
|---|---|---|---|
| 둘러보기 | 카카오(최신순), Steam 창작마당 | 모음(`schema/collections.json`)마다 한 줄, 새로 들어온 것 한 줄 | 있음(`ui/market_view.gd`의 `_draw_home`). 첫 띠의 설명이 안에 든 것과 다름(M16) |
| 갈래 | BOOTH(갈래별 수), Wallpaper Engine(종류) | 왼쪽 메뉴에 갈래와 수 | 있음(`_draw_nav`) |
| 찾기 | Sims 갤러리(이름, 꼬리표), FF14(미리보기 안에서 찾기) | 이름, 한 줄 설명, 꼬리표, 첫소리만 쳐도(ㅋㄷㄱ → 카디건) | 있음(`core/korean.gd`, `core/catalog.gd`) |
| 정렬 | Steam(인기, 최신, 갱신), 카카오(인기, 최신) | 최근 등록순, 이름순, 용량 작은 순. 인기순은 셀 수 없으니 넣지 않는다 | 있음(`Catalog.SORTS`) |
| 걸러 보기 | Wallpaper Engine, Sketchfab, [Baymard](https://baymard.com/blog/how-to-design-applied-filters)(켠 조건이 한눈에 보여야 함), [NN/g](https://www.nngroup.com/articles/applying-filters/)(결과 수) | 연 항목만, 새 항목만, 지금 캐릭터에 맞는 것, 꼬리표, 조건 지우기, 결과 수 | 있음 |
| 연 것만 보기 | Sims "My Library", Minecraft 옷장 | "연 항목" 메뉴, 쓰는 중 표시("입는 중", "적용 중") | 있음 |
| 새로 들어온 것 | 카카오 최신순 | `released`가 30일 안이면 "새 항목". 남은 날 수는 보이지 않는다 | 있음(`config.json`의 `new_days`) |
| 미리보기 | 동물의 숲, FF14, VRChat, 카카오, Steam 포인트 | 갈래마다 진짜 미리보기(6.1의 표) | 대부분 있음. 방과 계절은 실패(7장) |
| 자세히 보기 | App Store, Unity, Sketchfab | 크기, 만든 이, 조건, 맞는 캐릭터, 어울리는 것, 판, 나온 날 | 있음. 필요한 것, 만든 이 주소, 연 때의 조건은 없음 |
| 불러오는 중 | [NN/g 응답 시간](https://www.nngroup.com/articles/response-times-3-important-limits/), [NN/g 뼈대 화면](https://www.nngroup.com/articles/skeleton-screens/)(1초 안이면 표시가 오히려 거슬리고, 10초가 넘으면 진행 막대) | 카드 그림을 먼저 깔고, 늦을 때만 막대 | 있음. 기다리는 시간 조정 권고(M7) |
| 실패 | Wallpaper Engine 도움말, Sims(빠진 콘텐츠) | 왜 안 되는지 한 줄과 "다시 시도". 읽지 못한 폴더는 고칠 방법과 함께 목록으로 | 있음("문제 있는 항목"). 글에 `kind`, `thumb.png` 같은 칸과 파일 이름이 그대로 나옴(M15) |
| 빈 화면 | Lively(넣는 길이 화면에), Shimeji-ee | 왜 비었는지 쉬운 말 한 줄, 내 항목 폴더 열기, 다시 찾기 | 부족. "폴더에 item.json을 넣으면 나타납니다."처럼 파일 이름이 나오고 폴더로 가는 길이 없음(M3) |
| 만든 이와 조건 | VRoid/VRM, Sketchfab | 칸마다 가능/불가, 조건 전문 주소 | 있음. 주소를 누를 수 없음(M4) |

## 5. 쓰지 않을 것

`docs/DECISIONS.md`가 이미 정했다. "급하게 만드는 표시(남은 시간, 한정, 뽑기)는 쓰지 않는다", "포인트가 모자라서 못 여는 일, 호감도나 단계로 잠그는 일이 없어야 한다", "실제 돈을 받는 기능은 만들지 않는다". 조사에서 찾은 것을 더해 구체적인 목록으로 만든다.

| 번호 | 쓰지 않을 것 | 예 | 근거 |
|---|---|---|---|
| X1 | 남은 시간, 마감, 카운트다운 | "3시간 남음", "오늘까지" | 가짜 긴급함은 대표적인 속임 설계다 [문서]([deceptive.design](https://www.deceptive.design/types/fake-urgency)). FTC의 2022년 다크패턴 보고서도 기간이 정해지지 않은 제안에 붙인 카운트다운을 예로 든다 [법]([FTC 2022-09](https://www.ftc.gov/news-events/news/press-releases/2022/09/ftc-report-shows-rise-sophisticated-dark-patterns-designed-trick-trap-consumers)). EU 소비자보호기관 연합(CPC)은 2025년 3월 21일 Star Stable Online에 대한 공동 입장에서 "기간 한정으로 사게 하는 것" 같은 압박 기법으로 아이들이 게임 화폐와 콘텐츠를 사게 했다고 짚었다 [법]([EU 집행위](https://commission.europa.eu/live-work-travel-eu/consumer-rights-and-complaints/enforcement-consumer-protection/coordinated-actions/social-media-online-games-and-search-engines_en), [공동 입장 PDF](https://commission.europa.eu/document/download/030ff1d8-526e-4807-8a7e-1505f9e235d9_en?filename=Common%20Position%20on%20Star%20Stable%20Online%20.pdf)) |
| X2 | 한정, 품절, 남은 수 | "한정판", "곧 사라짐" | 가짜 희소성. 디지털 항목은 품절될 수 없다 |
| X3 | 뽑기, 무작위 상자, 등급, 천장 | Infinity Nikki, Bongo Cat | 한국은 2024년 3월 22일부터 확률형 아이템 확률 공개가 의무다 [법]([문체부](https://www.mcst.go.kr/kor/s_notice/press/pressView.jsp?pSeq=20938)). Apple 심사 지침 3.1.1. 우리는 공개할 확률이 없도록 아예 두지 않는다 |
| X4 | 날마다 바뀌는 진열, 출석 보상 | "오늘의 상점", "7일 연속 접속" | 놓칠까 봐 매일 켜게 만든다. 집중 앱의 목적과 어긋난다 |
| X5 | 돈으로 사는 화폐, 묶음 판매 | 젬, 크레딧, "1,000+200 보너스" | EU CPC의 게임 속 화폐 핵심 원칙(2025-03-21)은 값을 실제 돈으로 분명히 보이고, 아이들처럼 약한 이용자를 헤아려 게임과 판매를 설계하라고 한다 [법]([EU 집행위](https://commission.europa.eu/live-work-travel-eu/consumer-rights-and-complaints/enforcement-consumer-protection/coordinated-actions/social-media-online-games-and-search-engines_en), [Linklaters 정리](https://techinsights.linklaters.com/post/102k6t4/game-changer-eu-introduces-consumer-protection-guidance-for-in-game-virtual-curr)). 우리는 실제 돈을 받지 않는다(DECISIONS) |
| X6 | 한 번 눌러 바로 빠지는 결제, 헷갈리는 단추 배치, 미리보기 중 차감 | Fortnite | FTC는 Epic이 헷갈리는 단추로 원치 않는 결제를 하게 했다며 2억 4,500만 달러 환불을 명령했다. 미리보기 중이나 로딩 화면에서 결제된 일도 짚었다 [법]([FTC 2022](https://www.ftc.gov/news-events/news/press-releases/2022/12/fortnite-video-game-maker-epic-games-pay-more-half-billion-dollars-over-ftc-allegations), [FTC 2024 환불](https://www.ftc.gov/news-events/news/press-releases/2024/12/ftc-sends-refund-payments-consumers-impacted-epic-games-unlawful-billing-practices)) |
| X7 | 숨긴 취소, 되돌리기 없음 | 환불 단추를 깊이 숨김 | FTC Epic 건. 한국 전자상거래법의 "취소·탈퇴 방해" [법]([뉴시스 Q&A](https://www.newsis.com/view/NISX20250213_0003063585), [법률신문](https://www.lawtimes.co.kr/news/articleView.html?idxno=205545)) |
| X8 | 미리 골라 둔 선택, 한쪽만 눈에 띄는 단추 | "추천 묶음"이 미리 체크됨 | 한국 전자상거래법의 "특정옵션 사전선택", "잘못된 계층구조" |
| X9 | 반복 간섭 | 닫아도 다시 뜨는 마켓 알림 | 한국 전자상거래법의 "반복 간섭". 집중을 깨뜨린다 |
| X10 | 캐릭터가 조르거나 서운해하는 말 | "하린이 새 옷을 기다려요", "안 열면 슬퍼요" | 짝에게 든 정을 이용한 압박이다. 죄책감이나 부끄러움을 건드려 고르게 하는 "confirmshaming"과 같은 갈래다 [문서]([deceptive.design](https://www.deceptive.design/types/confirmshaming)). 하린은 마켓을 권하지 않고, 사용자가 연 것에만 반응한다 |
| X11 | 가짜 인기, 남의 숫자 | "지금 120명이 보는 중" | 우리는 셀 수단이 없다. 지어낸 숫자는 속임이다 |
| X12 | 호감도, 단계, 날짜로 잠그기 | "레벨 10에 열림" | DECISIONS 1번 |
| X13 | 되팔기, 거래 | Bongo Cat의 Steam 장터 | 돈이 오가는 길이 생긴다 |
| X14 | 빨간 점, 숫자 알림으로 마켓 부르기 | 메뉴 옆 "N" 표시 | 집중을 깨뜨린다. 새 항목은 마켓 안에서만 알린다 |
| X15 | 값을 나눠 보이기, 몰래 이어지는 구독 | 처음엔 일부 값만 보이고 여는 순간 더 듦, 무료 체험이 저절로 유료로 | 한국 전자상거래법의 "순차공개 가격책정", "숨은 갱신". 우리는 구독이 없고, 나중에 포인트를 켜도 카드와 자세히 보기에 처음부터 전체 값을 보인다 |
| X16 | 안에 없는 것을 약속하는 글(미끼 문구) | 띠에 "산타 옷, 트리와 전구, 눈 오는 창가"라고 적고 열어 보면 테마 하나뿐(2026-12-22 우리 처음 화면, 7장 C19) | 기대를 이용해 헷갈리게 하는 말은 "trick wording"이라는 속임 설계다 [문서]([deceptive.design](https://www.deceptive.design/types/trick-wording)). 무료라도 약속과 다르면 믿음이 깨진다. 띠와 모음의 글은 안에 든 항목에서 만든다(M16) |
| X17 | 일부러 기다리게 하고 돈이나 광고로 풀어 주기 | 무료 회원은 받기 속도를 묶고 유료 회원은 풀어 줌(Nexus Mods) | 기다림을 팔면 기다림을 늘릴 까닭이 생긴다 [문서]([Nexus Mods 도움말](https://help.nexusmods.com/article/96-download-speed-caps-adblockers-and-different-types-of-membership)). 우리는 여는 데 일부러 기다림을 두지 않고, 포인트 속도는 모두 같다 |

## 6. 우리 마켓에 줄 권고

파일 경로는 `godot/` 아래 기준이다. 마켓 모듈은 `modules/market/`이다.

### 6.1 이미 된 것 (유지)

| 권고 | 근거 | 파일 | 확인하는 법 |
|---|---|---|---|
| 지금은 모두 무료, 한 번 눌러 연다. `free_mode`만 끄면 포인트로 바뀐다 | Steam 포인트, Spirit City | `modules/market/config.json`(`free_mode: true`), `core/entitlement.gd`(`check`, `open`: 열 수 있는지 정하는 곳은 여기 하나), `ui/card.gd`, `ui/detail.gd`("무료로 열기") | 시험 `test_everything_opens_free`, `test_points_when_free_mode_is_off`, UI 시험 `test_one_click_opens_and_undo` |
| 여는 단추가 쓰는 단추로 바뀌고, 방금 한 것은 되돌린다 | FTC Epic(되돌리기와 취소가 쉬워야 함) | `ui/detail.gd`(`act`, `undo`), `market.gd`(`use`, `take_back`) | 시험 `test_use_and_undo` |
| 미리보기는 저장과 다른 모듈을 바꾸지 않고, 닫으면 원래대로다 | 동물의 숲 탈의실, VRChat(나만 보는 입어 보기) | `core/sandbox.gd`(사본만 읽히는 가짜 ctx), `core/preview_stage.gd`(`leave`, `clear`) | 시험 `test_preview_changes_nothing`, `test_leaving_cancels_loading`, UI 시험 `test_real_preview_changes_nothing` |
| 폴더 하나와 `item.json` 하나면 저절로 나타난다 | Steam 창작마당, Lively, Shimeji-ee | `core/catalog.gd`(`scan`: `res://modules`, `res://assets`, `user://market`을 훑는다), `market.gd`(`rescan`), `schema/item.schema.json`, `schema/validator.gd` | 시험 `test_scan`, `test_bad_manifest_messages`. 손으로 보는 법은 7장 C6 |
| 사용자가 넣은 폴더의 코드는 돌리지 않는다 | Lively(프로그램형 배경 경고) | `schema/validator.gd`, `providers/games.gd`(함께 온 게임만 올림) | 시험 `test_user_folder_runs_no_code` |
| 찾기, 정렬, 걸러 보기, 결과 수, 조건 지우기 | Wallpaper Engine, Baymard, NN/g | `core/catalog.gd`(`query`), `core/korean.gd`, `ui/market_view.gd`(`_draw_filters`, `_draw_list`) | 시험 `test_korean_search`, `test_filters_and_sort` |
| 옷을 불러오다 실패하면 까닭 한 줄과 "다시 시도"가 있고, 반쯤 입은 모습이 남지 않는다 | Wallpaper Engine 도움말 | `ui/detail.gd`("다시 시도"), `core/preview_stage.gd` | UI 시험 `test_broken_outfit_falls_back`, `test_leave_while_loading` |
| 메모리 한도 안에서 미리보기를 들고 놓는다 | Wallpaper Engine(멈추고 비우기), Shimeji-ee | `config.json`의 `preview`, `core/preview_stage.gd`, `core/thumbs.gd`, `core/memory.gd` | 시험 `test_preview_memory_limit` |

빈 화면(`_draw_empty`)과 "문제 있는 항목"(`_draw_broken`)은 다음에 할 일을 보이기는 하지만 글에 파일과 칸 이름이 그대로 나와 유지할 것이 아니다. M3과 M15로 옮겼다.

**갈래마다 미리보기** (DECISIONS: "미리보기가 핵심이다"). 이 표는 만들어 둔 것이다. main `0bd56e5`에서 방과 계절만 실패한다(7장 결과).

| 갈래 | 미리보기 | 파일 | 배운 곳 |
|---|---|---|---|
| 옷 | 하린이 입고 돌려 본다. 서기, 인사, 팔 벌리기. 전신, 상반신, 얼굴, 신발. 낮, 노을, 밤. 지금 옷과 비교 | `preview/doll_preview.gd`, `preview/turntable.gd`, `preview/poser.gd`, `preview/recolor.gd` | 동물의 숲, FF14, VRChat |
| 캐릭터 | 같은 무대에 세운다 | `preview/doll_preview.gd` | VRChat |
| 동작 | 그 자리에서 재생한다. 동작을 골라 다시 재생하고, 거리와 빛을 바꾼다 | `preview/doll_preview.gd`(캐릭터 모듈의 몸을 빌린다) | 카카오(쓰이는 모습 그대로) |
| 표정 | 얼굴에 바로 띄운다 | `preview/doll_preview.gd` | 카카오 |
| 미니게임 | 혼자 노는 시연, 직접 해 보기. 점수와 기록은 남지 않는다 | `preview/game_preview.gd` | 앱 장터의 미리보기 영상 |
| 노트 서식 | 노트 모듈의 진짜 속지 한 장. 펜으로 그어 볼 수 있고 저장되지 않는다 | `preview/note_preview.gd` | 카카오(쓰이는 자리에서) |
| 테마 | 진짜 화면 조각을 그 테마로 그린다. 밝게/어둡게, 글자 100/125/150% | `preview/theme_preview.gd` | Steam 포인트(내 프로필에 어떻게 보이나) |
| 방과 계절 | 정한 자리에서 고개를 돌려 본다. 낮, 노을, 밤. 지금은 방 모듈의 미리보기가 없어 빈 칸과 실패 상자가 뜬다(그림 `room`) | `preview/room_preview.gd` | Wallpaper Engine(적용 전 미리보기) |
| 목소리 | 누를 때만 소리를 낸다. 들어 볼 문장을 보인다 | `preview/voice_preview.gd` | 카카오(소리 미리 듣기) |

### 6.2 더할 것

각 줄은 무엇을, 왜(근거), 어디를, 다 됐는지 어떻게 보는지다. 마켓 모듈의 주인이 고른다. 순서는 중요한 차례다.

| 번호 | 무엇 | 근거 | 고칠 곳 | 다 됐는지 보는 법 |
|---|---|---|---|---|
| M1 | 모든 카드에 진짜 그림이 있고, 같은 갈래 카드끼리 카드 크기에서 서로 구별되게 한다. ① "평소의 방"(`room_pack.plain`)은 "방과 계절"과 "연 항목"에서 아이콘만 나온다. ② 테마 카드 넷(원고지, 이끼 정원, 자두 잉크, 전나무와 리본)은 같은 플래너 화면을 색만 바꿔 찍어서 카드 크기에서는 거의 같다. 테마마다 다른 점(강조색 면, 바탕, 종이 질감)이 카드의 절반 넘게 차지하도록 찍는다. ③ 글자 150%(`home_150`)에서는 첫 줄 카드가 그림 대신 아이콘으로 찍혔다. ④ 사용자 폴더에 넣은 항목은 그림이 없으면 아이콘이다. 테마라면 색 견본처럼 그 항목으로 그림을 만들어 준다. ⑤ 방 미리보기는 `tests/shots.gd`의 `room` 장면으로 찍는다(2차에 더했다). 지금은 빈 칸과 실패 상자가 찍힌다. 목소리 갈래는 `tools/shoot_thumbs.gd`가 일부러 찍지 않으니 목소리 카드도 함께 본다 [우리] | SHIP-GATE 바로 탈락 "빈 그림", 사용자 피드백 "썸네일이 자리표시 아이콘뿐"(main `godot/docs/FEEDBACK.md`의 마켓). 모든 장터가 카드마다 그림을 둔다 | `tools/shoot_thumbs.gd`(방과 계절, 테마 구도), `core/thumbs.gd`, `ui/market_view.gd`(`_wake`), `tests/shots.gd` | 함께 온 항목마다 `thumbs.path_of(entry)`가 비지 않는 시험. 같은 갈래 카드 그림을 64×64로 줄여 서로 견줄 때 평균 차이가 정한 값보다 큰 시험. 그림 `home`, `home_150`, `owned`, `room`에 아이콘 카드가 없다 |
| M2 | "필요한 것"(`requires`)을 자세히 보기에 보이고, 필요한 항목은 함께 연다. 없는 모듈이 필요하면 열기 단추에 까닭을 적는다 | Sims 4 갤러리, Nexus Mods, Steam 창작마당 | `ui/detail.gd`(`_facts`), `core/entitlement.gd`(`check`, `open`), `core/catalog.gd` | 필요한 것이 있는 시험 항목을 열면 둘 다 "연 항목"에 들어간다 |
| M3 | 빈 화면을 쉬운 말로 바꾸고 사용자 폴더로 가는 길을 둔다. 지금 빈 갈래는 "항목이 없습니다 / 폴더에 item.json을 넣으면 나타납니다."라고만 하고 어느 폴더인지, 어떻게 가는지 없다 [우리]. 바꿀 글의 예: "아직 이 갈래에 항목이 없습니다. 내 항목 폴더에 항목을 넣으면 여기에 나옵니다." 그 아래에 실제 폴더 위치 한 줄(운영체제 경로, 복사할 수 있게), "내 항목 폴더 열기"(`user://market`을 만들고 연다), "다시 찾기", "만드는 법"(도움말로 보낸다)을 둔다. `item.json` 같은 파일 이름은 화면에 쓰지 않고 "만드는 법"에서 설명한다. "연 항목"에도 같은 단추를 두고, 창이 다시 앞으로 올 때도 다시 찾는다 | Lively(끌어다 놓기), Shimeji-ee(폴더 넣기), SHIP-GATE 바로 탈락 "화면에 개발용 글" | `ui/market_view.gd`(`_draw_empty`, `_draw_nav`), `market.gd`(`rescan`) | 그림 `empty`(빈 갈래. `tests/shots.gd`가 목소리 항목을 목록에서 빼고 그 갈래를 연다)에 파일 이름이 없고 폴더 열기 단추와 폴더 위치가 있다. 앱을 끄지 않고 폴더를 넣은 뒤 "다시 찾기"를 누르면 카드가 생긴다 |
| M4 | 만든 이의 주소(`credits[].url`)를 누를 수 있게 한다 | Sketchfab(만든 이 이름과 주소를 함께) | `ui/detail.gd`(`_maker`) | 주소가 있는 만든 이 줄이 단추다 |
| M5 | 연 때의 판과 조건 이름을 함께 적는다: `owned[id] = { at, price, version, license }`. 판이 바뀐 항목은 자세히 보기에 "고친 판"을 한 줄 적는다 | Sketchfab(받은 때의 조건이 남는다), Steam 창작마당(고친 판 있음) | `core/entitlement.gd`(`open`), `core/shelf.gd`(판 올림과 예전 판 읽기, MODULE-CONTRACT) | 시험 `test_migration`에 예전 판 기록을 읽는 경우를 더한다 |
| M6 | 캐릭터 항목의 VRM 조건과 `item.json`을 맞춰 본다. VRM이 `personalNonProfit`인데 `license.commercial`이 참이거나, VRM이 재배포를 막는데 `redistribute`가 참이면 문제 항목으로 보낸다 | VRoid/VRM 1.0 메타 | `schema/validator.gd` 또는 캐릭터 갈래의 provider | 어긋난 시험 VRM이 "문제 있는 항목"에 고칠 방법과 함께 나온다 |
| M7 | "불러오는 중" 표시를 띄우기까지 기다리는 시간(`WAIT = 0.15`초)을 늘린다. 카드 그림(`_still`)이 이미 깔려 있으므로 0.5~1초 뒤에 띄워도 된다 | NN/g(1초 안의 깜박임은 거슬린다) | `ui/detail.gd`(`WAIT`) | 빠른 항목에서 "불러오는 중"이 깜박이지 않는다 |
| M8 | 불리한 점 딱지. `size.vram_mb`가 큰 항목에 "그래픽 메모리 많이 씀" | F-Droid Anti-Features | `ui/detail.gd`(`_build_info`의 딱지 줄) | 큰 시험 항목에 딱지가 붙는다 |
| M9 | 함께 온 항목의 문제는 시험이 막고, 화면의 "문제 있는 항목"은 사용자 폴더 것만 센다. 지금 미니게임 4개가 `thumb.png`가 없어 처음 화면 메뉴에 "문제 있는 항목 4"가 뜬다 [우리] | Wallpaper Engine(사람이 본 것만) | `ui/market_view.gd`(`_draw_nav`), 미니게임 항목의 그림 | 처음 화면 메뉴에 "문제 있는 항목"이 없다 |
| M10 | 남이 만든 항목이면 카드 둘째 줄에 만든 이를 적는다 | BOOTH | `ui/card.gd` | 만든 이가 SeatMate가 아닌 시험 항목의 카드에 이름이 나온다 |
| M11 | 만든 이와 조건을 한곳에 모아 보는 화면이나 파일을 만든다. 모든 `item.json`의 `credits`와 `license`에서 만든다 | SHIP-GATE "팔 때 필요한 것: 만든 이와 조건 목록", Sketchfab | 마켓 메뉴 아래 한 줄, 또는 `tools/`에 목록을 뽑는 스크립트 | 목록의 항목 수가 마켓 항목 수와 같다 |
| M12 | **2차에 만들었다.** 금지 낱말 시험 `test_no_urgency_words`. 낱말은 `schema/urgency_words.txt` 한곳에 한 줄에 하나씩 두고, C13의 grep(`-f`)과 이 시험이 같은 파일을 읽는다. 시험은 ① 보기 글 32개(`tests/fixtures/urgency_samples.txt`, 5장 X1~X5, X10, X11, X15의 예)가 모두 걸리는지, ② 마켓이 실제로 보여 주는 글, 곧 `catalog.entries` 하나하나의 항목 전체(다른 모듈의 provider가 만든 미니게임과 노트 서식 항목, 사용자 폴더 항목까지), `catalog.collections`, `catalog.kinds`의 모든 글에 낱말이 없는지, ③ 사용자 폴더에 심은 항목을 잡는지 본다. 두 파일이 CRLF로 꺼내지면 grep `-f`가 아무것도 찾지 못하므로 `modules/market/.gitattributes`가 LF로 고정하고, 시험도 줄 끝에 `\r`이 없는지 본다. `ui/`의 화면 글은 C13 ①이 본다 | 5장(X1~X5, X10, X11, X15, X16) | `tests/run.gd`, `schema/urgency_words.txt`, `tests/fixtures/urgency_samples.txt` | `run.gd`가 이 시험을 통과한다. 일부러 `schema/collections.json`의 모음 설명에 "오늘까지만 Sale"을 넣으면 이 시험과 C13 ①이 함께 걸고, 되돌리면 둘 다 조용하다(2차에 해 봄) |
| M13 | 목소리 항목의 자세히 보기에 "만든 방법: 합성" 또는 "본인 동의 녹음"(`payload.origin`)과 엔진을 적는다 | App Store 개인정보 표시, SHIP-GATE "실제 사람의 목소리" 바로 탈락 | `providers/builtin.gd`(`facts`의 voice) 또는 목소리 provider | 그림 `voice`의 "정보"에 한 줄이 있다 |
| M14 | (나중에 `free_mode`를 끌 때) 값과 잔액을 열기 전에 보이고, 연 뒤 되돌리면 포인트도 돌려준다(이미 `take_back`이 한다). 포인트는 사라지지 않고, 거래하지 않고, 돈으로 사지 않는다 | Steam 포인트, Spirit City, EU CPC | `core/entitlement.gd`, `core/shelf.gd`, `market.gd`(`_on_focus`) | 시험 `test_points_when_free_mode_is_off`에 잔액 표시와 되돌리기를 더한다 |
| M15 | "문제 있는 항목"의 글을 쉬운 말로 바꾼다. 지금은 검사기 글이 그대로 나온다: "kind: 빠졌습니다. 갈래 항목을 넣으세요", "thumbnail: 파일이 없습니다: thumb.png", 그리고 개발 폴더 경로(`D:/…/dev/modules/minigames/games/cans`) [우리]. 칸 이름을 사람 말로 옮긴다(예: "갈래가 적혀 있지 않습니다. 옷인지 테마인지 적어 주세요", "카드 그림 파일을 찾지 못했습니다"). 칸 이름과 파일 이름 같은 자세한 것은 화면에 쓰지 않고 "고칠 내용 복사" 단추로 클립보드에 넣거나 진단 기록에 남긴다. 함께 온 항목은 M9에 따라 이 목록에 나오지 않는다 | SHIP-GATE 바로 탈락 "화면에 개발용 글", R19 "무엇을 하면 되는지 쉬운 말로" | `ui/market_view.gd`(`_draw_broken`), `schema/validator.gd`(`line`, 칸 이름 표 `NAMES`) | C6에서 `"kind"`를 지운 화면에 영어 칸 이름, 파일 이름, `res://`나 개발 폴더 경로가 없다 |
| M16 | 모음 띠와 줄의 설명을 안에 든 항목에서 만든다. 지금 처음 화면의 첫 띠는 `schema/collections.json`에 고정된 "산타 옷, 트리와 전구, 눈 오는 창가"를 보이는데, 크리스마스 모음에 든 것은 테마 "전나무와 리본" 하나뿐이고 단추는 "1개 모두 보기"다 [우리]. 설명은 들어 있는 항목 이름 몇 개로 만들거나(예: "전나무와 리본"), 고정 설명은 그 말에 맞는 항목이 모두 들어왔을 때만 쓴다. 항목이 셋보다 적은 모음은 첫 띠로 올리지 않는다(지금은 첫 모음만 이 규칙에서 빠진다, `_draw_home`) | X16(미끼 문구), 사용자 피드백 "크리스마스 배너가 밋밋하다"(main `godot/docs/FEEDBACK.md`) | `ui/market_view.gd`(`_draw_home`, `_banner`), `schema/collections.json` | 모음마다 띠 글에 나오는 낱말이 안에 든 항목 이름이나 갈래에 있다는 시험. 그림 `home`의 첫 띠가 안에 든 것과 맞다 |

## 7. 심사 체크리스트

### 준비

윈도우 기준이다. `godot_console`과 `godot`는 `C:\Applications\Godot_v4.8-stable_win64\`에 있는 것을 쓴다.

```sh
cd godot
python modules/market/tools/sync_dev.py                                    # 다른 모듈과 에셋을 시험 프로젝트에 복사
godot_console --headless --path modules/market/dev --import                # 처음 한 번
godot_console --headless --path modules/market/dev -s res://modules/market/tests/run.gd
godot_console --headless --path modules/market/dev -s res://modules/market/tests/run_ui.gd
godot --path modules/market/dev -s res://modules/market/tests/shots.gd -- home home_150 home_dark owned outfit character motion expression game note theme voice search search_none empty room
```

마지막 줄은 그림 16장을 `modules/market/dev/shots/`에 남긴다: `home`, `home_dark`, `outfit`, `character`, `motion`, `expression`, `game`, `note`, `theme`, `empty`, `room`(1920×1080), `home_150`, `search`, `search_none`, `voice`(1280×720), `owned`(1280×871). 아래 표가 부르는 그림은 모두 이 16장이다.

- `empty`: 항목이 하나도 없는 갈래. 노트 서식은 이제 진짜 속지가 있어서 `note`로는 빈 화면을 볼 수 없다. 그래서 `tests/shots.gd`의 `_empty`가 목소리 항목을 목록에서 빼고, 다른 모듈이 "목소리" 갈래를 열어 달라고 한 것처럼 그 갈래를 연다. 빈 갈래는 왼쪽 메뉴에서 숨으므로 사용자는 이렇게 다른 모듈에서 들어와야 이 화면을 본다.
- `room`: "평소의 방" 자세히 보기와 그 미리보기.

고개 돌리기와 낮·노을·밤 바꾸기, C6, C8은 데모를 켜서 손으로 본다. 데모는 `godot --path modules/market/dev`로 켠다(`demo.tscn`). 사용자 폴더는 `%APPDATA%\Godot\app_userdata\SeatMate market module (dev)\market\`이다.

### 항목

| 번호 | 볼 것 | 어떻게 | 통과 |
|---|---|---|---|
| C1 | 이 문서가 다섯 갈래(게임 속 옷 가게, 캐릭터·모델 장터, 꾸미기 창작마당, 앱 장터, 짝 앱 상점)를 모두 다루고, 서비스마다 배울 점, 쓰지 않을 점, 링크가 있다 | 2장과 3장을 읽는다. 아래 "C1 세기"를 돌린다 | 다섯 갈래가 모두 있고, 3장의 굵은 서비스 이름 25개 하나하나에 배울 점, 쓰지 않을 점, 링크가 하나 이상 있다 |
| C2 | 모든 항목이 무료이고 한 번 눌러 열린다 | `run.gd`의 `test_everything_opens_free`. 그림 `home`, `outfit`에서 카드는 "무료", 자세히 보기는 "무료로 열기" | 포인트, 값, 잠금 글이 없다 |
| C3 | 열기 → 쓰기 → 되돌리기 | 데모에서 옷 하나를 "무료로 열기", "되돌리기", 다시 열고 "입기", "되돌리기". UI 시험 `test_one_click_opens_and_undo` | 열기 뒤 되돌리면 연 기록이, 입기 뒤 되돌리면 입던 옷이 처음으로 돌아간다 |
| C4 | 갈래마다 진짜 미리보기 | 그림 `outfit`, `character`, `motion`, `expression`, `game`, `note`, `theme`, `voice`, `room`. 방은 데모에서도 본다: 왼쪽 메뉴 "방과 계절" → "평소의 방" 카드 → 미리보기 칸을 끌어 고개를 돌려 보고, 낮·노을·밤을 바꾼다 | 정지 그림이 아니라 움직이거나 만질 수 있고, 실패 상자가 없다. 방 미리보기에는 방이 보이고, 빈 칸이나 "방 모듈의 미리보기가 아직 없어…" 상자가 없다 |
| C5 | 미리보기가 아무것도 바꾸지 않는다 | `test_preview_changes_nothing`, `test_real_preview_changes_nothing`. 손으로: 다른 옷 미리보기에서 색과 자세를 바꾼 뒤 "목록으로" | 입은 옷, 테마, 저장 파일이 그대로다 |
| C6 | 폴더 하나로 나타난다 | 사용자 폴더에 `theme\judge\item.json`을 아래 내용으로 넣고 데모를 다시 켠다. 왼쪽 "테마"를 본다. 그다음 `"kind"` 줄을 지우고 "문제 있는 항목"의 "다시 찾기"를 누른다(또는 데모를 다시 켠다). 다 보면 `theme\judge` 폴더를 지운다 | 처음에는 "테마"에 "심사용 색"이 "직접 넣음" 딱지와 함께 나온다. 고장 내면 "문제 있는 항목"에 그 폴더가 고칠 방법과 "폴더 열기"와 함께 나온다. 글은 C18도 지켜야 한다 |
| C7 | 찾기 | 그림 `search`(ㅋㄷㄱ), `search_none`(잠수함) | 카디건이 나온다. 없을 때는 "찾는 항목이 없습니다"와 "조건 지우기" |
| C8 | 정렬과 걸러 보기 | 데모에서 정렬 3가지와 걸러 보기 칩을 켠다 | 결과 수가 바뀌고, 켠 조건이 보이고, "조건 지우기"로 한 번에 돌아온다. 정렬 단추의 펼침 화살표가 바탕과 구별되어 보인다(사용자 피드백 "정렬 화살표가 거의 보이지 않는다") |
| C9 | 연 것만 보기, 새로 들어온 것 | 그림 `owned`, `home` | 쓰는 중인 것에 "입는 중"이나 "적용 중"이 있다. "새 항목"에 남은 날 수가 없다 |
| C10 | 자세히 보기 정보 | 그림 `outfit` | 크기, 만든 이, 조건(상업 이용, 수정, 재배포), 조건 전문, 어울리는 것, 판, 나온 날이 있다 |
| C11 | 불러오는 중과 실패 | `run_ui.gd`의 `test_broken_outfit_falls_back`, `test_leave_while_loading` | 실패하면 까닭 한 줄과 "다시 시도"가 있고, 반쯤 입은 모습이 보이지 않는다 |
| C12 | 만든 이와 조건이 모든 항목에 있다 | `run.gd`의 `test_real_items_are_valid` | 통과 |
| C13 | 급하게 만드는 표시가 없다 | 아래 "C13 낱말 검사" 네 줄. `run.gd`의 `test_no_urgency_words`. 그림 16장을 훑어본다 | ④가 0줄이다(낱말 목록이 보기 글을 모두 잡는다). ①②③은 0줄이거나, 나온 줄이 모두 아래 "알고 둔 줄" 표에 있다. 시험이 통과한다. 화면에 남은 시간, 한정, 뽑기, 확률, 빨간 숫자 알림이 없다 |
| C14 | 잠금이 없다 | 아래 잠금 낱말 검사 | 잠그지 않는다는 주석 한 줄 말고는 없다 |
| C15 | 빈 그림이 없고, 카드끼리 구별된다 | 그림 `home`, `home_150`, `home_dark`, `owned`. 데모의 "방과 계절" 목록 | 모든 카드에 그 항목의 진짜 그림이 있다(갈래 아이콘만 있는 카드가 없다). 같은 갈래 카드끼리 이름을 가리고 봐도 서로 다른 것으로 구별된다 |
| C16 | 함께 온 항목 때문에 "문제 있는 항목"이 뜨지 않는다 | 그림 `home`의 왼쪽 메뉴 | 메뉴에 "문제 있는 항목"이 없다 |
| C17 | 겉모습을 베끼지 않았다 | 그림과 이 문서의 서비스들을 견준다 | 남의 로고, 이름, 단추 문구, 배치를 옮긴 것이 없다 |
| C18 | 화면에 개발용 글이 없다 | 그림 `empty`(빈 갈래), C6에서 고장 낸 "문제 있는 항목", 그림 `home`, `outfit`, `voice`의 글 | 파일 이름(`item.json`, `thumb.png` 등), 영어 칸 이름(`kind`, `thumbnail` 등), `res://` 주소, 개발 폴더 경로가 화면 글에 없다. 사용자 폴더의 위치를 "폴더 열기" 단추와 함께 보이는 것은 된다 |
| C19 | 모음 띠의 글이 안에 든 것과 맞다 | 그림 `home`의 첫 띠와 "N개 모두 보기", 그 단추를 눌러 나온 목록(데모) | 띠 글이 말한 것(예: 옷, 장식, 창가)이 목록에 모두 있다. 띠 글이 약속하고 안에 없는 것이 있으면 X16(미끼 문구)으로 실패다 |
| C20 | 글자 150%와 어두운 화면 | 그림 `home_150`, `home_dark` | 글이 잘리거나 겹치지 않고, 어두운 화면에서 글과 단추가 읽힌다. 카드 그림은 C15를 따른다 |

C1 세기(`godot/` 안에서). 3장의 서비스마다 배울 점, 쓰지 않을 점, 링크 수를 한 줄씩 보인다. 마지막 줄은 서비스 수다.

```sh
sed -n '/^## 3\./,/^## 4\./p' docs/research/market.md | awk '
  /^\*\*/ { if (n) print l, x, u, n; n = $0; l = x = u = 0; c++ }
  /^- 배울 점/ { l++ }  /^- 쓰지 않을 점/ { x++ }  /\]\(https?:/ { u++ }
  END { print l, x, u, n; print "서비스", c }'
```

통과: 서비스가 25이고, 모든 줄의 앞 세 숫자(배울 점, 쓰지 않을 점, 링크)가 1 이상이다.

C6에 넣을 `item.json`:

```json
{
  "schema": "seatmate.item/1",
  "id": "theme.judge",
  "kind": "theme",
  "version": "1.0.0",
  "name": "심사용 색",
  "summary": "폴더를 넣으면 나오는지 본다",
  "credits": [{ "name": "심사자", "role": "만듦" }],
  "license": { "name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true },
  "payload": { "colors": { "accent": "#8a3ffc" } }
}
```

C13의 낱말 검사(`godot/` 안에서, Git Bash). 마켓은 `modules/`, `assets/`, 사용자 폴더를 훑고(`core/catalog.gd`의 `ROOTS`, `USER_ROOT`), 미니게임과 노트 서식은 그 모듈의 목록 파일에서 항목을 만든다(`providers/games.gd`, `providers/notes.gd`). 그래서 세 군데를 보고, 낱말 목록이 제 일을 하는지 한 줄 더 본다.

낱말은 `modules/market/schema/urgency_words.txt` 한곳에 한 줄에 하나씩 있다(정규식, 대소문자 가리지 않음). M12의 시험 `test_no_urgency_words`도 같은 파일을 읽는다. 낱말을 더하거나 빼려면 이 파일만 고친다.

```sh
W=modules/market/schema/urgency_words.txt
# ① 마켓 모듈의 코드와 화면 글, 모음 이름(schema/collections.json), 갈래 이름(schema/kinds.json)
grep -rniE -f $W --include=*.gd --include=*.json --include=*.tscn modules/market | grep -v "modules/market/dev/"
# ② 마켓이 훑는 모든 항목 목록(item.json)
grep -rniE -f $W --include=item.json modules assets | grep -v "modules/market/dev/"
# ③ 다른 모듈이 마켓에 넘기는 글(미니게임 manifest.json, 노트 서식 templates.json)
grep -rniE -f $W --include=manifest.json --include=templates.json modules/minigames modules/notes
# ④ 걸려야 할 보기 글 가운데 걸리지 않은 것(0줄이어야 한다)
grep -viE -f $W modules/market/tests/fixtures/urgency_samples.txt
```

낱말 목록이 잡는 것(5장의 예에서 왔다):

| 갈래 | 낱말 | 보기 글 |
|---|---|---|
| X1 남은 시간, 마감 | `남은 ?시간`, `남음`, `남았`, `[0-9]+ ?(초\|분\|시간\|일) ?남`, `오늘까지`, `오늘만`, `까지만`, `이번 ?주만`, `D-[0-9]`, `마감`, `카운트다운`, `countdown`, `ends in`, `곧 사라`, `서두르` | "3시간 남음", "오늘까지", "2일 남았어요", "이번 주만", "D-3", "Sale ends in 5h" |
| X2 한정, 품절, 할인 | `한정`, `limited`, `품절`, `세일`, `할인`, `sale` | "Limited Edition", "LIMITED", "한정판", "기간 한정", "시즌 한정 세트" |
| X3 뽑기, 무작위 | `뽑기`, `가챠`, `gacha`, `확률`, `무작위`, `랜덤`, `random`, `loot`, `상자` | "Gacha", "무작위 상자", "랜덤 박스" |
| X4 출석, 매일 진열 | `출석`, `연속 접속`, `매일 보상`, `오늘의 상점` | "오늘의 상점", "7일 연속 접속", "출석 보상" |
| X5, X15 화폐, 묶음, 체험 | `보너스`, `젬`, `크레딧`, `무료 체험` | "1,000+200 보너스", "젬 500개", "7일 무료 체험" |
| X10, X11 조르기, 가짜 인기 | `명이 보는`, `기다려요`, `슬퍼` | "하린이 새 옷을 기다려요", "안 열면 슬퍼요", "지금 120명이 보는 중" |

보기 글 32줄은 `modules/market/tests/fixtures/urgency_samples.txt`에 있다. 심사자가 고른 19개("3시간 남음"부터 "기간 한정"까지)가 앞의 19줄이다.

걸리지 않는 것: "쉬는 시간"(모음 이름)은 `남은 ?시간`이나 `[0-9]+ ?(…) ?남`에 맞지 않는다. 미니게임 화면의 "남은 캔"도 맞지 않는다. 마켓 밖의 글은 보지 않는다. 사건 대사(`modules/events`)의 "마감 지났네. 고생했어", "아직 남았어"나 사람 모듈(`modules/cast`)의 성격 글 "남의 마감에 유난히 밝다"는 사용자의 진짜 마감을 다루는 말이고 마켓에 나오지 않는다. 그래서 ③은 `modules` 전체가 아니라 `modules/minigames`와 `modules/notes`만 본다.

알고 둔 줄(main `0bd56e5`에서 ①②③을 돌려 나온 것 모두):

| 줄 | 왜 괜찮은가 |
|---|---|
| ① `modules/market/schema/validator.gd:118: _error(at, "%d개까지만 적을 수 있습니다" …)` | 사용자 폴더의 `item.json`에 꼬리표 같은 목록을 너무 많이 적었을 때 "문제 있는 항목"에 나오는 개수 제한 글이다. 시간이나 기간과 상관없다 |

이 표에 없는 줄이 나오면 C13은 실패다. 사용자 폴더에 든 항목은 grep이 볼 수 없으니 M12의 시험이 `catalog.entries`로 본다.

C14의 잠금 낱말 검사(`godot/` 안에서):

```sh
grep -rnE "affection|호감|level|레벨" modules/market/core modules/market/ui
```

### 2026-12-22에 해 본 결과 [우리]

2차 심사 뒤에 이 브랜치를 main `0bd56e5` 위로 다시 올리고(rebase), 새 작업 폴더에서 위 준비를 그대로 했다. 그림 16장을 직접 보았다. C6(넣은 것과 고장 낸 것)은 `shots.gd`와 같은 방식으로 찍는 임시 스크립트(git에 넣지 않음)로 1920×1080 그림을 찍어 보았다. 이 임시 스크립트는 공용 사용자 폴더를 건드리지 않으려고 `user://` 아래 다른 폴더를 사용자 폴더로 삼았다. 그래서 문제 목록에 나온 경로만 `…\market\` 대신 그 폴더다. 이 결과는 그날의 것이고, 고치면 바뀐다.

| 항목 | 결과 | 까닭 |
|---|---|---|
| `run.gd` | 통과 154, 실패 2 | 미니게임 4개(`cans`, `doodle`, `refs`, `sill`)의 `item.json`이 없는 `thumb.png`를 가리킨다(`test_real_items_are_valid`, `test_feeds_from_other_modules`). 2차에 더한 `test_no_urgency_words`(M12)는 통과한다 |
| `run_ui.gd` | 통과 206, 실패 3 | 방과 계절 미리보기가 "방 모듈의 미리보기가 아직 없어 그림으로 보여 줍니다"(`test_all_items_have_a_live_preview`), 처음 화면에서 닫기를 보는 2개("처음 화면에서 누르면 닫힌다", "닫힌 것을 알린다", `test_keyboard_only`) |
| C1 | 통과 | 서비스 25, 모두 배울 점·쓰지 않을 점·링크가 있다 |
| C2 | 통과 | `test_everything_opens_free` 통과. 그림 `home`의 카드는 "새 항목 · 무료", `outfit`은 "무료로 열기" |
| C3, C5, C11 | 시험은 통과 | `test_one_click_opens_and_undo`, `test_use_and_undo`, `test_preview_changes_nothing`, `test_real_preview_changes_nothing`, `test_broken_outfit_falls_back`, `test_leave_while_loading`가 모두 통과한다. 데모에서 손으로는 하지 않았다 |
| C4 옷, 캐릭터, 표정, 미니게임, 테마, 목소리 | 통과 | 그림마다 미리보기가 뜨고 조작 줄이 있다(옷: 자세, 거리, 빛, 지금 옷과 비교. 미니게임: 시연, 해 보기, 멈춤. 테마: 밝기, 글자. 목소리: "들어 보기"와 들어 볼 문장) |
| C4 동작 | 통과 | 그림 `motion`에서 하린이 "칭찬 몸짓"을 재생하고, 재생(박수, 엄지 척, 손 흔들기, 입 가리고 웃기), 거리, 빛을 고른다 |
| C4 노트 서식 | 통과 | 그림 `note`에 코넬 노트의 진짜 속지와 손글씨가 뜨고 "적은 모습", "써 본 것 지우기"가 있다. 왼쪽 메뉴는 "노트 서식 7" |
| C4 방과 계절 | 실패 | 그림 `room`의 미리보기 칸이 통째로 비어 있고 아래에 "방 모듈의 미리보기가 아직 없어 그림으로 보여 줍니다" 상자와 "다시 시도"가 뜬다. 그림으로 보여 준다는 글과 달리 그림도 없고, 다시 시도해도 바뀔 것이 없다 |
| C6 | 나타나기는 통과 | 사용자 폴더에 넣은 `theme.judge`가 "테마 6"에 "무료 · 직접 넣음"으로 나오고, `kind`를 지우면 "문제 있는 항목 5"에 "폴더 열기"와 함께 간다. 다만 카드 그림은 아이콘이고(C15), 문제 글은 C18에 걸린다 |
| C7 | 통과 | `search`(ㅋㄷㄱ)에 카디건 1개, `search_none`(잠수함)에 "찾는 항목이 없습니다"와 "조건 지우기" |
| C8 | 보지 않음 | 데모에서 칩과 정렬을 켜 보지 않았다. 그림 `home`과 `home_dark`에서 정렬 단추의 펼침 화살표는 보인다 |
| C9 | 통과 | `owned`에 "적용 중", "함께하는 중", "입는 중". `home`의 "새 항목"에 남은 날 수가 없다 |
| C10 | 통과 | `outfit`에 크기, 만든 이, 조건(상업 이용, 수정, 재배포), "조건 전문 보기", 어울리는 것, 판, 나온 날이 있다 |
| C12 | 실패 | `test_real_items_are_valid`가 미니게임 4개의 빠진 `thumb.png` 때문에 실패한다. 만든 이와 조건 칸은 모든 항목에 있다(그 시험에서 걸린 것은 그림 칸뿐이다) |
| C13 | 통과 | ④ 0줄(보기 글 32개가 모두 걸린다). ①은 "알고 둔 줄" 한 줄(`validator.gd:118`의 개수 제한 글)뿐이고 ②③은 0줄이다. `test_no_urgency_words` 통과. 검사가 제 일을 하는지 보려고 `schema/collections.json`의 겨울 모음 설명에 "오늘까지만 Sale"을 잠깐 넣었더니 ①과 시험이 그 줄을 찾았고, 되돌리자 다시 조용했다 |
| C14 | 통과 | `core/entitlement.gd`의 "호감도, 단계, 날짜로 잠그지 않는다" 주석 한 줄뿐 |
| C15 | 실패 | "평소의 방" 카드가 "방과 계절"과 "연 항목"에서 아이콘이다. 처음 화면의 테마 카드 넷이 같은 플래너 화면을 색만 바꾼 것이라 카드 크기에서 거의 같다. `home_150`에서 첫 줄 카드 셋이 아이콘이다. C6의 "심사용 색"도 아이콘이다(M1) |
| C16 | 실패 | 처음 화면 메뉴에 "문제 있는 항목 4"(M9) |
| C17 | 통과 | 그림 16장에 다른 서비스의 로고, 이름, 단추 문구, 배치를 옮긴 것이 없다 |
| C18 | 실패 | 빈 갈래(그림 `empty`)에 "목소리 0개 / 항목이 없습니다 / 폴더에 item.json을 넣으면 나타납니다."(M3). "문제 있는 항목"에 "kind: 빠졌습니다. 갈래 항목을 넣으세요", "thumbnail: 파일이 없습니다: thumb.png", 개발 폴더 경로 `D:/…/godot/modules/market/dev/modules/minigames/games/cans`(M15, M9) |
| C19 | 실패 | 첫 띠 "크리스마스 — 산타 옷, 트리와 전구, 눈 오는 창가"에 "1개 모두 보기". 안에 든 것은 테마 "전나무와 리본" 하나다(M16) |
| C20 | 글은 통과 | `home_150`, `home_dark`에서 글이 잘리거나 겹치지 않고 읽힌다. `home_150`의 아이콘 카드는 C15에 셌다 |

1차 결과(main `8e03320`)에서는 동작과 노트 서식도 실패했다. 그때는 저장소 맨 위 `.gitignore`의 `data` 줄이 `godot/modules/character/data/`와 `godot/modules/notes/data/`를 git에서 뺐기 때문이었다. main `0bd56e5`가 그 줄을 `/data`로 좁히고 두 폴더를 넣어서 지금은 둘 다 된다. 그래서 빈 갈래 화면을 보던 `note` 대신 `empty` 그림을 새로 두었다.

### 링크 확인

이 문서의 링크 65개(겹친 것 빼고)는 2026-12-22에 `curl -s -o /dev/null -L -w "%{http_code}"`로 하나씩 열어 보았다. 몇 곳은 자동으로 여는 것을 막는다. 브라우저로는 열린다.

- 403(봇 차단): `developer.vroid.com`, `wiki.vrchat.com`, `www.nexusmods.com`, `www.nintendolife.com`. `help.nexusmods.com`은 열린다
- `ftc.gov`는 curl에 404를 준다. 브라우저나 WebFetch로는 열린다.
- `minecraft.net`과 `help.ea.com`은 WebFetch가 30초 안에 답을 받지 못할 때가 있다. curl로는 200이고 인용한 글이 들어 있다.
- `assetstore.unity.com`의 목록과 `comicbook.com` 기사처럼 화면이 바뀌는 곳은 본 날짜를 글에 적었다.

## 고친 내역

1차 심사(2026-12-22)의 지적과 고친 곳:

| 지적 | 고친 곳 |
|---|---|
| 서비스 8곳에 쓰지 않을 점이 없다 | 3장. Sketchfab, Unity Asset Store, Lively, Shimeji-ee, VPet, Sims 4 갤러리, Nexus Mods, F-Droid, Steam 포인트 상점, MateEngine에 링크와 함께 더했다. 두 곳을 묶었던 항목(Shimeji-ee와 VPet, Sims 4 갤러리와 Nexus Mods)은 나눴다. Infinity Nikki와 Bongo Cat에는 배울 점을 더했다 |
| 인용이 부풀려졌다 | X1: EU CPC의 시간 압박 지적은 Star Stable 공동 입장에서 온 것으로 고치고 링크를 더했다. FTC는 "첫 예"를 "예"로 고쳤다. X5: CPC 핵심 원칙(실제 돈으로 값 보이기, 약한 이용자 헤아리기)에 링크를 더했다. Bongo Cat의 30분은 그것을 적은 안내 링크를 더했다. Minecraft의 "100여 개"는 FAQ에 적힌 대로 "몸 모양 100가지 넘게"로 고쳤다 |
| C13이 마켓 폴더만 본다 | C13을 세 줄로 넓혔다(마켓, 모든 `item.json`, 미니게임과 노트의 목록 파일). M12는 `catalog.entries`를 도는 시험으로 바꿨다 |
| 화면의 개발용 글, 띠와 안이 다름, 구별되지 않는 카드 그림을 보는 줄이 없다 | C18, C19, C20을 더하고 C15를 고쳤다. 5장에 X16(미끼 문구), X17(일부러 기다리게 하고 돈으로 풀기)을 더했다. 6.1에서 빈 화면과 문제 목록을 "유지"에서 빼고 M3, M15, M16에 옮겼다 |
| 방 미리보기를 C4로 재현할 수 없다 | C4에 데모에서 보는 순서를 적고, M1에 `tests/shots.gd`의 방 장면을 더하라고 적었다. 준비의 그림 명령에 `home_150`, `home_dark`를 넣었고 남는 그림 14장을 적었다 |

2차 심사(2026-12-22)의 지적과 고친 곳:

| 지적 | 고친 곳 |
|---|---|
| C13 낱말 검사가 5장의 예를 거의 놓친다("3시간 남음", "오늘까지", "D-3", "LIMITED", "무작위 상자", "출석 보상" 등 19개 가운데 16개) | 낱말을 `modules/market/schema/urgency_words.txt` 한곳으로 옮기고 41줄로 넓혔다. grep은 `-i`와 `-f`로 이 파일을 읽는다. 보기 글 32줄(`tests/fixtures/urgency_samples.txt`, 심사자의 19개를 앞에 둠)이 모두 걸리는지 보는 ④를 더했다. M12의 시험 `test_no_urgency_words`를 `tests/run.gd`에 만들어 같은 파일을 읽게 했다. main `0bd56e5`에서 걸린 줄 하나(`validator.gd:118`)는 "알고 둔 줄" 표에 까닭과 함께 적었다. 두 파일이 CRLF로 꺼내지면 grep이 말없이 0줄을 내므로 `modules/market/.gitattributes`로 LF를 고정했다 |
| C18이 `note`의 빈 화면에 기대는데, main `0bd56e5`에서는 노트 서식이 생겨 빈 화면이 찍히지 않는다 | `tests/shots.gd`에 `empty` 장면(목소리 항목을 목록에서 빼고 그 갈래를 연다)을 더하고 C18과 M3이 그것을 보게 했다. 같은 김에 `room` 장면도 더해 C4의 방을 명령 하나로 찍게 했다. 그림은 16장이다 |
| 이 브랜치가 main `0bd56e5`보다 앞에서 갈라져 7장 결과와 `.gitignore` 문단, 요청 목록 #26의 근거가 낡았다 | 브랜치를 main `0bd56e5` 위로 다시 올리고 7장을 모두 다시 돌렸다. 결과 표에서 동작과 노트 서식을 통과로 고치고 C2, C3, C5, C7~C12, C17 줄을 더했다. `.gitignore` 문단은 지난 일로 한 문단 줄였다. [우리] 기준을 `0bd56e5`로 바꿨다. `docs/requirements.md` #26의 근거를 고치고 요약 표를 다시 셌다 |
| 인용 두 곳이 출처에 없다 | FF14: "이 기능이 생기기 전에는 입혀 볼 수 없었다"를 지우고 위키에 있는 "입어 보는 중에도 물건을 찾는다"로 바꿨다. Focus Friend: "구독하면 더 빨리 번다"를 지우고 NBC 기사와 App Store에 있는 것(구독하면 목도리로 고급 꾸미기, 콩 겉모습은 돈으로 삼, 앱 안 구매 값)만 적었다. 쓰지 않을 점은 "구독 여부로 버는 재료를 나누는 것"으로 바꾸고, X17의 예에서 Focus Friend를 뺐다 |
