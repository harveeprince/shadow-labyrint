extends SceneTree

## Headless CI test & scene smoke-test runner for FATEHEX Godot 4 project.
## Usage: godot --headless --path godot --script res://scripts/core/RunTestsHeadless.gd


func _init() -> void:
	call_deferred("_run_suite")


func _run_suite() -> void:
	ProgressionSystem.save_path_override = "user://test_progression.json"
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	var loader: DataLoader = DataLoader.new()
	if not loader.load_all("res://data/game_data.json"):
		push_error("RunTestsHeadless: Failed to load res://data/game_data.json")
		quit(1)
		return

	# 1. Pure logic, hex geometry, build resolution, resurrection & AI tests
	if not CombatTests.run_all(43.0, loader):
		push_error("RunTestsHeadless: CombatTests FAILED")
		quit(1)
		return

	# 2. Scene smoke-test: MainMenu.tscn
	var menu_packed: PackedScene = load("res://scenes/menus/MainMenu.tscn") as PackedScene
	if menu_packed == null:
		push_error("RunTestsHeadless: Failed to load MainMenu.tscn")
		quit(1)
		return
	var menu_node: Node = menu_packed.instantiate()
	root.add_child(menu_node)
	await process_frame
	if menu_node.find_child("BtnNewGame", true, false) == null or menu_node.find_child("BtnSettings", true, false) == null or menu_node.find_child("BtnStats", true, false) == null or menu_node.find_child("BtnDraftAI", true, false) == null:
		push_error("RunTestsHeadless: MainMenu missing top-level or NewGame buttons")
		quit(1)
		return
	menu_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: MainMenu.tscn")

	# 2b. Scene smoke-test: IntroScene.tscn
	var intro_packed: PackedScene = load("res://scenes/menus/IntroScene.tscn") as PackedScene
	if intro_packed == null:
		push_error("RunTestsHeadless: Failed to load IntroScene.tscn")
		quit(1)
		return
	var intro_node: Node = intro_packed.instantiate()
	root.add_child(intro_node)
	await process_frame
	if intro_node.get_node_or_null("BtnSkip") == null:
		push_error("RunTestsHeadless: IntroScene missing BtnSkip")
		quit(1)
		return
	intro_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: IntroScene.tscn")

	# 3. Scene smoke-test: DraftScene.tscn
	MatchState.reset()
	MatchState.mode = "ai"
	var draft_packed: PackedScene = load("res://scenes/menus/DraftScene.tscn") as PackedScene
	if draft_packed == null:
		push_error("RunTestsHeadless: Failed to load DraftScene.tscn")
		quit(1)
		return
	var draft_node: Node = draft_packed.instantiate()
	root.add_child(draft_node)
	await process_frame
	var content_box: Node = draft_node.get_node_or_null("Margin/VBox/Scroll/ContentBox")
	if content_box == null or content_box.get_child_count() < 3:
		push_error("RunTestsHeadless: DraftScene failed to populate hero cards")
		quit(1)
		return
	draft_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: DraftScene.tscn")

	# 4. Scene smoke-test: BattleScene.tscn (Deployment -> Start Round 1)
	MatchState.reset()
	MatchState.mode = "quick3v3"
	var battle_packed: PackedScene = load("res://scenes/battle/BattleScene.tscn") as PackedScene
	if battle_packed == null:
		push_error("RunTestsHeadless: Failed to load BattleScene.tscn")
		quit(1)
		return
	var battle_node: Node = battle_packed.instantiate()
	root.add_child(battle_node)
	await process_frame
	if not bool(battle_node.get("is_deploying")):
		push_error("RunTestsHeadless: BattleScene did not enter deployment phase")
		quit(1)
		return
	battle_node.call("_on_start_battle_pressed")
	await process_frame
	if bool(battle_node.get("is_deploying")) or battle_node.get("active_unit") == null:
		push_error("RunTestsHeadless: BattleScene failed to transition from deployment to Round 1")
		quit(1)
		return
	battle_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: BattleScene.tscn (11x9 Deployment -> Round 1)")

	# 5. Scene smoke-test: Hot-Seat 1v1 End-to-End (Auto-Draft P1+P2 -> Deploy P1 -> Deploy P2 -> Round 1)
	MatchState.reset()
	MatchState.mode = "hotseat"
	MatchState.p1_build = MatchState.create_auto_build(loader)
	MatchState.p2_build = MatchState.create_auto_build(loader)
	var hs_node: Node = battle_packed.instantiate()
	root.add_child(hs_node)
	await process_frame
	if not bool(hs_node.get("is_deploying")) or int(hs_node.get("deploy_side")) != 0:
		push_error("RunTestsHeadless: Hot-Seat failed to start P1 deployment")
		quit(1)
		return
	hs_node.call("_on_start_battle_pressed") # P1 done -> P2 deploy
	await process_frame
	if not bool(hs_node.get("is_deploying")) or int(hs_node.get("deploy_side")) != 1:
		push_error("RunTestsHeadless: Hot-Seat failed to transition to P2 deployment")
		quit(1)
		return
	var pass_ov: Control = hs_node.get("pass_device_overlay") as Control
	var p1_hidden: bool = true
	for u_v in (hs_node.get("units") as Array):
		if int(u_v.get("side")) == 0 and bool(u_v.get("visible")):
			p1_hidden = false
	if pass_ov == null or not pass_ov.visible or not p1_hidden:
		push_error("RunTestsHeadless: Hot-Seat must hide P1 army behind a pass-device screen during P2 deployment")
		quit(1)
		return
	hs_node.call("_on_start_battle_pressed") # P2 done -> Round 1
	await process_frame
	for u_v in (hs_node.get("units") as Array):
		if int(u_v.get("side")) == 0 and not bool(u_v.get("visible")):
			push_error("RunTestsHeadless: Hot-Seat P1 army must be visible again once the battle starts")
			quit(1)
			return
	if bool(hs_node.get("is_deploying")) or hs_node.get("active_unit") == null or (hs_node.get("units") as Array).size() < 14:
		push_error("RunTestsHeadless: Hot-Seat failed to start Round 1 with full 7v7 drafted armies")
		quit(1)
		return
	hs_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: Hot-Seat 7v7 (P1 Deploy -> P2 Deploy -> Round 1)")

	# 6. Scene smoke-test: Short 2v2 Tutorial
	MatchState.reset()
	MatchState.mode = "tutorial"
	var tut_node: Node = battle_packed.instantiate()
	root.add_child(tut_node)
	await process_frame
	if not bool(tut_node.get("_tutorial_active")) or (tut_node.get("units") as Array).size() != 4:
		push_error("RunTestsHeadless: Tutorial 2v2 failed to initialize")
		quit(1)
		return
	tut_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: Interactive 2v2 Tutorial")

	# 7. Scene test: Runic Altar 3-Rune stability + 4-Faction Hero Caster Pose Switching (idle -> cast -> idle)
	MatchState.reset()
	MatchState.mode = "quick3v3"
	MatchState.arena_scenario = "altar"
	var prev_speed: float = UnitNode.anim_speed
	UnitNode.anim_speed = 2.0
	var altar_node: Node = battle_packed.instantiate()
	root.add_child(altar_node)
	await process_frame
	var altar_board: IsoHexBoard = altar_node.get("board") as IsoHexBoard
	if str(altar_node.get("active_scenario_id")) != "altar" or altar_board == null or altar_board.rune_hexes.size() != 3:
		push_error("RunTestsHeadless: Altar arena failed rune check (sc=%s, runes=%d)" % [str(altar_node.get("active_scenario_id")), altar_board.rune_hexes.size() if altar_board else -1])
		quit(1)
		return
	for test_hero_id in ["lyra", "asmodeus", "eldrin", "brinn"]:
		var h_node: Node2D = altar_node.call("_spawn_hero_node", test_hero_id, test_hero_id, 0, Vector2(-490, -55), "") as Node2D
		if h_node == null or not h_node.has_meta("hero_spr") or not h_node.has_meta("idle_tex") or not h_node.has_meta("cast_tex"):
			push_error("RunTestsHeadless: Hero '%s' missing full-body caster sprite metadata" % test_hero_id)
			quit(1)
			return
		var h_spr: Sprite2D = h_node.get_meta("hero_spr") as Sprite2D
		var idle_t: Texture2D = h_node.get_meta("idle_tex") as Texture2D
		var cast_t: Texture2D = h_node.get_meta("cast_tex") as Texture2D
		if idle_t == null or cast_t == null or idle_t == cast_t or h_spr.texture != idle_t:
			push_error("RunTestsHeadless: Hero '%s' initial idle/cast textures invalid" % test_hero_id)
			quit(1)
			return
		# Start cast coroutine and verify immediate switch to cast_tex, then clean return to idle_tex
		var cast_state: Variant = altar_node.call("_animate_hero_cast", h_node, Color(1.0, 0.6, 0.2))
		if h_spr.texture != cast_t:
			push_error("RunTestsHeadless: Hero '%s' did not switch to cast_tex during cast" % test_hero_id)
			quit(1)
			return
		await cast_state
		if h_spr.texture != idle_t:
			push_error("RunTestsHeadless: Hero '%s' did not return to idle_tex after cast" % test_hero_id)
			quit(1)
			return
	UnitNode.anim_speed = prev_speed
	# Verify Feature #6 (Hero Card inspector) & Feature #7 (Tab turn-order overlay + No-Retaliation marker)
	altar_node.call("_show_hero_inspector", 0)
	var insp_c: Control = altar_node.get_node("HUD/InspectorCard") as Control
	var insp_t: Label = altar_node.get_node("HUD/InspectorCard/VBox/InspTitle") as Label
	if not insp_c.visible or not insp_t.text.contains("👑"):
		push_error("RunTestsHeadless: Hero Card inspector failed to open")
		quit(1)
		return
	altar_node.call("_hide_inspector")
	altar_node.call("_set_turn_order_overlay", true)
	var u_list: Array = altar_node.get("units") as Array
	var shown_orders: int = 0
	for u_v in u_list:
		var u_n: UnitNode = u_v as UnitNode
		if u_n.get("_turn_order_badge") != null and (u_n.get("_turn_order_badge") as Label).visible:
			shown_orders += 1
	if shown_orders == 0:
		push_error("RunTestsHeadless: Tab turn-order overlay did not show any badges")
		quit(1)
		return
	altar_node.call("_set_turn_order_overlay", false)
	var first_u: UnitNode = u_list[0] as UnitNode
	first_u.retaliated_this_round = true
	first_u.refresh_badges()
	if not (first_u.get("_no_retal_tag") as Label).visible:
		push_error("RunTestsHeadless: No-Retaliation tactical marker did not show after retaliation")
		quit(1)
		return
	# A stack standing in front of the focused creature fades its badges too, so they don't cover it.
	first_u.set_occluding(true)
	if (first_u.get("_pill_bg") as CanvasItem).self_modulate.a > 0.5 or (first_u.get("_count_label") as CanvasItem).self_modulate.a > 0.5:
		push_error("RunTestsHeadless: badges of an occluding stack must fade")
		quit(1)
		return
	first_u.set_occluding(false)
	first_u.set_hovered(true)
	if (first_u.get("_pill_bg") as CanvasItem).z_index <= UnitNode.BADGE_Z:
		push_error("RunTestsHeadless: badges of the hovered stack must draw above other badges")
		quit(1)
		return
	first_u.set_hovered(false)
	# Verify Match Seed, Replay file saver, and Feedback modal
	if int(altar_node.get("current_match_seed")) < 100000:
		push_error("RunTestsHeadless: Match seed not initialized")
		quit(1)
		return
	var saved_rp: String = str(altar_node.call("_save_replay_file"))
	if not FileAccess.file_exists(saved_rp):
		push_error("RunTestsHeadless: Replay file was not written: %s" % saved_rp)
		quit(1)
		return
	altar_node.call("_open_feedback_modal")
	if not (altar_node.get_node("HUD/FeedbackOverlay") as Control).visible:
		push_error("RunTestsHeadless: Feedback modal did not open")
		quit(1)
		return
	(altar_node.get_node("HUD/FeedbackOverlay") as Control).visible = false
	MatchState.arena_scenario = "ruins"
	altar_node.queue_free()
	await process_frame
	print("✅ Scene Smoke-Test PASSED: Altar 3 Runes + 4-Faction Hero Casters + Hero Card + Tab Order + No-Retal + Seed/Replay/Feedback")

	# 8. Android: battle save at turn start -> resume skips deployment with the same stacks; Back button
	if not await _test_battle_save_and_back(battle_packed):
		quit(1)
		return
	print("✅ Scene Test PASSED: Battle save -> Continue (same stacks, no deployment) + Back button + menu Continue")

	# 9. «Похід Лабіринтом»: map -> battle -> losses carried over -> map; defeat ends the run
	if not await _test_run_mode(battle_packed, loader):
		quit(1)
		return
	print("✅ Scene Test PASSED: Run mode map (3 floors) -> battle -> losses carried -> map -> defeat screen + menu Continue")

	# 10. Phone controls: touch melee aiming (pick the strike hex, tap again to hit) + camera stays on the map
	if not await _test_touch_controls(battle_packed):
		quit(1)
		return
	print("✅ Scene Test PASSED: Touch melee aiming (choose strike hex) + Defend badge + camera kept on the map")

	print("🎉 RunTestsHeadless: ALL LOGIC + SCENE SMOKE TESTS PASSED")
	quit(0)


func _test_touch_controls(battle_packed: PackedScene) -> bool:
	MatchState.reset()
	MatchState.mode = "quick3v3"
	var b: Node = battle_packed.instantiate()
	root.add_child(b)
	await process_frame
	b.call("_on_start_battle_pressed")
	await process_frame
	for i in range(300):
		if bool(b.call("_is_human_turn")) and not bool(b.get("is_busy")):
			break
		await process_frame
	if not bool(b.call("_is_human_turn")):
		b.queue_free()
		return _fail("touch test: no human turn")
	var au: UnitNode = b.get("active_unit") as UnitNode
	var board: IsoHexBoard = b.get("board") as IsoHexBoard
	var enemy: UnitNode = null
	for u_v in (b.get("units") as Array):
		var u: UnitNode = u_v as UnitNode
		if u.side != au.side and u.count > 0 and not u.is_big():
			enemy = u
			break
	# Put an enemy two hexes in front of the active unit (an open spot) so it has several strike hexes
	var tgt: Vector2i = Vector2i(-1, -1)
	for off in [Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, -1), Vector2i(3, 0)]:
		var c: Vector2i = au.cell + off
		if HexMath.in_bounds(c) and not board.obstacles.has(c) and b.call("_get_unit_at", c) == null:
			tgt = c
			break
	if enemy == null or tgt == Vector2i(-1, -1):
		b.queue_free()
		return _fail("touch test: could not place an enemy")
	enemy.place_at_cell(tgt, board.hex_radius)
	b.call("_refresh_highlights")
	b.set("touch_aim_mode", true)
	var tgt_world: Vector2 = board.to_global(HexMath.hex_to_iso(tgt, board.hex_radius))
	await b.call("_handle_board_click_at_world", tgt_world)
	var pa: Dictionary = b.get("_pending_attack")
	if pa.is_empty() or board.approach_cells.size() < 2:
		b.queue_free()
		return _fail("touch test: tapping an enemy did not show the strike hexes")
	var slots: Array = pa["slots"]
	var pick: Vector2i = slots[slots.size() - 1]
	if pick == (pa["move_cell"] as Vector2i):
		pick = slots[0]
	await b.call("_handle_board_click_at_world", board.to_global(HexMath.hex_to_iso(pick, board.hex_radius)))
	if (b.get("_pending_attack") as Dictionary).get("move_cell", Vector2i(-9, -9)) != pick:
		b.queue_free()
		return _fail("touch test: tapping a strike hex did not choose it")
	var before: int = enemy.count * 100000 + enemy.top_hp
	await b.call("_handle_board_click_at_world", tgt_world)
	if au.cell != pick or enemy.count * 100000 + enemy.top_hp == before:
		b.queue_free()
		return _fail("touch test: second tap on the enemy did not strike from the chosen hex")
	# Defend shows the shield badge until the next round
	for i in range(300):
		if bool(b.call("_is_human_turn")) and not bool(b.get("is_busy")) and int(b.get("winner")) == -1:
			break
		await process_frame
	if int(b.get("winner")) == -1 and bool(b.call("_is_human_turn")):
		var du: UnitNode = b.get("active_unit") as UnitNode
		await b.call("_on_defend_pressed")
		if not du.defending or du.get("_defend_badge") == null or not (du.get("_defend_badge") as Node2D).visible:
			b.queue_free()
			return _fail("touch test: Defend did not show the shield badge")
	# Camera: a drag far away is pulled back over the battlefield
	var cam: Camera2D = b.get("camera") as Camera2D
	cam.zoom = Vector2(2.0, 2.0)
	cam.position = Vector2(5000, 5000)
	b.call("_clamp_camera")
	var bounds: Rect2 = b.call("_camera_bounds")
	if not bounds.has_point(cam.position):
		b.queue_free()
		return _fail("touch test: camera left the map (%s)" % str(cam.position))
	b.queue_free()
	await process_frame
	return true


func _fail(msg: String) -> bool:
	push_error("RunTestsHeadless: " + msg)
	return false


func _test_battle_save_and_back(battle_packed: PackedScene) -> bool:
	BattleSave.clear()
	BattleSave.pending_resume = {}
	MatchState.reset()
	MatchState.mode = "quick3v3"
	MatchState.arena_scenario = "altar"
	var b1: Node = battle_packed.instantiate()
	root.add_child(b1)
	await process_frame
	if BattleSave.has_save():
		return _fail("no battle save may exist during deployment")
	b1.call("_on_start_battle_pressed")
	var save: Dictionary = BattleSave.load_save()
	if save.is_empty():
		return _fail("battle save was not written at the first turn")
	if str(save.get("scenario_id")) != "altar" or (save["units"] as Array).size() != 6:
		return _fail("battle save has wrong arena or stack list")
	# Back button: opens the pause menu, then closes it again.
	b1.call("_handle_back", true)
	if not (b1.get("pause_overlay") as Control).visible:
		return _fail("Back did not open the pause menu in battle")
	b1.call("_handle_back", true)
	if (b1.get("pause_overlay") as Control).visible:
		return _fail("second Back did not close the pause menu")
	b1.queue_free()
	await process_frame

	# Hand-edit the save, as if a few turns had passed, so a fresh battle cannot match it by chance.
	var units_s: Array = save["units"] as Array
	(units_s[0] as Dictionary)["count"] = 2
	(units_s[0] as Dictionary)["cell"] = Vector2i(4, 3)
	(units_s[0] as Dictionary)["acted"] = true
	(units_s[0] as Dictionary)["haste_turns"] = 2
	(units_s[5] as Dictionary)["count"] = 0
	save["round_num"] = 4
	save["side_mana"] = [17, 33]
	BattleSave.write(save)

	# Main menu shows "Продовжити бій" while a save exists.
	var menu_node: Node = (load("res://scenes/menus/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu_node)
	await process_frame
	var btn_cont: Button = menu_node.find_child("BtnContinue", true, false) as Button
	if btn_cont == null or not btn_cont.visible or not btn_cont.text.contains("Раунд 4"):
		return _fail("main menu does not offer to continue the saved battle")
	menu_node.queue_free()
	await process_frame

	MatchState.reset()
	MatchState.arena_scenario = "ruins"
	BattleSave.pending_resume = BattleSave.load_save()
	var b2: Node = battle_packed.instantiate()
	root.add_child(b2)
	# Checked right after _ready, before the first resumed turn can move anything.
	if bool(b2.get("is_deploying")):
		return _fail("resumed battle went back to deployment")
	if str(b2.get("active_scenario_id")) != "altar" or int(b2.get("round_num")) != 4 or MatchState.mode != "quick3v3":
		return _fail("resumed battle lost arena, round or mode")
	var mana: Array = b2.get("side_mana") as Array
	if int(mana[0]) != 17 or int(mana[1]) != 33:
		return _fail("resumed battle lost hero mana")
	var r_units: Array = b2.get("units") as Array
	if r_units.size() != 6:
		return _fail("resumed battle has %d stacks instead of 6" % r_units.size())
	var u0: UnitNode = r_units[0] as UnitNode
	if u0.count != 2 or u0.cell != Vector2i(4, 3) or not u0.acted or u0.haste_turns != 2:
		return _fail("resumed stack lost count/cell/acted/haste (%d %s %s %d)" % [u0.count, str(u0.cell), str(u0.acted), u0.haste_turns])
	if (r_units[5] as UnitNode).count != 0:
		return _fail("a dead stack came back alive after resume")
	for i in range(r_units.size()):
		var su: Dictionary = units_s[i] as Dictionary
		var ru: UnitNode = r_units[i] as UnitNode
		if ru.unit_id != str(su["unit_id"]) or ru.side != int(su["side"]):
			return _fail("resumed stacks are in a different order")
	await process_frame
	var act: UnitNode = b2.get("active_unit") as UnitNode
	if act == null or act == u0 or act.count <= 0:
		return _fail("resumed battle did not pick a living, not-yet-acted stack")
	b2.queue_free()
	await process_frame
	BattleSave.clear()
	MatchState.reset()
	MatchState.arena_scenario = "ruins"
	return true


func _end_battle_now(b: Node, p1_win: bool, p1_first_count: int) -> void:
	# Ends the battle by hand: the losing side is wiped, the first stack of the player keeps p1_first_count.
	var first_done: bool = false
	for u_v in (b.get("units") as Array):
		var u: UnitNode = u_v as UnitNode
		if u.side == 0:
			if not p1_win:
				u.count = 0
			elif not first_done:
				u.count = p1_first_count
				first_done = true
		elif p1_win:
			u.count = 0
	b.call("_check_winner")


func _test_run_mode(battle_packed: PackedScene, loader: DataLoader) -> bool:
	BattleSave.clear()
	RunState.clear()
	MatchState.reset()
	seed(555)
	RunState.start_new_run(MatchState.create_auto_build(loader), loader, 2026)
	var first_slot: Dictionary = RunState.army()[0]

	var map_packed: PackedScene = load("res://scenes/run/RunMapScene.tscn") as PackedScene
	var map1: Node = map_packed.instantiate()
	root.add_child(map1)
	await process_frame
	var floors_box: Node = map1.find_child("FloorsBox", true, false)
	if floors_box == null or floors_box.get_child_count() != 3:
		return _fail("run map must show 3 floors")
	var avail: Array = RunState.available_nodes()
	var enabled: int = 0
	for n_v in avail:
		var b: Button = map1.find_child("Node_" + str((n_v as Dictionary)["id"]), true, false) as Button
		if b != null and not b.disabled:
			enabled += 1
	if enabled != 3:
		return _fail("run map must offer 3 open nodes at the start (got %d)" % enabled)
	map1.queue_free()
	await process_frame

	# Battle 1: win, losing all but 1 of the first stack.
	var node1: Dictionary = avail[0]
	if not RunState.begin_node(str(node1["id"])):
		return _fail("could not begin the first run node")
	var b1: Node = battle_packed.instantiate()
	root.add_child(b1)
	await process_frame
	if (b1.get("units") as Array).size() != RunState.army().size() + (node1["enemy_build"]["army"] as Array).size():
		return _fail("run battle did not spawn the run army against the node's enemy")
	b1.call("_on_start_battle_pressed")
	_end_battle_now(b1, true, 1)
	await process_frame
	if int(RunState.data.get("battles_won", 0)) != 1 or int(RunState.data.get("step", 0)) != 1:
		return _fail("winning a run battle did not advance the run")
	if int((RunState.army()[0] as Dictionary)["count"]) != 1 or int(first_slot["count"]) <= 1:
		return _fail("losses in battle were not carried over to the run army")
	if (b1.get("btn_rematch") as Button).visible or not (b1.get("btn_new_draft") as Button).text.contains("мапи"):
		return _fail("run end screen must hide rematch and lead back to the map")
	if BattleSave.has_save():
		return _fail("a finished run battle must not leave a battle save")
	b1.queue_free()
	await process_frame

	# Main menu: "Продовжити похід" is offered.
	var menu_node: Node = (load("res://scenes/menus/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu_node)
	await process_frame
	var btn_cr: Button = menu_node.find_child("BtnContinueRun", true, false) as Button
	if btn_cr == null or not btn_cr.visible or not btn_cr.text.contains("бій 2 з 7"):
		return _fail("main menu does not offer to continue the run")
	if (menu_node.find_child("BtnRun", true, false) as Button) == null:
		return _fail("main menu has no run mode button")
	menu_node.queue_free()
	await process_frame

	# The map shows the 1-of-3 reward for battle 1 first.
	var map_r: Node = map_packed.instantiate()
	root.add_child(map_r)
	await process_frame
	var rew_btn: Button = map_r.find_child("BtnReward0", true, false) as Button
	if rew_btn == null or not RunState.has_pending_reward():
		return _fail("run map must offer the 1-of-3 reward after a won battle")
	rew_btn.emit_signal("pressed")
	await process_frame
	if RunState.has_pending_reward():
		return _fail("choosing a reward on the map did not take it")
	# Next step is an event node: visit it from the map.
	var ev: Dictionary = RunState.available_nodes()[0]
	var ev_btn: Button = map_r.find_child("Node_" + str(ev["id"]), true, false) as Button
	if ev_btn == null or ev_btn.disabled or RunState.is_battle_kind(str(ev["kind"])):
		return _fail("run map must offer an Altar/Treasury/Riddle step between battles")
	ev_btn.emit_signal("pressed")
	await process_frame
	map_r.queue_free()
	await process_frame
	# Win battles 2 and 3 (the Guardian): the map then opens the Camp.
	for _i in range(2):
		_resolve_run_choices()
		RunState.begin_node(str((RunState.available_nodes()[0] as Dictionary)["id"]))
		RunState.finish_battle(true, RunState.army().duplicate(true))
	RunState.choose_reward(1)
	var map_c: Node = map_packed.instantiate()
	root.add_child(map_c)
	await process_frame
	var camp_ov: Control = map_c.find_child("CampOverlay", true, false) as Control
	var camp_all: Button = map_c.find_child("BtnCampAll", true, false) as Button
	if camp_ov == null or not camp_ov.visible or camp_all == null:
		return _fail("run map must open the Camp after the floor Guardian")
	var before_camp: int = RunState.army_unit_total()
	camp_all.emit_signal("pressed")
	await process_frame
	if not RunState.has_pending_camp() or RunState.army_unit_total() <= before_camp:
		return _fail("Camp 'heal all' did not bring the fallen back")
	map_c.queue_free()
	await process_frame

	var leave_btn: Button = null
	map_c = map_packed.instantiate()
	root.add_child(map_c)
	await process_frame
	leave_btn = map_c.find_child("BtnCampLeave", true, false) as Button
	if leave_btn == null:
		return _fail("Camp must have a button to leave for the next floor")
	leave_btn.emit_signal("pressed")
	await process_frame
	if RunState.has_pending_camp():
		return _fail("leaving the Camp did not close it")
	map_c.queue_free()
	await process_frame
	_resolve_run_choices()

	# Battle 4: defeat ends the run; the map then shows the result screen.
	var node2: Dictionary = RunState.available_nodes()[0]
	RunState.begin_node(str(node2["id"]))
	var b2: Node = battle_packed.instantiate()
	root.add_child(b2)
	await process_frame
	b2.call("_on_start_battle_pressed")
	_end_battle_now(b2, false, 0)
	await process_frame
	if str(RunState.data.get("status", "")) != "lost":
		return _fail("a lost run battle must end the run")
	b2.queue_free()
	await process_frame
	var map2: Node = map_packed.instantiate()
	root.add_child(map2)
	await process_frame
	var overlay: Control = map2.find_child("ResultOverlay", true, false) as Control
	if overlay == null or not overlay.visible:
		return _fail("run map must show the result screen after a lost run")
	map2.queue_free()
	await process_frame
	RunState.clear()
	BattleSave.clear()
	MatchState.reset()
	MatchState.arena_scenario = "ruins"
	return true


func _resolve_run_choices() -> void:
	for _g in range(20):
		if RunState.has_pending_reward():
			RunState.choose_reward(0)
		elif RunState.has_pending_riddle():
			RunState.answer_riddle(false)
		elif RunState.has_pending_camp():
			RunState.leave_camp()
		else:
			var av: Array = RunState.available_nodes()
			if av.is_empty() or RunState.is_battle_kind(str((av[0] as Dictionary)["kind"])):
				return
			RunState.visit_event(str((av[0] as Dictionary)["id"]))
