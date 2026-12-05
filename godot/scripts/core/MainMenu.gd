extends Control

## FATEHEX — Main Menu Controller (Godot 4)


func _ready() -> void:
	$CenterBox/Card/VBox/BtnDraftAI.pressed.connect(func() -> void:
		MatchState.reset()
		MatchState.mode = "ai"
		get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	)
	$CenterBox/Card/VBox/BtnHotSeat.pressed.connect(func() -> void:
		MatchState.reset()
		MatchState.mode = "hotseat"
		get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	)
	$CenterBox/Card/VBox/BtnQuick3v3.pressed.connect(func() -> void:
		MatchState.reset()
		MatchState.mode = "quick3v3"
		get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	)
