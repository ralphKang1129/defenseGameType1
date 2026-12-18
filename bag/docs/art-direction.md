# 아트 디렉션 시트 (AI 생성 기반)

> 짝 문서: `concept.md`, `world-characters.md`. 이 문서의 목적은 "AI로 만들되 막 만들지 않기" 위한 기준이다.

## 1. 핵심 원칙: "귀여움과 짓궂음의 대비"
- 참고: Cult of the Lamb는 일부러 귀엽고 만화 같은 화풍 위에 어두운 소재를 얹어서, 귀여움이 어두운 내용을 받아들이게 만들고 동시에 불안감을 키운다고 아트 디렉터가 설명했다. 이 "대비(juxtaposition)"가 개성의 원천이었다.
  - 출처: [Gamer Rant 인터뷰](https://gamerant.com/cult-of-the-lamb-interview-massive-monster-genres-art-style-replayability/), [Game Developer 인터뷰](https://gamedeveloper.com/design/interview-corralling-the-inherent-cuteness-of-cult-of-the-lamb), [DreadXP 아트 디렉터 인터뷰](https://www.dreadxp.com/?p=27832)
- 우리 게임에 적용: **마왕 쪽은 동글동글 귀엽게, 용사 쪽은 반짝이고 매끈하게 "정의로운 척" 위압적으로.** 보는 사람이 몬스터 편을 들게 되는 역전이 핵심이다.

## 2. 형태 언어 (모든 캐릭터가 지킬 규칙)
| 구분 | 실루엣 | 선/질감 | 색 |
|---|---|---|---|
| 마왕, 몬스터 | 동글고 통통, 머리가 크고 몸이 짧음, 큰 눈 | 굵고 균일한 외곽선 | 채도 높고 따뜻함 (보라, 주황, 연두) |
| 용사 | 길쭉하고 각짐, 어깨가 넓음, 가방이 몸보다 큼 | 같은 외곽선, 장식 많음 | 밝고 차가움 (은색, 하늘색, 흰색, 금색 장식) |
| 유령 | 원래 몬스터 실루엣 유지 | 외곽선 연함 | 반투명 청백색 |
| 던전 배경 | 단순하고 어둡게 | 외곽선 없이 면 위주 | 어두운 청록/보라, 포인트는 금색 전리품 |

- 작은 크기(약 120px)에서도 누구인지 알아볼 수 있어야 한다. 디테일보다 **실루엣과 색 블록**이 우선.
- 같은 인물은 항상 같은 색 블록(머리/몸/포인트 색)을 유지한다.

## 3. 화풍 후보 3개 (먼저 비교한다)
| 후보 | 느낌 | 장점 | 주의 |
|---|---|---|---|
| A. 굵은 외곽선 플랫 카툰 | 단순한 색 면 + 굵은 선 | 작은 화면에서 가장 잘 읽힘, AI가 일관성 유지하기 쉬움, 후처리 쉬움 | 개성이 약하면 평범해짐 |
| B. 손그림 동화풍 | 부드러운 질감, 수채 느낌 | 분위기 있음 | 크기가 작으면 뭉개짐, 일관성 유지가 어려움 |
| C. 고해상 도트풍 | 도트 느낌의 귀여움 | 요즘 인기 있는 느낌 | AI가 진짜 도트를 일관되게 못 만들어서 후처리 필요 |

**추천은 A.** 모바일 작은 화면에서 가독성이 가장 좋고 AI로 통일하기 가장 쉽다. 개성은 형태 언어(2번)와 색에서 만든다.

## 4. 참고 게임 (스크린샷을 모아서 "무드보드"로)
- 조사로 확인한 것: Cult of the Lamb (귀여움과 어두움의 대비).
- 제가 알고 있는 지식 기준(검색으로 확인하지 않음): Slay the Spire (적 실루엣이 한눈에 구분됨), Dicey Dungeons (굵은 플랫 색 면과 단순한 외곽선), Monster Train (몬스터 디자인의 개성).
- 사용법: 위 게임에서 "좋다고 느낀 캐릭터 3~4장"을 모아 AI 도구의 **스타일 참조 이미지**로 쓴다. 단, 참조 이미지로 쓸 때도 특정 게임의 캐릭터를 그대로 닮게 만들지 않는다 (카피 방지). 참조는 "굵기/색 느낌"을 잡는 용도다.

## 5. 일관성 유지 워크플로 (조사 결과 요약)
조사한 가이드들이 공통으로 말한 방법이다. 도구마다 매개변수가 다르고 버전마다 바뀌므로 **현재 공식 문서를 먼저 확인**한다.
1. **기준 이미지(앵커) 정하기**: 화풍 후보마다 10~20장을 뽑아 마음에 드는 1~2장을 "스타일 기준"으로 확정한다.
2. **스타일 참조 고정**: Midjourney 기준으로 `--sref`(스타일 참조)로 기준 이미지를 모든 프롬프트에 붙인다. ([Midjourney 스타일 참조 문서](https://docs.midjourney.com/docs/style-reference))
3. **캐릭터 참조**: 같은 캐릭터의 다른 포즈는 캐릭터 참조(`--cref`, V7에서는 Omni Reference)를 쓴다. 한 장을 참조하면 3~5컷 정도 일관되고 그 뒤 얼굴과 특징이 흐트러진다는 보고가 있어서, **참조 이미지를 주기적으로 다시 고정**한다. ([관련 가이드](https://www.qwe.edu.pl/tutorial/consistent-characters-midjourney/), [Upwork 가이드](https://www.upwork.com/resources/create-consistent-characters-midjourney))
4. **단순한 의상/색 블록**: 복잡한 무늬는 흔들리기 쉽고, 단색 의상이 일관성이 높다.
5. **게임용 마감은 사람 손이 필요**: 생성 이미지는 개념 탐색에는 좋지만, 게임에 쓰려면 배경 제거, 크기 통일, 색 보정 같은 후처리가 필요하다.
6. **프롬프트/설정 기록**: 쓴 프롬프트, 참조 이미지, 도구/버전을 `assets/CREDITS.md`에 남긴다 (나중에 같은 스타일로 추가 제작 및 법적 확인용).

## 6. 프롬프트 템플릿 (영문, 도구에 붙여넣기)
공통 접미사 (화풍 A 기준, 도구에 맞게 조정):
```
bold uniform black outline, flat color shapes with minimal shading, chibi proportions,
large head, simple readable silhouette, centered full body, front 3/4 view,
plain solid magenta background (#FF00FF) for easy removal, game character design
```
- **마왕 핍**: `tiny rookie demon lord, oversized helmet and cape that do not fit, determined cute face, purple and orange palette, ` + 공통 접미사
- **몬스터(말랑이)**: `cute round green slime monster with big eyes, slightly mischievous smile, ` + 공통 접미사
- **용사(전사)**: `smug adventurer warrior with shiny silver armor, huge overstuffed backpack bigger than his body with items hanging out, tall angular silhouette, cool blue and white palette, ` + 공통 접미사
- 배경은 마젠타 단색으로 뽑으면 투명화가 쉽다 (제가 후처리 스크립트로 일괄 변환해 드릴 수 있다).
- 공통 금지: 특정 게임/영화/브랜드 이름을 프롬프트에 넣지 않는다 (카피 방지, 약관 위반 방지).

## 7. 반드시 알아야 할 법적/운영 사항
조사로 확인한 내용이며 법률 자문이 아니다. 출시 전에 다시 확인한다.
- **저작권 보호가 약하다**: 미국 저작권청은 사람이 만들지 않은 순수 AI 생성 이미지에 저작권을 인정하지 않는다는 입장이다. 사람이 쓴 글, 이미지의 선택과 배치, 사람이 직접 수정한 부분은 보호될 수 있다. 즉 **AI 원본을 그대로 쓴 캐릭터는 남이 베껴도 막기 어렵다.** 이 게임은 캐릭터 IP를 여러 게임에 재활용하는 전략이라 약점이 될 수 있다. ([Perkins Coie 분석](https://perkinscoie.com/insights/article/copyright-ai-generated-visual-content-video-games), [Clyde & Co 정리](https://www.clydeco.com/en/insights/2025/07/ai-generated-content-in-gaming))
- **스토어 정책**: Steam은 AI 생성 콘텐츠 공개를 요구하고, 소유권이 불분명한 AI 아트가 포함된 게임은 출시를 거절한 사례가 보도됐다. 출시 직전에 각 스토어의 현재 규정을 확인한다. ([PC Gamer](https://www.pcgamer.com/valve-is-scrutinizing-games-with-ai-assets-on-steam-says-avoiding-copyright-violation-is-the-developers-responsibility), [정리 글](https://blog.promise.legal/ai-game-assets-copyright-steam-disclosure-2026/))
- **도구 약관**: 사용할 AI 도구의 상업 이용 조건(유료 플랜 필요 여부 등)을 직접 확인한다. 이번 조사에서는 도구별 약관을 확인하지 못했다.
- **권장 전략**: AI는 **개념 탐색과 프로토타입**에 쓰고, 출시할 때는 **핵심 캐릭터(핍과 대표 몬스터 3~4종)를 사람이 다시 그리거나 크게 손봐서** IP를 보호한다. 나머지 몬스터/배경은 AI 결과물을 사람이 정리해서 쓴다.

## 8. 진행 순서
1. 화풍 A로 확정할지 사용자가 결정 (필요하면 A/B/C 각각 핍, 말랑이, 전사 3장씩 뽑아서 비교).
2. 사용자가 AI 도구로 **최소 세트**(핍 1, 몬스터 4~5, 용사 3, 던전 배경 1)를 생성.
3. 이미지를 받으면 제가 후처리(배경 제거, 크기 통일)하고, **게임 화면 크기로 던전 배경 위에 늘어놓은 확인용 화면**에서 함께 판단.
4. 통과하면 나머지 에셋과 프로토타입 코딩을 병행.
