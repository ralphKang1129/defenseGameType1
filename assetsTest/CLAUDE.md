# assetsTest 작업 인계

## 사용자가 원하는 것
- 한국어로 대화한다.
- 스팀/모바일 게임용 **도트 에셋 모음**을 만든다. 여러 게임에 재사용할 것.
- 분위기 참고: Core Keeper 같은 도트 감성. 게임을 베끼는 것은 아니고 그림은 직접 만든다.
- **전체 그림체는 반드시 일관되게** (`assets/STYLE.md`).
- 캐릭터가 가장 어려워서 아이템·도구부터 진행했다.
- 방향: 마을 생활(채광, 채집, 사냥, 낚시, 농사).

## 구조
- `assets/` PNG 에셋과 생성기(Python 표준 라이브러리만 사용). 전체 재생성: `cd assets && python3 make_all.py`
- `viewer/` 에셋 관리 화면. `manifest.js` 는 `make_manifest.py` 가 만든다. 새 폴더는 그 스크립트에 영역을 추가해야 보인다.
- `village/` 광산·숲·낚시터 테스트 (HTML 한 파일)
- `assets/_old_16px/` 예전 16x16 스타일. 새 게임에 섞지 않는다.
- PNG는 생성기가 덮어쓰므로, 손으로 고친 그림은 다른 이름으로 저장한다.

## 지금까지
- 32x32 도구 3종 x 5등급, 음식, 광석·재료, 아이템 애니메이션, 도구 모션
- 마을 주민 32x32(걷기, 곡괭이·도끼·검·낚시 동작), 나무·집, 타일 8종
- 에셋 진행표: `assets/에셋목록.md`

## 남은 것 / 알려진 아쉬움
- (해결) 마을 주민을 타일 크기(32x32 캔버스, 키 약 28px)로 맞추고 머리를 작게 다시 그렸다. 행동 시트는 96x96(발 위치 (48,71)), 손에 든 도구는 0.62배. 32x48로 키워 봤더니 타일·집·나무에 비해 너무 커서 되돌렸다.
- 행동은 좌우 방향만 있다.
- 용사 16종은 `assets/make_heroes.py`(디자인 `hero_hand.py`), 마왕 3종+함정 3종은 `make_lords.py`(디자인 `overlord_hand.py`). 몬스터 32종은 새 스타일로 만들었다(`assets/make_monsters.py`, 대기/공격/피격/죽음 시트). UI, 폭발 효과는 아직 없다. 몬스터 원본 정의는 `assets/monsters/_source.json`. 종마다 개별 디자인은 `assets/monster_hand.py`(셀 셰이딩 도구 + 32종 함수, 없는 id는 `make_monsters.py` 의 공통 틀로 그림).
- 공룡(mutant 용): `assets/make_dinos.py` 가 유전자(몸통·머리·등·꼬리·색·무늬·눈)를 부품으로 조합해 그린다. 6종 기본 종 + 알 7색 + 24개 돌연변이 미리보기(`preview_dino_mutants.png`). 결과는 `assets/dinos/`.
- 공룡 정밀 도트: 좌표로 그리는 방식(make_raptor 계열)은 형태가 어색해 폐기했다. 대신 `assets/pixelize.py`(그림 PNG -> 배경 제거 -> 박스 평균 축소 -> k-means 색 줄이기 -> 외곽선)로 레퍼런스를 도트로 바꾼다. 레퍼런스는 `assets/dinos/_ref/`(사용자 제공 벨로키랍토르 진화 차트). 결과 `dinos/raptor_ref_128.png`. 다음: 부위(머리/몸통·무늬/꼬리/팔/다리)별 변형을 같은 포즈의 Tier1~3에서 잘라 조립식으로.
- 콩벌레(공벌레): 사용자 제공 레퍼런스 차트(`assets/isopod/_ref/chart.jpg`)를 `make_isopod.py` 가 잘라 `pixelize.py` 로 변환(128x128, 12장: 종류 4, 동작 4, 진화 Tier0~3). 좌표로 직접 그린 콩벌레는 어색해서 폐기. 황금 Tier3 처럼 빛 번짐이 있으면 `bg_s/bg_v` 로 배경 판정을 넓힌다.
- 콩벌레 애니메이션: `assets/make_isopod_anim.py` 가 정지 그림(idle/curling/ball)에서 만든다 -> `isopod/anim/<이름>_sheet.png` (걷기 6, 말리기 8, 공 숨쉬기 4, 구르기 8, 밥 먹기 9(프레임 176x128, 옆에 먹이), 피격 4). 부위를 잘라 붙이면 균열이 생기므로 앞쪽 열을 휘게(bend)·다리를 비례 이동하는 방식을 쓴다.
- 콩벌레 12종: 도감 차트(`isopod/_ref/species_chart.jpg`)에서 `make_isopod_species.py` 가 걷는 모습/공 24장 변환 -> `isopod/species/<id>_walk|ball.png`(오른쪽을 보게 뒤집음). 흰 몸 종은 `bg_s`를 낮추고 `blue_shadow`로 푸른 그림자를 지운다. 종별 애니메이션은 아직 기본 종(러버덕키)만 있다.
- 콩벌레 +12종(총 24종): 마스터 로스터 차트(`isopod/_ref/roster_chart.jpg`)에서 `make_isopod_species.py --new`(SPECIES2) 로 변환. 일반6/고급6(카푸치노 포함)/희귀6/영웅5 구성, 차트 좌표 C2X/C2Y.
- 콩벌레 교배종·변이: `assets/make_isopod_hybrids.py` 가 24종 그림을 재료로 교배종 38종(무늬 A + 색 B 히스토그램 매칭), 히든 3종, 변이 4종(알비노/멜라니스틱/골든/고스트)을 만들고 `isopod/roster.json` + 교배 안내 `isopod_guide.html`(웹 /assetsTest/isopod_guide.html)을 생성. 새 종은 스크립트의 HYBRIDS 에 한 줄 추가.
- bag에서 재사용할 에셋 목록: `assets/재사용목록.md`
- 마을의 걷기 조작감·충돌, 뷰어의 검색·버튼 클릭은 직접 눌러 확인하지 않았다.
- 플레이어에게 보이는 AI 생성 콘텐츠는 스팀 출시 때 공개 대상이다.

## 배포
`main` 푸시 → https://ralphkang1129.github.io/defenseGameType1/assetsTest/ (공개 주소)
