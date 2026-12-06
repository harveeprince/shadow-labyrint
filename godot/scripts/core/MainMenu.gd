extends Control

## FATEHEX — Main Menu Controller (Godot 4)

@onready var btn_draft_ai: Button = $CenterBox/Card/VBox/BtnDraftAI
@onready var btn_hotseat: Button = $CenterBox/Card/VBox/BtnHotSeat
@onready var btn_quick_3v3: Button = $CenterBox/Card/VBox/BtnQuick3v3


func _ready() -> void:
	theme = ThemeBuilder.get_theme()
	btn_draft_ai.pressed.connect(_on_draft_ai_pressed)
	btn_hotseat.pressed.connect(_on_hotseat_pressed)
	btn_quick_3v3.pressed.connect(_on_quick_3v3_pressed)
	btn_draft_ai.grab_focus()


func _on_draft_ai_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _on_hotseat_pressed() -> void:
	MatchState.reset()
	MatchState.mode = "hotseat"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _on_quick_3v3_pressed() -> void:
	MatchState.reset()
	MatchState.mode = "quick3v3"
	var err: Error = get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn (err=%d)" % err)
