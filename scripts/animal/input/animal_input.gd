class_name AnimalInput
extends RefCounted
## Adds the Animal Life controls (all prefixed al_) to the input map. Called only
## when Animal Life starts, so the human mode's controls stay exactly as they are.

const KEYS := {
	"al_forward": [KEY_W], "al_back": [KEY_S], "al_left": [KEY_A], "al_right": [KEY_D],
	"al_sprint": [KEY_SHIFT], "al_crouch": [KEY_CTRL, KEY_C], "al_jump": [KEY_SPACE],
	"al_special1": [KEY_Q], "al_special2": [KEY_R], "al_dodge": [KEY_ALT],
	"al_interact": [KEY_E], "al_sense": [KEY_F], "al_rest": [KEY_Z],
	"al_camera": [KEY_V], "al_status": [KEY_TAB], "al_map": [KEY_M], "al_hud": [KEY_H],
	"al_call_friendly": [KEY_1], "al_call_threat": [KEY_2], "al_call_alarm": [KEY_3],
	"al_call_mating": [KEY_4],
}

const MOUSE := {
	"al_light": MOUSE_BUTTON_LEFT,
	"al_heavy": MOUSE_BUTTON_RIGHT,
	"al_lock": MOUSE_BUTTON_MIDDLE,
}

## Xbox layout button ids: A 0, B 1, X 2, Y 3, LB 9, RB 10, back 4, start 6, L3 7, R3 8.
const PAD := {
	"al_jump": [0], "al_crouch": [1], "al_sense": [2], "al_interact": [3],
	"al_special1": [10], "al_special2": [9], "al_camera": [8], "al_status": [4],
	"al_sprint": [7], "al_light": [5], "al_heavy": [4],
}

const AXES := {
	"al_forward": [JOY_AXIS_LEFT_Y, -1.0], "al_back": [JOY_AXIS_LEFT_Y, 1.0],
	"al_left": [JOY_AXIS_LEFT_X, -1.0], "al_right": [JOY_AXIS_LEFT_X, 1.0],
	"al_look_x": [JOY_AXIS_RIGHT_X, 1.0], "al_look_y": [JOY_AXIS_RIGHT_Y, 1.0],
}


static func setup() -> void:
	for action in KEYS:
		_add_action(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in MOUSE:
		_add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE[action]
		InputMap.action_add_event(action, mb)
	for action in PAD:
		_add_action(action)
		for b in PAD[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(action, jb)
	for action in AXES:
		_add_action(action)
		var jm := InputEventJoypadMotion.new()
		jm.axis = AXES[action][0]
		jm.axis_value = AXES[action][1]
		InputMap.action_add_event(action, jm)
	# Pause and debug keys are shared with the rest of the game.
	_add_action("al_pause")
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	InputMap.action_add_event("al_pause", esc)


static func _add_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		InputMap.action_set_deadzone(action, 0.22)
