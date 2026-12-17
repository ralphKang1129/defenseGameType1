# 에셋 생성 도구

캐릭터, 적, 아이템, 환경, 효과음, BGM은 전부 코드로 만들어 `assets/`에 저장한다.
스타일을 한곳에서 관리하므로 색이나 소품을 바꾸고 다시 생성하면 전체가 함께 바뀐다.

```
# 그림 (Pillow 필요: python3 -m venv venv && venv/bin/pip install pillow)
venv/bin/python tools/art/gen_units.py assets/units
venv/bin/python tools/art/gen_enemies.py assets/enemies
venv/bin/python tools/art/gen_misc.py assets      # 아이템, 배경, 지면, 마을, 칸, 앱 아이콘
# 소리 (표준 라이브러리만 사용)
python3 tools/audio/gen_audio.py assets/audio
```

- 유닛 외형은 `gen_units.py`의 `SPECS`(몸 색 + 머리 장식 + 소품 조합)로 정의한다. 새 유닛은 항목만 추가하면 된다.
- 게임은 파일이 없으면 도형으로 대체해서 그리므로, 외부 에셋 팩으로 바꿀 때는 같은 파일명으로 덮어쓰면 된다.
  (`assets/units/<id>.png`, `assets/enemies/<type>.png` 및 `boss_<id>.png`, `assets/items/<id>.png`, `assets/env/*.png`)
- 외부 에셋을 쓸 때는 상업적 이용 가능 여부와 출처 표기 조건을 확인하고 `assets/CREDITS.md`에 적는다.
