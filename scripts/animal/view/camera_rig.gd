class_name AnimalCameraRig
extends Node3D
## Third-person camera on a spring arm, scaled to the animal's size. V switches to
## first-person "eyes". The camera never goes under the ground.

var target: Agent
var yaw := 0.0
var pitch := -0.18
var distance := 6.0
var first_person := false
var sensitivity := 0.0024
var spring: SpringArm3D
var cam: Camera3D
var _hide_view := false


func _ready() -> void:
	spring = SpringArm3D.new()
	spring.spring_length = distance
	spring.collision_mask = Game.L_WORLD
	spring.margin = 0.3
	add_child(spring)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.near = 0.05
	cam.current = true
	spring.add_child(cam)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Game.ui_open:
		yaw -= event.relative.x * sensitivity
		pitch = clampf(pitch - event.relative.y * sensitivity, -1.25, 0.9)
	elif event is InputEventMouseButton and event.pressed and not Game.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("al_camera"):
		first_person = not first_person


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or target.body == null:
		return
	var hip := target.body.hip_height
	rotation = Vector3(0, yaw, 0)
	var want := target.body.pos + Vector3.UP * maxf(hip * 1.15, 0.4)
	global_position = global_position.lerp(want, 1.0 - exp(-12.0 * delta))
	spring.rotation.x = pitch
	spring.position = Vector3(0.35 * (0.0 if first_person else 1.0), 0.0, 0.0)
	distance = 2.6 + target.body.length * 0.85
	var want_len := 0.05 if first_person else distance
	spring.spring_length = lerpf(spring.spring_length, want_len, 1.0 - exp(-10.0 * delta))
	if target.view != null and is_instance_valid(target.view):
		target.view.visible = not first_person
	# Never let the camera sink into the ground.
	var t: ValleyTerrain = Game.terrain
	if t != null:
		var floor_y := t.get_height(cam.global_position.x, cam.global_position.z) + 0.4
		if cam.global_position.y < floor_y:
			cam.global_position.y = floor_y


## Turns the input vector (x right, y back) into a world direction using the camera yaw.
func relative_dir(v: Vector2) -> Vector2:
	if v.length() < 0.01:
		return Vector2.ZERO
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var dir := right * v.x - fwd * v.y
	return dir.limit_length(1.0)


func toggle_first_person() -> void:
	first_person = not first_person


func eye_position() -> Vector3:
	return cam.global_position
