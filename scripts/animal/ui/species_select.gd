extends Control
## Animal Life start screen: pick an animal. Only Deinonychus is playable tonight;
## the rest are shown greyed out. Continue appears when there is an Animal Save.

const START_SCENE := "res://scenes/animal/animal_life.tscn"
const HUMAN_SCENE := "res://scenes/main.tscn"

const CARDS := [
	["Deinonychus", "Pack hunter. Fast, fragile, clever.", "Medium", true],
	["Tyrannosaurus", "Apex predator. The king of the valley.", "Medium", false],
	["Triceratops", "Armoured herbivore that charges.", "Easy", false],
	["Stegosaurus", "Tail spikes. Do not stand behind it.", "Easy", false],
	["Pachycephalosaurus", "Agile head-butter.", "Medium", false],
	["Ankylosaurus", "A walking fortress.", "Easy", false],
	["Brachiosaurus", "A living landscape. Very hard to raise.", "Very hard", false],
	["Parasaurolophus", "The voice of the herd.", "Easy", false],
	["Compsognathus", "Small, fast, everywhere.", "Hard", false],
	["Deinosuchus", "The river's mouth.", "Medium", false],
	["Pteranodon", "Fisher of the cliffs.", "Hard", false],
	["Quetzalcoatlus", "Death from above.", "Hard", false],
	["Sabre-cat", "The mountain ghost.", "Hard", false],
]

var _grid: GridContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	var title := Label.new()
	title.text = "ANIMAL LIFE"
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := Label.new()
	sub.text = "Hatch into a living valley. Survive, grow, and keep your bloodline going."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.72, 0.75, 0.7))
	col.add_child(sub)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_grid)
	_fill_cards()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	# One shared world: play the human survivor, or play an animal.
	var human := Button.new()
	human.name = "HumanStartButton"
	human.text = "Continue human survivor (%s)" % SaveGame.save_info() if SaveGame.has_save() else "Start as human survivor"
	human.custom_minimum_size = Vector2(300, 50)
	human.add_theme_font_size_override("font_size", 18)
	human.pressed.connect(_start_human)
	row.add_child(human)
	if AnimalSave.has_slot(0):
		var cont := Button.new()
		cont.text = "Continue (autosave)"
		cont.custom_minimum_size = Vector2(220, 50)
		cont.pressed.connect(_continue)
		row.add_child(cont)
	var start := Button.new()
	start.name = "StartButton"
	start.text = "Start as Deinonychus"
	start.custom_minimum_size = Vector2(300, 50)
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_start)
	row.add_child(start)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 50)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	row.add_child(back)


func _fill_cards() -> void:
	for card in CARDS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(250, 92)
		b.disabled = not bool(card[3])
		b.text = "%s\n%s\nDifficulty: %s%s" % [card[0], card[1], card[2], "" if card[3] else "\n(coming soon)"]
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(_start)
		_grid.add_child(b)


func _start() -> void:
	AnimalSave.pending_load = {}
	get_tree().change_scene_to_file(START_SCENE)


## The human survivor is the existing human game, unchanged, in the same world.
func _start_human() -> void:
	AnimalSave.pending_load = {}
	if SaveGame.has_save():
		SaveGame.load_game()
	else:
		Game.pending_load = null
		get_tree().change_scene_to_file(HUMAN_SCENE)


func _continue() -> void:
	var data := AnimalSave.load_data(0)
	if data.is_empty():
		return
	AnimalSave.pending_load = data
	get_tree().change_scene_to_file(START_SCENE)


static func start_scene() -> String:
	return START_SCENE


static func human_scene() -> String:
	return HUMAN_SCENE
