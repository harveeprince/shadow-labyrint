extends SceneTree
## Balance simulation of «Похід»: the AI plays the player side too (prefers reinforcements,
## heals all and hires in the Camp). Run:
##   K=1.0 DIFF=normal|nightmare|heroic godot --headless --path godot --script res://scripts/tools/RunBalanceSim.gd
## K scales every enemy army (RunState.enemy_scale).
func _init() -> void:
	ProgressionSystem.save_path_override = "user://sim_prog.json"
	var loader := DataLoader.new(); loader.load_all("res://data/game_data.json")
	var N: int = 80
	var k: float = float(OS.get_environment("K")) if OS.get_environment("K") != "" else 1.0
	RunState.enemy_scale = k
	var reached: Array = [0,0,0,0,0,0,0,0]
	var loss_share: Array = [0.0,0.0,0.0,0.0,0.0,0.0,0.0]
	var fights: Array = [0,0,0,0,0,0,0]
	for r in range(N):
		seed(1000 + r)
		var heroes: Array = loader.raw_data["heroes"]
		var hrng := RandomNumberGenerator.new(); hrng.seed = 5000 + r
		var b: Dictionary = RunState.make_run_build(heroes[r % heroes.size()], loader, hrng)
		RunState.start_new_run(b, loader, 2000 + r, {}, OS.get_environment("DIFF") if OS.get_environment("DIFF") != "" else "normal")
		var bi: int = 0
		while RunState.is_active():
			# answer pending stuff: prefer reinforce, then elite, then gold
			for _g in range(30):
				if RunState.has_pending_reward():
					var opts: Array = RunState.pending_reward()["options"]
					var pick: int = 0
					for pref in ["reinforce", "elite", "gold"]:
						var found: bool = false
						for i in range(opts.size()):
							if str(opts[i]["type"]) == pref:
								pick = i; found = true; break
						if found: break
					RunState.choose_reward(pick)
				elif RunState.has_pending_riddle():
					RunState.answer_riddle(false)
				elif RunState.has_pending_camp():
					RunState.apply_camp("all")
					var again: bool = true
					while again:
						again = false
						for s_v in (RunState.data["start_army"] as Array):
							var uid: String = str(s_v["unitId"])
							if RunState.gold() >= RunState.hire_cost(uid) and RunState.hire(uid):
								again = true
					RunState.leave_camp()
				else:
					var avail: Array = RunState.available_nodes()
					if avail.is_empty() or RunState.is_battle_kind(str(avail[0]["kind"])): break
					RunState.visit_event(str(avail[0]["id"]))
			var avail2: Array = RunState.available_nodes()
			if avail2.is_empty(): break
			var node: Dictionary = avail2[0]
			RunState.begin_node(str(node["id"]))
			reached[bi] += 1
			var eng := BattleEngine.new()
			eng.setup_match(MatchState.p1_build, MatchState.p2_build, loader, 3000 + r * 10 + bi)
			var t: int = 0
			while eng.winner == -1 and t < 2000:
				eng.step_ai_turn(); t += 1
			var surv: Array = []
			var before: int = RunState.army_unit_total()
			for u in eng.units:
				if int(u["side"]) == 0 and int(u["count"]) > 0:
					surv.append({"unitId": str(u["id"]), "count": int(u["count"])})
			var won: bool = eng.winner == 0
			RunState.finish_battle(won, surv, eng.round_num)
			if won:
				var after: int = 0
				for s in surv: after += int(s["count"])
				loss_share[bi] += 1.0 - float(mini(after, before)) / float(maxi(1, before))
				fights[bi] += 1
			bi += 1
		reached[7] += 1 if str(RunState.data.get("status","")) == "won" else 0
		RunState.clear()
	var out: String = ""
	for i in range(7):
		out += "battle %d: reached %d, won %d, avg loss when won %.0f%%\n" % [i+1, reached[i], fights[i], 100.0 * loss_share[i] / maxf(1.0, fights[i])]
	out += ("k=%.2f runs won %d / %d" % [k, reached[7], N])
	print(out)
	DirAccess.remove_absolute(ProgressionSystem.save_path_override)
	quit()
