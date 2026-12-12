class_name AIDebug
extends CanvasLayer
## F9 shows what the AI is deciding, for the animal nearest the player. It costs
## nothing while it is off. `--ai-log` writes the same lines to user://ai_log.txt.

var _label: RichTextLabel
var _on := false
var _timer := 0.0
var _log: FileAccess
var _log_timer := 0.0
var _last_log_uid := 0


func _ready() -> void:
	layer = 90
	_label = RichTextLabel.new()
	_label.position = Vector2(12, 300)
	_label.size = Vector2(430, 330)
	_label.bbcode_enabled = false
	_label.scroll_active = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("normal_font_size", 13)
	_label.add_theme_color_override("default_color", Color(0.85, 1.0, 0.8))
	_label.visible = false
	add_child(_label)
	var args := OS.get_cmdline_user_args()
	for extra in OS.get_cmdline_args():
		if not args.has(extra):
			args.append(extra)
	if args.has("--ai-log"):
		_log = FileAccess.open("user://ai_log.txt", FileAccess.WRITE)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_F9:
		_on = not _on
		_label.visible = _on
		if _on:
			_refresh()


func _process(delta: float) -> void:
	if not _on and _log == null:
		return
	_timer -= delta
	_log_timer -= delta
	if _timer <= 0.0:
		_timer = 0.25
		var line := _refresh()
		if _log != null and _log_timer <= 0.0:
			_log_timer = 1.0
			_log.store_line(line)
			_log.flush()


## Writes one line about the nearest thinking animal and returns it.
func _refresh() -> String:
	if not Sim.running:
		return "AI debug: the simulation is not running."
	var p := Sim.player_agent()
	var from: Vector3 = p.body.pos if p != null else Vector3.ZERO
	var best: Agent = null
	var best_d := 120.0
	for a in Sim.nearby(from, 120.0):
		if a.brain_type == "player" or not a.alive:
			continue
		var d: float = a.body.pos.distance_to(from)
		if d < best_d:
			best_d = d
			best = a
	if best == null:
		_label.text = "AI debug: no animal within 120 m."
		return _label.text
	var brain = best.brain
	var line := "t=%.1f %s uid=%d at %.0fm\n" % [Sim.sim_time, best.species.display_name, best.uid, best_d]
	if brain is AIBrain:
		var b: AIBrain = brain
		line += "action=%s  hunt_target=%d  stalking=%s\n" % [b.action, b.target_uid, str(b.stalking)]
		line += "hunger=%.2f thirst=%.2f stamina=%.2f energy=%.2f health=%.2f\n" % [
			best.needs.hunger, best.needs.thirst, best.needs.stamina, best.needs.energy, best.needs.health]
		line += "believes %d animals, %d place(s)\n" % [b.beliefs.agents.size(), b.beliefs.places.size()]
		var scores := ""
		for k in b._scores:
			scores += "%s=%.2f " % [k, float(b._scores[k])]
		line += "scores: " + scores
	else:
		line += "brain: %s" % (brain.get_class() if brain != null else "none")
	_label.text = line
	return line
