extends CanvasLayer
## All on-screen UI, built in code: stats, clock, wind, prompts, messages, fear effect,
## and the panels (inventory/crafting, tribe, milestones, help, death, game over).

const FPS_SCRIPT := preload("res://scripts/ui/fps_counter.gd")
const VALLEY_MAP := preload("res://scripts/ui/valley_map.gd")
const FEAR_SHADER := preload("res://shaders/fear.gdshader")
const ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
const COMPASS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var fear_rect: ColorRect
var bars := {}
var info: Label
var prompt_label: Label
var hotbar: Label
var status: Label
var messages: VBoxContainer
var panel: PanelContainer
var panel_box: VBoxContainer
var panel_kind := ""
var _refresh := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.hud = self
	Game.message.connect(_on_message)
	Game.milestone_reached.connect(func(_id, title): _on_message("MILESTONE: " + title))
	Game.player_died.connect(func(): _open("death"))
	Game.game_over.connect(func(): _open("gameover"))
	Game.tribe_changed.connect(_on_tribe_changed)
	_build()
	_on_message("Welcome to the valley. Press H for controls, Esc for the menu.")


func _build() -> void:
	fear_rect = ColorRect.new()
	fear_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fear_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = FEAR_SHADER
	fear_rect.material = sm
	fear_rect.visible = false
	add_child(fear_rect)

	var fps := Label.new()
	fps.set_script(FPS_SCRIPT)
	fps.position = Vector2(16, 12)
	_style(fps, 20)
	add_child(fps)

	var cross := Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.position = Vector2(-10, -16)
	cross.size = Vector2(20, 32)
	_style(cross, 24)
	add_child(cross)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position = Vector2(-400, 30)
	prompt_label.size = Vector2(800, 40)
	_style(prompt_label, 22)
	add_child(prompt_label)

	var stats := VBoxContainer.new()
	stats.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stats.position = Vector2(20, -190)
	stats.add_theme_constant_override("separation", 4)
	add_child(stats)
	for b in [["Health", Color(0.85, 0.2, 0.2)], ["Hunger", Color(0.9, 0.55, 0.15)], ["Thirst", Color(0.25, 0.55, 0.95)], ["Stamina", Color(0.95, 0.85, 0.2)], ["Fear", Color(0.6, 0.2, 0.75)]]:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = b[0]
		l.custom_minimum_size = Vector2(80, 0)
		_style(l, 16)
		row.add_child(l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(220, 16)
		pb.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = b[1]
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		row.add_child(pb)
		stats.add_child(row)
		bars[b[0]] = pb

	status = Label.new()
	status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status.position = Vector2(20, -222)
	status.size = Vector2(500, 28)
	_style(status, 18)
	status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	add_child(status)

	info = Label.new()
	info.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	info.position = Vector2(-360, 12)
	info.size = Vector2(340, 140)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style(info, 18)
	add_child(info)

	hotbar = Label.new()
	hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.position = Vector2(-400, -50)
	hotbar.size = Vector2(800, 30)
	hotbar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(hotbar, 18)
	add_child(hotbar)

	messages = VBoxContainer.new()
	messages.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	messages.position = Vector2(-520, -60)
	messages.size = Vector2(500, 300)
	messages.alignment = BoxContainer.ALIGNMENT_END
	add_child(messages)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	panel = PanelContainer.new()
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.05, 0.92)
	sb.set_content_margin_all(18)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 480)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	panel_box = VBoxContainer.new()
	panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_box.add_theme_constant_override("separation", 8)
	scroll.add_child(panel_box)
	center.add_child(panel)


func _style(l: Label, size: int) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- per frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	var p = Game.player
	if p == null:
		return
	var s: Survival = p.survival
	bars.Health.value = s.health
	bars.Hunger.value = s.hunger
	bars.Thirst.value = s.thirst
	bars.Stamina.value = s.stamina
	bars.Fear.value = p.fear.fear * 100.0
	var f: float = p.fear.screen_effect()
	fear_rect.visible = f > 0.01
	if fear_rect.visible:
		var mat := fear_rect.material as ShaderMaterial
		mat.set_shader_parameter("fear", f)
		mat.set_shader_parameter("pulse", p.fear.pulse)
	prompt_label.text = p.prompt
	var st: Array = []
	if p.survival.bleeding > 0.0:
		st.append("BLEEDING (B: bandage)")
	if p.survival.leg > 0.0:
		st.append("Hurt leg")
	if p.survival.hunger < 15.0:
		st.append("Starving")
	if p.survival.thirst < 15.0:
		st.append("Parched")
	status.text = "   ".join(st)
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.25
		_update_info(p)
		_update_hotbar(p)


func _update_info(p: Node) -> void:
	var h := int(Game.time_of_day)
	var m := int((Game.time_of_day - h) * 60.0)
	var season := "Dry season" if Game.is_dry_season() else "Wet season"
	season += "  -  " + {"clear": "Clear", "cloudy": "Cloudy", "rain": "Rain", "storm": "Thunderstorm"}[Game.weather]
	var w := Game.wind_dir
	var world_angle := atan2(w.x, -w.z)
	var cam_fwd: Vector3 = -p.camera.global_basis.z
	var view_angle := atan2(cam_fwd.x, -cam_fwd.z)
	var rel := wrapf(world_angle - view_angle, -PI, PI)
	var arrow: String = ARROWS[posmod(int(round(rel / (PI / 4.0))), 8)]
	var compass: String = COMPASS[posmod(int(round(world_angle / (PI / 4.0))), 8)]
	var speed_txt := "   [time x%d]" % int(Game.time_scale) if Game.time_scale > 1.0 else ""
	info.text = "Day %d   %02d:%02d%s\n%s\nWind %s blowing %s\nTribe: %d   You are: %s" % [
		Game.day, h, m, speed_txt, season, arrow, compass, Game.tribe_size(), Game.player_name]


func _update_hotbar(p: Node) -> void:
	var parts: Array = []
	var names := {"hands": "Hands", "stone_axe": "Axe", "spear": "Spear", "flint_spear": "Flint spear", "torch": "Torch"}
	var i := 1
	for t in p.TOOLS:
		var have: bool = t == "hands" or p.inventory.get(t, 0) > 0
		var label: String = "[%d] %s" % [i, names[t]]
		if t in ["spear", "flint_spear", "torch"] and have:
			label += " x%d" % p.inventory[t]
		if not have:
			label = "[%d] -" % i
		if t == p.equipped:
			label = "> " + label + " <"
		parts.append(label)
		i += 1
	var noise_txt := "quiet" if p.noise < 0.2 else ("loud" if p.noise > 0.7 else "normal")
	var extra := ""
	if p.inventory.get("waterskin", 0) > 0:
		extra += "    Water %d/%d (Q)" % [p.water, p.WATERSKIN_MAX]
	if p.inventory.get("bandage", 0) > 0:
		extra += "    Bandages %d (B)" % p.inventory.bandage
	if p.equipped == "torch":
		extra += "    Torch %d%%" % int(100.0 * p.torch_fuel / p.TORCH_TIME)
	hotbar.text = "   ".join(parts) + "      Noise: " + noise_txt + extra


func _on_message(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	_style(l, 18)
	if text.begins_with("MILESTONE"):
		l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
		l.add_theme_font_size_override("font_size", 24)
	messages.add_child(l)
	while messages.get_child_count() > 7:
		messages.get_child(0).free()
	var tw := l.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.5)
	tw.tween_callback(l.queue_free)


# --- panels ----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if panel_kind in ["death", "gameover"]:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		var p = Game.player
		if p != null and p.build_mode != "":
			p.cancel_build()
		elif panel_kind == "settings" or panel_kind == "controls":
			_open("pause")
		elif panel_kind == "":
			_open("pause")
		else:
			_close()
		return
	if panel_kind == "pause":
		return
	var toggles := {"inventory": "inventory", "tribe": "tribe", "milestones": "milestones", "map": "map", "help": "help"}
	for action in toggles:
		if event.is_action_pressed(action):
			if panel_kind == toggles[action]:
				_close()
			else:
				_open(toggles[action])
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("fast_time"):
		Game.time_scale = 30.0 if Game.time_scale == 1.0 else 1.0
		_on_message("Time speed x%d (testing)" % int(Game.time_scale))


func _on_tribe_changed() -> void:
	if panel_kind == "tribe":
		_open("tribe")


func _close() -> void:
	panel_kind = ""
	panel.visible = false
	Game.ui_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _clear() -> void:
	for c in panel_box.get_children():
		c.queue_free()


func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	panel_box.add_child(l)


func _text(t: String, size := 18, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	panel_box.add_child(l)
	return l


func _button(t: String, cb: Callable, enabled := true, parent: Node = null) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = not enabled
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	(parent if parent != null else panel_box).add_child(b)
	return b


func _open(kind: String) -> void:
	panel_kind = kind
	panel.visible = true
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_clear()
	match kind:
		"inventory": _fill_inventory()
		"tribe": _fill_tribe()
		"milestones": _fill_milestones()
		"map": _fill_map()
		"help": _fill_help()
		"death": _fill_death()
		"gameover": _fill_gameover()
		"pause": _fill_pause()
		"settings": _fill_settings()
		"controls": _fill_help(true)


func _fill_inventory() -> void:
	var p = Game.player
	_title("Inventory & crafting   (Tab to close)")
	var items: Array = []
	for k in p.inventory:
		if p.inventory[k] > 0:
			items.append("%s: %d" % [Recipes.ITEM_NAMES.get(k, k), p.inventory[k]])
	_text("Carrying: " + (", ".join(items) if not items.is_empty() else "nothing"))
	var near: bool = p.near_stockpile()
	if near:
		var st: Array = []
		for k in Game.camp_storage:
			if Game.camp_storage[k] > 0:
				st.append("%s: %d" % [Recipes.ITEM_NAMES.get(k, k), Game.camp_storage[k]])
		_text("Camp storage (usable here): " + (", ".join(st) if not st.is_empty() else "empty"), 16, Color(0.7, 0.9, 0.7))
	_text("F eats the best food you carry (skewer > cooked meat > berries > raw meat).", 16, Color(0.8, 0.8, 0.8))
	var use := HBoxContainer.new()
	panel_box.add_child(use)
	_button("Eat (F)", func():
		p.eat_best()
		_open("inventory"), true, use)
	_button("Drink waterskin (Q)", func():
		p.drink_waterskin()
		_open("inventory"), p.inventory.get("waterskin", 0) > 0 and p.water > 0, use)
	_button("Bandage (B)", func():
		p.use_bandage()
		_open("inventory"), p.inventory.get("bandage", 0) > 0, use)
	_title("Craft")
	for id in Recipes.RECIPES:
		var r: Dictionary = Recipes.RECIPES[id]
		var ok: bool = Recipes.can_afford(id, p.inventory, near) and (not r.get("needs_fire", false) or Game.fire_near(p.global_position, 4.0))
		var row := HBoxContainer.new()
		panel_box.add_child(row)
		var b := _button("%s  (%s)" % [r.name, Recipes.cost_text(id)], func(): _craft(id), ok, row)
		b.custom_minimum_size = Vector2(380, 0)
		var d := Label.new()
		d.text = r.desc
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.add_theme_font_size_override("font_size", 14)
		row.add_child(d)


func _craft(id: String) -> void:
	var r: Dictionary = Recipes.RECIPES[id]
	if r.type == "structure":
		_close()
	Game.player.craft(id)
	if panel_kind == "inventory":
		_open("inventory")


func _fill_tribe() -> void:
	_title("Tribe   (J to close)")
	if Game.tribe.is_empty():
		_text("No one has joined you yet. Find strangers in the valley and press E to recruit them (costs 2 food).")
		return
	_text("Jobs: Follow you, Gather materials, Hunt small dinosaurs, Guard camp, Build camp, Stay put. Gather/Hunt/Guard/Build need a camp (build a fire, shelter or stockpile).", 15, Color(0.8, 0.8, 0.8))
	for m in Game.tribe:
		if not is_instance_valid(m):
			continue
		var row := HBoxContainer.new()
		panel_box.add_child(row)
		var l := Label.new()
		l.text = "%s   health %d   hunger %d   fear %d%%" % [m.display_name, m.health, m.hunger, int(m.fear * 100.0)]
		l.custom_minimum_size = Vector2(380, 0)
		l.add_theme_font_size_override("font_size", 17)
		row.add_child(l)
		var ob := OptionButton.new()
		for j in HumanNPC.JOBS:
			ob.add_item(j)
		ob.selected = HumanNPC.JOBS.find(m.job)
		ob.item_selected.connect(func(i): m.set_job(HumanNPC.JOBS[i]))
		row.add_child(ob)


func _fill_milestones() -> void:
	_title("Milestones   (M to close)")
	for ms in Game.MILESTONES:
		var done: bool = Game.milestones.has(ms[0])
		_text(("[X] " if done else "[  ] ") + ms[1] + " - " + ms[2], 18, Color(0.6, 1.0, 0.6) if done else Color.WHITE)


func _fill_map() -> void:
	_title("Valley map   (N to close)")
	panel_box.add_child(VALLEY_MAP.new())
	_text("The map shows the valley as it is now. Landmarks appear after you find them.", 15, Color(0.8, 0.8, 0.8))


func _fill_help(from_pause := false) -> void:
	_title("Controls" + ("" if from_pause else "   (H to close)"))
	_text(HudText.CONTROLS, 16)
	if from_pause:
		_button("Back", func(): _open("pause"))


func _fill_pause() -> void:
	get_tree().paused = true
	_title("Paused")
	_text("Day %d - you are %s" % [Game.day, Game.player_name], 18, Color(0.8, 0.8, 0.8))
	_button("Resume", _close)
	_button("Save game", func():
		if SaveGame.save():
			_on_message("Game saved.")
			_open("pause")
		else:
			_on_message("Couldn't save right now."))
	var load_b := _button("Load last save  (%s)" % SaveGame.save_info() if SaveGame.has_save() else "Load last save", func(): SaveGame.load_game(), SaveGame.has_save())
	load_b.tooltip_text = "Anything since your last save will be lost."
	_button("Settings", func(): _open("settings"))
	_button("Controls", func(): _open("controls"))
	_button("Quit to main menu", _quit_to_menu)
	_button("Quit to desktop", func(): get_tree().quit())
	_text("Unsaved progress is lost when you quit. The game autosaves every 5 minutes.", 14, Color(0.7, 0.7, 0.7))


func _fill_settings() -> void:
	var sp := SettingsPanel.new()
	sp.back.connect(func(): _open("pause"))
	panel_box.add_child(sp)


func _quit_to_menu() -> void:
	get_tree().paused = false
	Game.ui_open = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _fill_death() -> void:
	_title("You died.")
	_text("Your tribe lives on. Continue as:")
	for m in Game.tribe:
		if is_instance_valid(m) and m.alive:
			_button("%s  (%s, health %d)" % [m.display_name, m.job, m.health], func(): _continue_as(m))
	if SaveGame.has_save():
		_text("...or go back in time:", 16, Color(0.75, 0.75, 0.75))
		_button("Load last save  (%s)" % SaveGame.save_info(), func(): SaveGame.load_game())


func _continue_as(m: Node) -> void:
	panel_kind = ""
	panel.visible = false
	Game.ui_open = false
	Game.become_member(m)


func _fill_gameover() -> void:
	_title("GAME OVER")
	_text("You died, and no one is left to carry on. The valley belongs to the dinosaurs.")
	_text("You survived until day %d." % Game.day)
	if SaveGame.has_save():
		_button("Load last save  (%s)" % SaveGame.save_info(), func(): SaveGame.load_game())
	_button("Start again", func():
		get_tree().paused = false
		Game.reset()
		get_tree().reload_current_scene())
	_button("Quit to main menu", _quit_to_menu)
