extends RefCounted
## Every animal data file must pass the validator. A deliberately broken copy must fail.


func run(t: TestCtx) -> void:
	await Engine.get_main_loop().process_frame
	var report := SpeciesValidator.validate_dir()
	for bad in report.bad:
		t.check(false, "species file invalid: %s" % bad)
	t.check(report.ok.size() >= 1, "at least one animal data file passes (%d)" % report.ok.size())
	var sp: AnimalSpecies = load("res://data/animals/deinonychus.tres")
	t.check(sp != null, "deinonychus data loads")
	if sp == null:
		return
	t.eq(sp.id, "deinonychus", "id is deinonychus")
	t.near(sp.adult_mass_kg, 75.0, 0.01, "adult mass is 75 kg")
	t.near(sp.run_speed, 8.0, 0.01, "run speed is 8 m/s")
	t.check(sp.anim_idle != "", "has an idle animation name")
	t.near(sp.mass_at(0.0), sp.hatch_mass_kg, 0.01, "mass at birth is hatch mass")
	t.near(sp.mass_at(1.0), sp.adult_mass_kg, 0.01, "mass at adult is adult mass")
	t.eq(sp.stage_name(0.05), "hatchling", "stage name at 5%")
	t.eq(sp.stage_name(1.0), "adult", "stage name at 100%")
	var broken: AnimalSpecies = sp.duplicate()
	broken.adult_mass_kg = -5.0
	broken.anim_idle = ""
	var errors := SpeciesValidator.validate(broken)
	t.check(errors.size() >= 2, "a broken copy is rejected (%d errors)" % errors.size())
