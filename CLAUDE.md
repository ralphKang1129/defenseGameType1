# Defense Game

모바일 우선 디펜스 게임. Godot 4.7 (GDScript), GL Compatibility 렌더러, Web 내보내기.

## 명령어
- Godot 바이너리: `/Applications/Godot.app/Contents/MacOS/Godot`
- 실행/검증: `Godot --headless --path . --quit` (스크립트 오류 확인)
- 웹 빌드: `Godot --headless --path . --export-release Web build/web/index.html`
- 로컬 웹 확인: `python3 -m http.server 8080 -d build/web` → 폰에서 `http://<맥IP>:8080`

## 원칙
- 세로 화면 720x1280 기준, 터치 입력 우선 (emulate_mouse_from_touch 켜짐)
- 씬/노드는 가급적 코드(GDScript)로 구성 — 원격(텍스트 편집)에서도 개발 가능하게
- 단일 스레드 웹 export 유지 (GitHub Pages는 COOP/COEP 헤더 불가)
- main 푸시 → GitHub Pages 자동 배포 → 폰에서 URL 확인
- 게임 기획 가이드는 `docs/` 에 위치 (작성 예정)
