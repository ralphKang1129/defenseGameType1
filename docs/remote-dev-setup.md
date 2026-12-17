# 폰으로 원격 개발하기: Godot 웹 게임 + GitHub Pages + Claude Code

다른 프로젝트에서도 같은 순서로 따라 할 수 있게 정리한 셋업 가이드입니다.

## 전체 그림

```
폰 (Claude 앱) ──Remote Control──> 맥 (Claude Code 실행 중)
                                     │ 코드 수정 · 검증 · git push
                                     ▼
                                  GitHub (main)
                                     │ Actions: Godot 웹 export
                                     ▼
                                  GitHub Pages (URL)
                                     ▲
폰 브라우저 ─────────────────────────┘ 결과 확인
```

핵심은 "코드는 맥에서 돌고, 폰은 리모컨과 모니터 역할"이라는 점입니다.

## 1. 로컬 준비 (맥)
- Godot 설치 후 **Editor → Manage Export Templates**에서 해당 버전 템플릿 설치
- 프로젝트 생성: GL Compatibility 렌더러, 세로 해상도, 터치 에뮬레이션 설정
- `export_presets.cfg`에 Web 프리셋 추가
  - **`variant/thread_support=false`** (단일 스레드). GitHub Pages는 COOP/COEP 헤더를 줄 수 없어서 멀티스레드 웹 빌드가 안 돕니다
- 검증 명령: `Godot --headless --path . --quit` (스크립트 오류 확인)

## 2. GitHub 저장소와 Pages
1. 저장소 생성 후 push
2. **public 으로 설정**. Pages는 public 저장소에서 무료이고, private는 유료 플랜이 필요합니다. public이면 커밋 이력(작성자 이메일 포함)과 코드가 공개되니 비밀 값은 커밋하지 마세요
3. **Settings → Pages → Source = GitHub Actions**
4. `.github/workflows/deploy.yml`: main push 시 Godot 컨테이너(예: `barichello/godot-ci:<버전>`)에서 export 후 `upload-pages-artifact` → `deploy-pages`
   - 컨테이너 태그는 로컬 Godot 버전과 맞춥니다. 태그가 없으면 가까운 버전으로 바꿉니다
5. Actions 탭에서 성공 확인 → `https://<유저명>.github.io/<저장소명>/` 접속

## 3. gh CLI 설치와 로그인
Claude가 Actions 결과와 로그를 직접 보려면 필요합니다.

```
brew install gh
gh auth login -h github.com -p https -w
```
- 질문에서 **"Set up gh as your Git credential helper"** 선택. 토큰이 자동 갱신되므로, 이걸 안 고르면 몇 시간 뒤 `git push`가 인증 오류로 실패합니다
- 터미널에 뜨는 코드를 `github.com/login/device`에서 입력해 승인
- 확인: `gh auth status`
- 참고: Claude Code 입력창의 `!` 명령은 VSCode 확장에서 안 먹을 수 있습니다. 그땐 일반 터미널에서 실행

## 4. Claude Code 권한과 규칙 파일
- `CLAUDE.md`: 명령어, 원칙, **개발 루프**를 적어 둡니다. Claude가 매 세션 읽습니다
- `.claude/settings.json`: 폰에서 승인 버튼을 매번 누르지 않도록 안전한 명령만 허용
  - 허용 예: `git add/commit/push`, `gh run list/view/watch`, `Godot --headless`
  - 제외 예: `rm`, `git push --force`, `gh api`(쓰기 가능), 임의 `curl`
- `.claude/settings.local.json`: 개인용 예외. `.gitignore`에 넣어 커밋하지 않음

## 5. 폰에서 붙기
- **Remote Control (추천)**: 맥에서 Claude Code를 켜 둔 채 폰의 Claude 앱으로 같은 세션에 접속
  - 장점: 맥의 Godot로 headless 검증 가능
  - 주의: 맥이 켜져 있어야 하고 잠자기 금지. 외출 전 `caffeinate -d` 실행(Ctrl+C로 종료)
- **클라우드 세션 (claude.ai/code)**: 저장소를 연결해 맥 없이 사용
  - 단점: Godot가 없어서 검증은 Actions 빌드에 의존
- 사용법은 Claude Code 버전에 따라 달라질 수 있으니 공식 문서를 확인하세요

## 6. 일상 개발 루프
1. 폰에서 Claude에게 요청
2. Claude: 수정 → `Godot --headless --path . --quit`로 검증
3. `git commit` → `git push`
4. `gh run list --limit 3` / `gh run watch`로 배포 확인
5. 실패 시 `gh run view <id> --log-failed`로 원인 확인
6. 성공하면 폰 브라우저에서 URL 새로고침 (캐시가 남으면 강력 새로고침 또는 시크릿 탭)

## 7. 새 프로젝트에 재사용할 때 체크리스트
- [ ] Godot 프로젝트 + Web 프리셋 (`thread_support=false`)
- [ ] 저장소 public + Pages Source = GitHub Actions
- [ ] `deploy.yml` 복사, 컨테이너 태그 버전 확인
- [ ] `.gitignore`에 `build/`, `.godot/`, `.env*`, `.claude/settings.local.json`
- [ ] `CLAUDE.md`(명령어·원칙·개발 루프)와 `.claude/settings.json` 복사
- [ ] `gh auth status` 확인 (이미 로그인돼 있으면 재사용)
- [ ] 첫 push 후 Actions 성공, 폰에서 URL 열림 확인

## 자주 겪는 문제
| 증상 | 원인 / 해결 |
|---|---|
| deploy 잡 실패, Pages 오류 | Pages Source가 GitHub Actions가 아님 |
| build 잡에서 템플릿을 못 찾음 | 컨테이너 태그와 Godot 버전 불일치, 템플릿 경로 이동 스크립트 확인 |
| 며칠 뒤 `git push` 인증 실패 | gh를 credential helper로 설정하지 않음 → `gh auth setup-git` |
| 웹에서 검은 화면 | 멀티스레드 export. `thread_support=false` 확인 |
| 폰에서 Claude가 응답 없음 | 맥이 잠자기 상태, Claude Code 세션 종료됨 |
