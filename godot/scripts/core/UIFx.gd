class_name UIFx
extends RefCounted

## Small shared animation helpers for menus, overlays and messages:
## - change_scene(): fade to black, switch scene, fade back in
## - install(): every Button in the game gently grows on hover and squeezes on press
## - pop_in() / show_overlay(): windows appear with a short fade + scale "pop"
## - toast(): a message card in the middle of the screen that stays long enough to read
## All of it is switched off for the automated test runners (headless), so tests stay instant.

const FADE_OUT: float = 0.18
const FADE_IN: float = 0.28

static var _installed: bool = false
static var _fading: bool = false
static var _toast_queue: Array[String] = []
static var _toast_busy: bool = false
static var _toast_layer: CanvasLayer = null


static func enabled(tree: SceneTree) -> bool:
	return tree != null and not MatchState.is_automated_test_runner(tree)


# ───────────────────────── scene changes ─────────────────────────

## Fades the screen to black, changes the scene, then fades the new scene in.
static func change_scene(tree: SceneTree, path: String) -> Error:
	if not enabled(tree):
		return tree.change_scene_to_file(path)
	if _fading:
		return OK
	if not ResourceLoader.exists(path):
		return ERR_FILE_NOT_FOUND
	_fading = true
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "SceneFade"
	layer.layer = 120
	var veil: ColorRect = ColorRect.new()
	veil.color = Color(0.02, 0.015, 0.012, 1.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP # no double taps while switching
	veil.modulate.a = 0.0
	layer.add_child(veil)
	tree.root.add_child(layer)
	var tw: Tween = layer.create_tween()
	tw.tween_property(veil, "modulate:a", 1.0, FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		tree.change_scene_to_file(path)
	)
	tw.tween_interval(0.06) # let the new scene build its UI under the veil
	tw.tween_property(veil, "modulate:a", 0.0, FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_fading = false
		layer.queue_free()
	)
	return OK


# ───────────────────────── buttons ─────────────────────────

## Call once from any scene's _ready(): from then on every Button that enters the tree
## gets the hover / press animation.
static func install(scene_root: Node) -> void:
	var tree: SceneTree = scene_root.get_tree()
	if _installed or not enabled(tree):
		return
	_installed = true
	tree.node_added.connect(_on_node_added)
	# Buttons that already exist in this first scene.
	_attach_all(scene_root)


static func _attach_all(n: Node) -> void:
	if n is BaseButton:
		_attach_button(n as BaseButton)
	for c in n.get_children():
		_attach_all(c)


static func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		_attach_button(n as BaseButton)


static func _attach_button(b: BaseButton) -> void:
	if b.has_meta("uifx") or b.has_meta("no_fx") or b is CheckBox or b is CheckButton:
		return
	b.set_meta("uifx", true)
	b.mouse_entered.connect(func() -> void: _btn_scale(b, 1.035, 0.12))
	b.mouse_exited.connect(func() -> void: _btn_scale(b, 1.0, 0.16))
	b.button_down.connect(func() -> void: _btn_scale(b, 0.955, 0.06))
	b.button_up.connect(func() -> void:
		_btn_scale(b, 1.035 if b.is_hovered() else 1.0, 0.18, Tween.TRANS_BACK)
	)


static func _btn_scale(b: BaseButton, target: float, dur: float, trans: int = Tween.TRANS_SINE) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	if b.disabled and target > 1.0:
		return
	b.pivot_offset = b.size * 0.5
	if b.has_meta("uifx_tw"):
		var old: Variant = b.get_meta("uifx_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var tw: Tween = b.create_tween()
	tw.tween_property(b, "scale", Vector2(target, target), dur).set_trans(trans).set_ease(Tween.EASE_OUT)
	b.set_meta("uifx_tw", tw)


# ───────────────────────── windows ─────────────────────────

## A window appears: fades in and grows from 92% to 100% with a soft overshoot.
static func pop_in(c: CanvasItem, dur: float = 0.26, from_scale: float = 0.92) -> void:
	if c == null or not c.is_inside_tree() or not enabled(c.get_tree()):
		return
	c.modulate.a = 0.0
	var tw: Tween = c.create_tween()
	tw.set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, dur * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if c is Control:
		var ctrl: Control = c as Control
		ctrl.scale = Vector2(from_scale, from_scale)
		# Size is known only after the containers have laid it out.
		ctrl.pivot_offset = ctrl.size * 0.5
		tw.tween_callback(func() -> void: ctrl.pivot_offset = ctrl.size * 0.5)
		tw.tween_property(ctrl, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shows a full-screen overlay: the dark backdrop fades in, the card in it pops.
static func show_overlay(overlay: CanvasItem) -> void:
	if overlay == null:
		return
	overlay.visible = true
	if not overlay.is_inside_tree() or not enabled(overlay.get_tree()):
		return
	overlay.modulate.a = 0.0
	var tw: Tween = overlay.create_tween()
	tw.tween_property(overlay, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var card: Control = _find_card(overlay)
	if card != null:
		_pop_card_deferred.call_deferred(card)


static func _pop_card_deferred(card: Control) -> void:
	if is_instance_valid(card):
		pop_in(card, 0.3, 0.9)


## The first panel-like Control inside an overlay (skipping plain layout helpers).
static func _find_card(n: Node) -> Control:
	for c in n.get_children():
		if c is PanelContainer or c is Panel:
			return c as Control
	for c in n.get_children():
		if c is CenterContainer or c is MarginContainer:
			var inner: Control = _find_card(c)
			if inner != null:
				return inner
	return null


## A list of items appears one after another (cards, rows, buttons).
static func stagger_in(items: Array, step: float = 0.045, rise: float = 14.0) -> void:
	var i: int = 0
	for it_v in items:
		var it: CanvasItem = it_v as CanvasItem
		if it == null or not it.is_inside_tree() or not enabled(it.get_tree()):
			continue
		it.modulate.a = 0.0
		var tw: Tween = it.create_tween()
		tw.tween_interval(step * float(i))
		tw.tween_property(it, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if it is Node2D:
			var n2: Node2D = it as Node2D
			var base_y: float = n2.position.y
			n2.position.y = base_y + rise
			tw.parallel().tween_property(n2, "position:y", base_y, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1


## Short "punch" to draw the eye to something that just changed (a number, a badge).
static func punch(c: CanvasItem, amount: float = 0.22, dur: float = 0.32) -> void:
	if c == null or not c.is_inside_tree() or not enabled(c.get_tree()):
		return
	var base: Vector2 = Vector2.ONE
	if c is Control:
		(c as Control).pivot_offset = (c as Control).size * 0.5
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", base * (1.0 + amount), dur * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", base, dur * 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ───────────────────────── messages ─────────────────────────

## How long a message stays: long enough to read it calmly.
static func toast_seconds(msg: String) -> float:
	return clampf(3.5 + float(msg.length()) * 0.06, 4.5, 10.0)


## A message card in the middle of the screen. It pops in, stays long enough to read
## (longer text stays longer), and a tap anywhere closes it early. Several messages in
## a row are shown one after another, not on top of each other.
static func toast(parent: Node, msg: String) -> void:
	if parent == null or msg == "" or not parent.is_inside_tree():
		return
	if _toast_busy and not is_instance_valid(_toast_layer):
		_toast_busy = false # the last one went away with its scene
		_toast_queue.clear()
	_toast_queue.append(msg)
	if not _toast_busy:
		_next_toast(parent)


static func _next_toast(parent: Node) -> void:
	if _toast_queue.is_empty() or not is_instance_valid(parent) or not parent.is_inside_tree():
		_toast_busy = false
		_toast_queue.clear()
		return
	_toast_busy = true
	var msg: String = _toast_queue.pop_front()
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "ToastLayer"
	layer.layer = 90
	parent.add_child(layer)
	_toast_layer = layer

	var catcher: Control = Control.new()
	catcher.name = "Toast"
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(catcher)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catcher.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.name = "ToastCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.055, 0.04, 0.96)
	sb.border_color = Color(0.86, 0.66, 0.30, 0.95)
	sb.set_border_width_all(2)
	sb.border_width_top = 3
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 20
	sb.content_margin_bottom = 18
	sb.shadow_color = Color(0, 0, 0, 0.65)
	sb.shadow_size = 22
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	var lbl: Label = Label.new()
	lbl.name = "ToastText"
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size.x = clampf(float(msg.length()) * 11.0, 320.0, 620.0)
	lbl.add_theme_font_size_override("font_size", 22)
	var f: Font = MenuStyle.display_font(0)
	if f != null:
		lbl.add_theme_font_override("font", f)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.58))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	v.add_child(lbl)
	var hint: Label = Label.new()
	hint.text = Loc.s("натисни, щоб закрити")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.68, 0.55, 0.7))
	v.add_child(hint)

	var closed: Array[bool] = [false]
	var close: Callable = func() -> void:
		if closed[0] or not is_instance_valid(layer):
			return
		closed[0] = true
		var out: Tween = layer.create_tween()
		out.set_parallel(true)
		out.tween_property(card, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		out.tween_property(card, "scale", Vector2(0.96, 0.96), 0.35)
		out.chain().tween_callback(func() -> void:
			layer.queue_free()
			_next_toast(parent)
		)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			close.call()
	)

	if not enabled(parent.get_tree()):
		# Tests: keep it on screen (they may read it), no timers.
		_toast_busy = false
		return
	card.modulate.a = 0.0
	card.scale = Vector2(0.85, 0.85)
	var tw: Tween = layer.create_tween()
	tw.tween_interval(0.0)
	tw.tween_callback(func() -> void: card.pivot_offset = card.size * 0.5)
	tw.tween_property(card, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(card, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(toast_seconds(msg))
	tw.tween_callback(close)
