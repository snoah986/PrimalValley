class_name AnimalSpecies
extends Resource
## All the numbers that make one kind of animal behave differently.
## One .tres file per animal lives in data/animals/ (see 01_ARCHITECTURE.md section 7).

@export_group("Identity")
@export var id := ""
@export var display_name := ""
@export var latin_name := ""
@export_multiline var description := ""
@export var category := "predator"        ## predator, herbivore, omnivore, scavenger, piscivore
@export var locomotion := "biped"         ## biped, quadruped, flyer, swimmer_amphibious
@export var playable := true
@export var ai_only := false
@export var unlock_hint := ""
@export var era_note := ""

@export_group("Body")
@export var adult_length := 3.0
@export var adult_height := 0.9            ## hip height in metres
@export var adult_mass_kg := 75.0
@export var hatch_mass_kg := 1.0
@export var stage_length_frac := PackedFloat32Array([0.22, 0.45, 0.75, 1.0])
@export var sexual_dimorphism := 1.0
@export var color_variants: Array[Color] = []
@export var hit_zones: Array[Dictionary] = []
@export var breath_seconds := 40.0
@export var swim_ability := 0.5
@export var climb_ability := 0.3
@export var can_jump := true
@export var jump_height := 2.0
@export var cold_tolerance := 10.0
@export var heat_tolerance := 35.0

@export_group("Movement")
@export var walk_speed := 2.2
@export var trot_speed := 4.5
@export var run_speed := 8.0
@export var sprint_speed := 10.0
@export var sprint_seconds := 10.0
@export var turn_rate_deg := 270.0
@export var accel := 8.0
@export var decel := 18.0
@export var swim_speed := 2.0
@export var swim_sprint := 4.0
@export var flight_min_speed := 0.0
@export var flight_cruise := 0.0
@export var flight_max := 0.0
@export var flight_dive := 0.0
@export var takeoff := "run"              ## run, cliff, water, standing

@export_group("Senses")
@export var sight_range := 70.0
@export var sight_fov_deg := 160.0
@export var night_vision := 0.6
@export var hearing_range := 60.0
@export var smell_range := 90.0
@export var special_sense := "scent_trails"

@export_group("Diet")
@export var eats: Array[String] = ["meat"]
@export var stomach_kg := 6.0
@export var bite_kg_per_s := 1.0
@export var digestion_rate := 0.004
@export var water_need := 0.006
@export var preferred_prey_mass_min := 1.0
@export var preferred_prey_mass_max := 400.0

@export_group("Combat")
@export var attacks: Array[Dictionary] = []
@export var can_grab := false
@export var grab_max_mass_ratio := 2.5
@export var hold_type := ""
@export var armor_global := 0.0
@export var bluff_display := ""

@export_group("Social")
@export var group_type := "pack"          ## solitary, pair, pack, herd, pod, colony, flock
@export var group_min := 3
@export var group_max := 6
@export var territorial := false
@export var nest_type := "scrape"
@export var clutch_min := 3
@export var clutch_max := 5
@export var parental_care := 0.7
@export var live_birth := false
@export var incubation_minutes := 20.0
@export var maturity_stage := 3

@export_group("AI")
@export var trait_boldness := Vector2(0.4, 0.9)
@export var trait_aggression := Vector2(0.5, 0.9)
@export var trait_curiosity := Vector2(0.5, 0.9)
@export var trait_sociability := Vector2(0.6, 1.0)
@export var trait_patience := Vector2(0.3, 0.8)
@export var fear_of: Array[String] = ["tyrannosaurus"]
@export var tags: Array[String] = ["small", "pack_hunter"]

@export_group("Fear and growth")
@export var terror_rating := 0.35
@export var courage_base := 0.4
@export var growth_minutes_to_adult := 120.0

@export_group("Model")
@export var model_path := ""
@export var model_yaw := 180.0
@export var model_scale_fix := 1.0
@export var anim_idle := ""
@export var anim_walk := ""
@export var anim_trot := ""
@export var anim_run := ""
@export var anim_sprint := ""
@export var anim_attack_light := ""
@export var anim_attack_heavy := ""
@export var anim_special1 := ""
@export var anim_special2 := ""
@export var anim_eat := ""
@export var anim_drink := ""
@export var anim_call := ""
@export var anim_rest := ""
@export var anim_sleep := ""
@export var anim_hurt := ""
@export var anim_death := ""
@export var anim_swim := ""
@export var anim_fly_glide := ""
@export var anim_fly_flap := ""

@export_group("Audio")
@export var footstep_set := "step"
@export var vocal_set := "screech"
@export var pitch_by_stage := PackedFloat32Array([1.45, 1.2, 1.08, 1.0])


## Mass at a growth fraction (0..1). Mass grows with the cube of length.
func mass_at(growth_frac: float) -> float:
	var f := clampf(growth_frac, 0.0, 1.15)
	var h := lerpf(hatch_mass_kg / maxf(adult_mass_kg, 0.001), 1.0, f)
	return adult_mass_kg * h


## Length fraction for a growth fraction (0..1), from the four stage values.
func length_at(growth_frac: float) -> float:
	var f := clampf(growth_frac, 0.0, 1.0) * 3.0
	var i := mini(int(f), 2)
	return lerpf(stage_length_frac[i], stage_length_frac[i + 1], f - i)


func stage_name(growth_frac: float) -> String:
	if growth_frac < 0.15:
		return "hatchling"
	if growth_frac < 0.45:
		return "juvenile"
	if growth_frac < 0.85:
		return "sub-adult"
	return "adult"


func gait_speed(gait: int, growth_frac := 1.0) -> float:
	var scale := clampf(length_at(growth_frac), 0.15, 1.1)
	match gait:
		Command.Gait.STILL:
			return 0.0
		Command.Gait.SNEAK:
			return walk_speed * 0.45 * scale
		Command.Gait.WALK:
			return walk_speed * scale
		Command.Gait.TROT:
			return trot_speed * scale
		Command.Gait.RUN:
			return run_speed * scale
		Command.Gait.SPRINT:
			return sprint_speed * scale
	return walk_speed * scale
