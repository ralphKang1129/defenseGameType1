# Defense Game

> 레포에 게임이 둘 있다: 루트 = 방어 게임, `bag/` = 가방 용사(신규, 별도 Godot 프로젝트, 자체 `bag/CLAUDE.md`). `bag/` 작업 중에는 루트 게임 파일을 읽지 말 것.

모바일 우선 디펜스 게임. Godot 4.7 (GDScript), GL Compatibility 렌더러, Web 내보내기.

## 명령어
- Godot 바이너리: `/Applications/Godot.app/Contents/MacOS/Godot`
- 실행/검증: `Godot --headless --path . --quit` (스크립트 오류 확인)
- 규칙 테스트: `Godot --headless --path . -s tests/rules_test.gd`
- 밸런스 봇: `Godot --headless --path . -s tests/balance_sim.gd -- 5 [smart]` (5생애 자동 플레이, 저장 데이터 미사용)
- 화면 자동 플레이 테스트(실제 입력 경로): `Godot --path . --fixed-fps 20 -s tests/ui_playtest.gd -- --nosave`
- 에셋 재생성: `python3 tools/audio/gen_audio.py assets/audio`, `tools/art/gen_units.py|gen_enemies.py|gen_misc.py` (Pillow 필요, 사용법은 tools/README.md)
- 화면 데모(스크린샷용): `Godot --path . --write-movie /경로/f.png --fixed-fps 30 --quit-after 300 -- --demo [--demo-fast|--demo-rebirth]`
- 웹 빌드: `Godot --headless --path . --export-release Web build/web/index.html`
- 로컬 웹 확인: `python3 -m http.server 8080 -d build/web` → 폰에서 `http://<맥IP>:8080`

## 원칙
- 세로 화면 720x1280 기준, 터치 입력 우선 (emulate_mouse_from_touch 켜짐)
- 씬/노드는 가급적 코드(GDScript)로 구성 — 원격(텍스트 편집)에서도 개발 가능하게
- 단일 스레드 웹 export 유지 (GitHub Pages는 COOP/COEP 헤더 불가)
- main 푸시 → GitHub Pages 자동 배포 → 폰에서 URL 확인
- 게임 기획/개발 문서는 `docs/` 에 위치: `game-concept.md`(컨셉·규칙), `dev-plan.md`(프로토타입 단계), `roadmap.md`(이후 확장 계획), `improvements.md`(테스트 플레이 결과와 개선 제안), `remote-dev-setup.md`(원격 개발 셋업)

## 개발 루프 (폰/원격 포함)
1. 수정 후 `Godot --headless --path . --quit` 로 스크립트 오류 검증
2. `git add` → `git commit` → `git push` (main)
3. `gh run list --limit 3` 로 배포 확인, 진행 중이면 `gh run watch`
4. 실패 시 `gh run view <run-id> --log-failed` 로 로그 확인 후 수정
5. 성공하면 https://ralphkang1129.github.io/defenseGameType1/ 을 폰에서 확인

- 허용 목록은 `.claude/settings.json` (git/gh 조회/Godot headless). 개인용 예외는 `settings.local.json` (git 무시됨)
- 원격 개발 셋업 전체 과정: `docs/remote-dev-setup.md`
