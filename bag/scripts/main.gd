extends Node2D
# 부트스트랩: 게임 화면을 만들어 붙인다.

const GameView := preload("res://scripts/view.gd")

func _ready() -> void:
	add_child(GameView.new())
