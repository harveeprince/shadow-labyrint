extends Control

## FATEHEX — Main Menu Controller (Godot 4)

@onready var btn_draft_ai: Button = $CenterBox/Card/VBox/BtnDraftAI
@onready var btn_tutorial: Button = $CenterBox/Card/VBox/BtnTutorial
@onready var btn_hotseat: Button = $CenterBox/Card/VBox/BtnHotSeat
@onready var btn_quick_3v3: Button = $CenterBox/Card/VBox/BtnQuick3v3
@onready var vol_label: Label = $CenterBox/Card/VBox/VolRow/VolLabel
@onready var vol_slider: HSlider = $CenterBox/Card/VBox/VolRow/VolSlider


func _ready() -> void:
	theme = ThemeBuilder.get_theme()
	btn_draft_ai.pressed.connect(_on_draft_ai_pressed)
	btn_tutorial.pressed.connect(_on_tutorial_pressed)
	btn_hotseat.pressed.connect(_on_hotseat_pressed)
	btn_quick_3v3.pressed.connect(_on_quick_3v3_pressed)

	vol_slider.value = round(SoundFX.master_volume * 100.0)
	_update_vol_label(vol_slider.value)
	vol_slider.value_changed.connect(_on_volume_changed)

	btn_draft_ai.grab_focus()


func _update_vol_label(pct: float) -> void:
	var icon_s: String = "🔇" if pct <= 1.0 else "🔊"
	vol_label.text = "%s Гучність: %d%%" % [icon_s, int(round(pct))]


func _on_volume_changed(val: float) -> void:
	SoundFX.set_master_volume(val / 100.0)
	_update_vol_label(val)
	if val > 1.0:
		SoundFX.play(self, "click", -6.0, 0.0)


func _on_draft_ai_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "ai"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _on_tutorial_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "tutorial"
	var err: Error = get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn for tutorial (err=%d)" % err)


func _on_hotseat_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "hotseat"
	var err: Error = get_tree().change_scene_to_file("res://scenes/menus/DraftScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open DraftScene.tscn (err=%d)" % err)


func _on_quick_3v3_pressed() -> void:
	SoundFX.play(self, "click")
	MatchState.reset()
	MatchState.mode = "quick3v3"
	var err: Error = get_tree().change_scene_to_file("res://scenes/battle/BattleScene.tscn")
	if err != OK:
		push_error("MainMenu: Failed to open BattleScene.tscn (err=%d)" % err)
