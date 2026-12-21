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
