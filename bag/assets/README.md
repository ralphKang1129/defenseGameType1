# 이미지 넣는 법

PNG, 투명 배경, 정사각 512x512 권장 (최소 256). **파일을 넣으면 코드 수정 없이 자동으로 쓰이고, 없으면 코드로 그린 임시 모습이 나온다.**
상업 이용 가능한 이미지만 사용하고, 출처/라이선스/생성 도구와 프롬프트는 `CREDITS.md` 에 기록한다. 화풍 기준은 `../docs/art-direction.md`.

| 폴더 | 파일명 (확장자 .png) |
|---|---|
| `overlords/` | overlord_pip, overlord_madam, overlord_grum |
| `monsters/` | mon_slime, mon_bat, mon_flame, mon_yeti, mon_frog, mon_golem, mon_mimic, mon_ghoul, mon_magmaslime, mon_frostbat, mon_moss, mon_wraith, mon_inferno, mon_frostwolf, mon_bogking, mon_drake, mon_reaper, mon_overdragon, mon_hoarder, mon_phoenix, mon_steam, mon_vampire, mon_toxfrog, mon_glacier, mon_treasuregolem, mon_storm, mon_count, mon_titan, mon_deathknight, mon_witch, mon_abyss, mon_fairy |
| `heroes/` | hero_warrior, hero_mage, hero_rogue, hero_cleric, hero_archer, hero_knight, boss_hero_king, boss_hero_saint |
| `items/` | gear_sword, gear_shield, gear_boots, gear_book, gear_holy, gear_kingblade, gear_halo, gear_helm, gear_ring, gear_fang, gear_cloak, gear_charm, gear_staff, gear_crown, trap_spike, trap_poison, trap_snare |
| `rooms/` | room_lava, room_ice, room_swamp, room_dark (방 배경, 가로로 긴 이미지 권장 680x158 비율) |

유령 버전은 몬스터 이미지를 코드가 반투명 청백색으로 자동 처리한다.


## 현재 이미지는 도트 생성기로 만든 것
`tools/art/` 의 `monsters_gen.py`(monsters.json 의 look 규칙으로 자동), `heroes_gen.py`, `overlords_gen.py`, `items_gen.py`, `sprites.py`(기사)가 32x32 도트를 찍고 8배 확대(256x256)해 이 폴더에 저장한다.
다시 만들기: `python3 tools/art/monsters_gen.py assets && python3 tools/art/heroes_gen.py assets && python3 tools/art/overlords_gen.py assets && python3 tools/art/items_gen.py assets` 후 `Godot --headless --path . --import`.
직접 그린 그림으로 바꾸려면 같은 파일명으로 덮어쓰면 된다 (생성기를 다시 돌리면 덮어써지니 주의).

## 몬스터 애니메이션과 배경 (assetsTest 에서 가져온 것)
- `monsters/<id>.png`: 32x32 정지 그림 (assetsTest 의 `make_monsters.py` 결과). 게임은 Nearest 필터로 확대한다 (`project.godot` 기본 텍스처 필터).
- `monsters/anim/<id>_{idle,attack,hurt,die}_sheet.png`: 32x32 프레임을 가로로 이은 시트. 대기는 시간으로 반복, 전투 화면은 공격/피격 때 해당 시트를 쓴다 (`view.gd` `_draw_monster`의 `pose`).
- `rooms/stage_*`, `rooms/room_*`: assetsTest 의 `make_stage.py` (타일을 속성별로 물들인 벽/바닥/방 카드).
- 갱신: `cd ../assetsTest/assets && python3 make_all.py` 후 `monsters/`, `monsters/anim/`, `stage/` 를 bag 로 복사.
- `heroes/<id>.png`, `heroes/anim/<id>_{idle,walk,attack,hurt,die}_sheet.png`: 용사 16종 (`make_heroes.py`). 이동 중 걷기, 공격/피격/쓰러짐 때 해당 시트.
- `overlords/<id>.png`, `overlords/anim/<id>_{idle,cast}_sheet.png`: 마왕 3종 (`make_lords.py`). 마왕 스킬을 쓰면 시전 시트.
- `items/trap_*.png`: 함정 3종 (`make_lords.py`).
