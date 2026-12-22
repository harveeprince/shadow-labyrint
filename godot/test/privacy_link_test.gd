# GdUnit4 test: the settings screen has a privacy policy button (Google Play requirement).
extends GdUnitTestSuite

const MENU_SCENE: String = "res://scenes/menus/MainMenu.tscn"


func test_settings_has_privacy_policy_button() -> void:
	var menu: Control = auto_free((load(MENU_SCENE) as PackedScene).instantiate())
	add_child(menu)
	var btn: Button = menu.get_node_or_null("CenterBox/Card/VBox/SettingsView/BtnPrivacy") as Button
	assert_object(btn).is_not_null()
	assert_str(btn.text).is_equal(Loc.tr_pair("Політика приватності", "Privacy Policy"))
	assert_int(btn.pressed.get_connections().size()).is_equal(1)
	assert_int(btn.get_index()).is_less(menu.get_node("CenterBox/Card/VBox/SettingsView/BtnSettingsBack").get_index())
