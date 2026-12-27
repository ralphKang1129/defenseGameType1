"""전체 에셋을 올바른 순서로 다시 만든다. 실행: python3 make_all.py"""
import runpy

for script in ("make_animations", "make_gear", "make_village", "make_motions", "make_unified", "make_world", "make_actions", "make_monsters", "make_stage", "make_dinos", "make_isopod_anim", "make_isopod_species", "make_manifest"):
    runpy.run_module(script, run_name="__main__")
