extends Node2D
# 부트스트랩: 게임 화면(BattleView)을 만들어 붙인다.

const BattleView := preload("res://scripts/battle/battle_view.gd")

func _ready() -> void:
	add_child(BattleView.new())
