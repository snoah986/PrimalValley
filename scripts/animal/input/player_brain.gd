class_name PlayerBrain
extends Brain
## Reads the keyboard, mouse and controller and turns them into a Command.
## This is the only brain that is allowed to read Input.

var camera: AnimalCameraRig
var target_uid := 0
var camera_relative := true


func think(agent: Agent, _dt: float) -> Command:
	var c := Command.new()
	c.gait = Command.Gait.STILL
	if Game.ui_open:
		return c
	var iv := Input.get_vector("al_left", "al_right", "al_forward", "al_back")
	if iv.length() > 0.9:
		iv = iv.normalized()
	if camera != null and camera_relative:
		c.move = camera.relative_dir(iv)
	else:
		c.move = iv
	var moving := iv.length() > 0.1
	if moving:
		c.gait = Command.Gait.WALK
		if iv.length() > 0.85:
			c.gait = Command.Gait.RUN
		if agent.needs.stamina < 0.15:
			c.gait = Command.Gait.TROT
	if Input.is_action_pressed("al_crouch"):
		c.gait = Command.Gait.SNEAK
		c.stance = Command.Stance.LOW
	elif Input.is_action_pressed("al_sprint") and moving and agent.needs.stamina > 0.08:
		c.gait = Command.Gait.SPRINT
	if Input.is_action_pressed("al_rest"):
		c.rest = true
		c.gait = Command.Gait.STILL
	c.sense_mode = Input.is_action_pressed("al_sense")
	c.jump = Input.is_action_just_pressed("al_jump")
	if Input.is_action_just_pressed("al_light"):
		c.action = Command.Act.LIGHT
	elif Input.is_action_just_pressed("al_heavy"):
		c.action = Command.Act.HEAVY
	elif Input.is_action_just_pressed("al_special1"):
		c.action = Command.Act.SPECIAL1
	elif Input.is_action_just_pressed("al_special2"):
		c.action = Command.Act.SPECIAL2
	elif Input.is_action_just_pressed("al_dodge"):
		c.action = Command.Act.DODGE
	elif Input.is_action_just_pressed("al_interact"):
		c.action = Command.Act.INTERACT
	c.action_held = Input.is_action_pressed("al_heavy")
	if Input.is_action_just_pressed("al_call_friendly"):
		c.call_type = Command.Call.FRIENDLY
	elif Input.is_action_just_pressed("al_call_threat"):
		c.call_type = Command.Call.THREAT
	elif Input.is_action_just_pressed("al_call_alarm"):
		c.call_type = Command.Call.DISTRESS
	elif Input.is_action_just_pressed("al_call_mating"):
		c.call_type = Command.Call.MATING
	c.target_uid = target_uid
	return c
