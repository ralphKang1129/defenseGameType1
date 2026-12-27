# 저장소 구성

| 폴더 | 내용 | 웹 주소 (https://ralphkang1129.github.io/defenseGameType1/) |
|---|---|---|
| `site/` | 메인 페이지 (게임·에셋 이동 버튼) | `/` |
| `game/` | 방어 게임 (Godot, `game/CLAUDE.md`) | `/game/` |
| `bag/` | 가방 용사 (Godot, `bag/CLAUDE.md`) | `/bag/` |
| `isopod-collector/` | 콩벌레 모으기: 수집·교배 방치형 (Godot, `isopod-collector/CLAUDE.md`) | `/mutant/` |
| `assetsTest/` | 도트 에셋, 에셋 관리 화면, 마을 테스트 | `/assetsTest/` |

- 작업하는 폴더의 파일만 읽는다.
- 에셋 작업을 이어받을 때는 먼저 `assetsTest/CLAUDE.md` 를 읽는다.
- `main` 푸시 → GitHub Pages 자동 배포 (`.github/workflows/deploy.yml`)
