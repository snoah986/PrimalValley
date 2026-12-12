class_name SpeciesValidator
extends RefCounted
## Checks that one animal data file is complete and sane. Used by data/animals/ tests.

const DIR := "res://data/animals/"


static func validate(sp: AnimalSpecies) -> Array[String]:
	var errors: Array[String] = []
	if sp == null:
		errors.append("resource is null")
		return errors
	if sp.id.strip_edges() == "":
		errors.append("id is empty")
	if sp.display_name.strip_edges() == "":
		errors.append("display_name is empty")
	if not sp.category in ["predator", "herbivore", "omnivore", "scavenger", "piscivore"]:
		errors.append("category is not a known value: %s" % sp.category)
	if not sp.locomotion in ["biped", "quadruped", "flyer", "swimmer_amphibious"]:
		errors.append("locomotion is not a known value: %s" % sp.locomotion)
	if sp.adult_length <= 0.0:
		errors.append("adult_length must be > 0")
	if sp.adult_height <= 0.0:
		errors.append("adult_height must be > 0")
	if sp.adult_mass_kg <= 0.0:
		errors.append("adult_mass_kg must be > 0")
	if sp.hatch_mass_kg <= 0.0 or sp.hatch_mass_kg >= sp.adult_mass_kg:
		errors.append("hatch_mass_kg must be > 0 and smaller than adult mass")
	if sp.stage_length_frac.size() != 4:
		errors.append("stage_length_frac needs 4 values")
	else:
		var last := 0.0
		for v in sp.stage_length_frac:
			if v <= last:
				errors.append("stage_length_frac must increase")
				break
			last = v
	if sp.walk_speed <= 0.0:
		errors.append("walk_speed must be > 0")
	if sp.run_speed <= 0.0:
		errors.append("run_speed must be > 0")
	if sp.run_speed < sp.walk_speed:
		errors.append("run_speed must be at least walk_speed")
	if sp.sprint_speed < sp.run_speed:
		errors.append("sprint_speed must be at least run_speed")
	if sp.sight_range <= 0.0 or sp.hearing_range <= 0.0 or sp.smell_range < 0.0:
		errors.append("sense ranges must be positive")
	if sp.sight_fov_deg <= 0.0 or sp.sight_fov_deg > 360.0:
		errors.append("sight_fov_deg must be 0..360")
	if sp.stomach_kg <= 0.0:
		errors.append("stomach_kg must be > 0")
	if sp.bite_kg_per_s <= 0.0:
		errors.append("bite_kg_per_s must be > 0")
	if sp.eats.is_empty():
		errors.append("eats is empty")
	if sp.group_min < 1 or sp.group_max < sp.group_min:
		errors.append("group sizes are not sane")
	if sp.growth_minutes_to_adult <= 0.0:
		errors.append("growth_minutes_to_adult must be > 0")
	if sp.terror_rating < 0.0 or sp.terror_rating > 1.0:
		errors.append("terror_rating must be 0..1")
	if sp.anim_idle == "":
		errors.append("anim_idle is required")
	if sp.model_path != "":
		if not ResourceLoader.exists(sp.model_path):
			errors.append("model_path does not exist: %s" % sp.model_path)
		else:
			var names := _animation_names(sp.model_path)
			for field in ["anim_idle", "anim_walk", "anim_trot", "anim_run", "anim_sprint",
					"anim_attack_light", "anim_attack_heavy", "anim_special1", "anim_special2",
					"anim_eat", "anim_drink", "anim_call", "anim_rest", "anim_sleep",
					"anim_hurt", "anim_death", "anim_swim", "anim_fly_glide", "anim_fly_flap"]:
				var an: String = sp.get(field)
				if an != "" and not names.has(an):
					errors.append("%s names a missing animation: %s" % [field, an])
	return errors


static func _animation_names(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var scene: PackedScene = load(path)
	if scene == null:
		return out
	var inst := scene.instantiate()
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		for an in (ap as AnimationPlayer).get_animation_list():
			out.append(an)
	inst.free()
	return out


static func validate_dir() -> Dictionary:
	var report := {"ok": [], "bad": []}
	var dir := DirAccess.open(DIR)
	if dir == null:
		report.bad.append("cannot open " + DIR)
		return report
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var sp: Resource = load(DIR + file)
		if sp == null or not sp is AnimalSpecies:
			report.bad.append("%s is not an AnimalSpecies" % file)
			continue
		var errors := validate(sp)
		if errors.is_empty():
			report.ok.append(file)
		else:
			report.bad.append("%s: %s" % [file, ", ".join(errors)])
	return report
