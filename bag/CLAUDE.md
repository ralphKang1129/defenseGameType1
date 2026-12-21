# 마왕의 곳간 (bag/)

같은 레포 안의 **독립 Godot 프로젝트**(가칭, 폴더명은 bag). 이 폴더 작업 시 상위 폴더의 방어 게임(`../scripts`, `../data`, `../docs`)은 읽지 않는다.

## 게임
신입 마왕이 되어 쳐들어오는 용사 파티를 던전(방 4개)으로 막고, 쓰러뜨린 용사의 가방에서 전리품을 골라 던전을 키운다. 던전이 무너져도 활약한 몬스터가 **유령**이 되어 다음 판에 돌아온다.
기획/세계관/아트 방향은 `docs/` 참고: `concept.md`, `world-characters.md`, `art-direction.md`.

## 명령어 (레포 루트에서 실행)
- Godot: `/Applications/Godot.app/Contents/MacOS/Godot`
- 처음/에셋 변경 후: `Godot --headless --path bag --import`
- 오류 확인: `Godot --headless --path bag --quit`
- 규칙 테스트: `Godot --headless --path bag -s tests/rules_test.gd`
- 밸런스 봇: `Godot --headless --path bag -s tests/balance_bot.gd -- 30 [wave_growth] [mon_mult]` (인자 `v` 를 주면 한 판 상세 출력)
- 화면 플레이 테스트(실제 입력): `Godot --path bag --fixed-fps 20 -s tests/ui_playtest.gd -- --nosave --quit-after 4000`
- 폰트 글자 누락 검사: `Godot --headless --path bag -s tests/font_check.gd` (새 한글 문구를 쓴 뒤 반드시)
- 화면 확인 데모: `Godot --path bag --write-movie /경로/f.png --fixed-fps 30 --quit-after 25 -- --nosave --demo=title|starter|prep|mon|frog|room|battle|loot|over|clear|dex|dex2|dex3|merge|slot|inv|lord`
- 실행(로컬 창): `Godot --path bag -- --nosave`
- 웹 빌드: `mkdir -p build/web/bag && Godot --headless --path bag --export-release Web ../build/web/bag/index.html`
- 주의: SceneTree 스크립트가 파싱 오류로 실패하면 프로세스가 안 끝날 수 있다. `--quit-after` 를 붙이거나 pkill 로 정리.

## 구조
- `data/*.json`: 모든 수치/콘텐츠 (config, monsters, heroes, overlords, loot, waves, symbiosis, recipes). 콘텐츠 추가는 여기서.
  - 몬스터 전체 배율은 `config.json` 의 `mon_mult`(밸런스 조정용). 용사 성장은 `wave_growth`.
- `scripts/core/rules.gd` 능력치 계산(방 속성/무리/공생/장비/유령), `sim.gd` 습격 전투, `game_state.gd` 런/약탈/유령/도감/저장
- `scripts/view.gd` 화면과 입력 (전부 `_draw`, 마우스 이벤트만 처리). 몬스터는 `scripts/monster_art.gd` 가 `monsters.json` 의 `look`(body/feat/eyes/mouth/fx…)으로 그림. 새 몬스터는 `look` 만 쓰면 됨.
- 이미지: `assets/README.md` 참고. 파일명 규칙대로 넣으면 코드 수정 없이 자동 사용.
- GDScript 주의: Dictionary 값에는 `:=` 추론이 안 되므로 명시 타입을 쓴다. 불규칙 다각형은 triangulation 오류가 나므로 볼록하게 그린다.
- 성장 시스템(등급/★업/조합/장비 3슬롯/칸 강화/속성 공명)은 `docs/progression.md` 참고. 몬스터 `gear` 는 `{weapon, armor, acc}` 딕셔너리, 강화 장비 id 는 `gear_sword+2` 형태.
- 전투 화면: `scripts/battle_stage.gd` 가 sim 이벤트를 받아 전투 전용 화면(몬스터 아래/용사 위, 공격·스킬·함정 연출, 스킬 준비 고리와 대상 표시)을 그린다. 새 스킬 연출은 `on_event`/`_cs_fx` 에 추가. 데모: `--demo=battle|battle5|cast`.
- 전투 개입(지휘): `sim.manual=true` 일 때 기세(`cmd`)로 용사 견제(`do_stagger`)/수하 보호막(`do_guard`)/마왕 스킬 수동(`do_lord`). 수치는 `config.json` 의 `cmd_*`, `lord_cd`. 봇/건너뛰기는 `manual=false` 라 예전처럼 자동. 패배 분석은 `Rules.defeat_hints`.
- 효과음: `scripts/sfx.gd` 가 코드로 합성 (파일 없음). 새 소리는 `RECIPES` 에 추가하고 `view.gd` `_event_sound` 에 연결. 켜기/끄기는 `meta.sound`.
- 배경음악: `scripts/music.gd` 가 곡 2개(calm/battle)를 코드로 합성 (프레임 나눠 생성). 곡 수정은 `TRACKS`. 소리 켬/끔은 효과음과 공유.
- 도전과제: `data/achievements.json` (key 는 best/clears/cycle/ending/owned 또는 `meta.stats` 항목), 판정은 `game_state.gd` 의 `check_achievements`.
- 저장 코드(기기 이동): `game_state.gd` 의 `export_code/import_code` (BAG1: 접두사, 압축+base64). 웹에서는 `window.prompt` 로 주고받는다.
- 도트 아트: `assets/` 는 `tools/art/*_gen.py` 가 만든다 (assets/README.md 참고).
- 첫 플레이 안내: `view.gd` 의 `COACH`/`_coach_check` (한 번만 뜨는 팁, `meta.coach` 에 기록).
- `draw_set_transform` 은 쓰지 말 것 (화면 흔들림 등 다른 변환을 지운다. 그림자는 다각형으로 그림).
- 이어하기: 진행 중인 판은 `user://run.sav`(var_to_str, 형 보존)에 손 뗄 때마다 저장, 판이 끝나면 삭제. `save_store.gd` 의 `save_run/load_run`, `game_state.gd` 의 `save_run/resume_run`.
- 회귀(차수/저주/마왕의 성/유물)는 `data/cycle.json` 과 `docs/progression.md` 마지막 절 참고. 전투 보정은 `run.mods`.
- 세이브 버전은 `game_state.gd` 의 `SAVE_VERSION`. 저장 구조를 바꾸면 올린다.

## 배포
main 푸시 → GitHub Pages. 기존 방어 게임은 `/`, 이 게임은 `/bag/`.
https://ralphkang1129.github.io/defenseGameType1/bag/
