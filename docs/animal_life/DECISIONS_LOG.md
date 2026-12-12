# Animal Life: decisions log

## Decision 1, amended by the owner (2026-12-12)
The guide's decision 1 said Animal Life sits beside the human game as a separate mode. The owner changed it: **one game, one shared prehistoric world**, and human survival is one of the ways to play inside Animal Life.

What I did to respect it:
* The main menu now has **one entrance, "Animal Life"** (plus Continue when a human save exists). New game and the old separate Animal Life entry are gone.
* The start screen offers **"Start as human survivor" / "Continue human survivor"** next to the animal cards. The human choice opens the existing `scenes/main.tscn` unchanged: same controls, same HUD, same menus, same `user://save.json` version 1.
* The animal world reads the human save (read-only) for **tribe size, camp position and day** through `SharedWorld`. It spawns that many people and a campfire at that camp. Without a save, a small default tribe lives at the river camp.
* Animal Life saves and the human save stay separate files. The human save format is untouched.

Still partial, and why:
* Killing a tribesman in Animal Life does **not** write back to `user://save.json` yet. The tribe persists in the Animal Life save, but the human side will not miss that person. Writing across the two saves needs a shared tribe record and is Phase 15 work (humans in the shared world). Until then the shared world is one map, one camp and the same starting people, not one changing roster.
* The tribe in Animal Life has no behaviour beyond wandering. Speech, work, fire use and hunting come in Phase 15.
* The human side still uses `HumanNPC`/`Dino`; the plan is to move it onto `Agent` + `AIBrain` without changing how it plays, one step at a time in Phase 15.
* The owner's clarification does not change the order of the other phases, so P5.1 was built first, then this merge was folded in before the rest of Phase 5.

Where the guide was silent, I chose the simplest, cheapest and easiest-to-change option.
Where the guide was not silent but the world did not match, the reason is written down here.

## Engine
* **The installed Godot is 4.7.2, not 4.5.1.** The guide asks for 4.5.x. The project already opens in 4.7.2, and 4.5 GDScript runs on 4.7 unchanged. I used the installed engine and did not download a second one. If the owner wants 4.5.1 exactly, install it and run the same test command.

## Simulation
* **`Sim` is a new autoload in `project.godot`.** The guide names it. It does nothing while `Sim.running` is false, so the human mode pays no cost. This is the only change to `project.godot` besides the guide files.
* **The simulation ticks at 20 Hz, driven from `_physics_process` with an accumulator.** `Game.time_scale` multiplies the accumulator and each frame runs at most 8 ticks, as the guide allows (testing speed is approximate beyond that).
* **One global grid, 32 m cells, integer keys.** No physics bodies in the simulation.
* **`Agent` is a `Node3D`.** The guide says `Node3D`; the body and needs are plain objects inside it, so the simulation never needs the scene tree (tests create agents outside it).
* **Model loading is shared.** `ModelLoader` was extracted from `Creature`; `Creature.model_info` now just calls it. The human mode's behaviour is unchanged and its regression test passes.

## The playable slice
* **The player starts as a sub-adult (growth 0.75), not a hatchling.** Growth stages arrive in Phase 7. A hatchling would move at a fraction of its speed with no growth loop to make it worthwhile yet.
* **The game uses the existing 768 m valley until Phase 9.** The guide's `ValleyWorldAdapter` is exactly for this.
* **The Animal Life scene reuses the human world's terrain, foliage, landmarks, weather, day/night, sky and graphics preset.** They only read `Game.player` optionally and guard against null, which was checked. This keeps Phase 2 small and consistent.
* **The player's animal is not `Game.player`.** Setting it would make the human save code try to save an Agent. `Game.player` stays null in Animal Life.
* **The camera reads mouse input directly; the brain reads movement and action input.** The guide allows the presentation layer to own the camera. `PlayerBrain` is the only brain that reads Input.
* **Jump and dodge are Commands but the body does not yet leave the ground.** That motion belongs with combat (Phase 4) where the dodge and knockdown rules live. Logged as PARTIAL in PROGRESS.
* **Two carcasses spawn near the start.** Without hunting AI the player would starve while learning the controls. Remove them when Phase 5 hunting lands.

## Data and saving
* **Every number is in `data/animals/*.tres`.** `AnimalSpecies` holds all the groups from the guide; fields that are only needed later (flight, calls) exist with safe defaults so the validator and save format do not change later.
* **Animal Life saves are `user://animal_save_<slot>.json`, slot 0 is the autosave slot used by the pause menu.** The human `user://save.json` format is untouched.
* **`AnimalSave.pending_load` is a static dictionary** set by species select before the scene opens. It avoids adding another autoload for one value.

## Tests
* **The menu-flow test swaps `SceneTree.current_scene` to a dummy node**, presses the real buttons, and checks the real scene changes. It then frees the new scene and restores the test runner. Without the dummy, changing scenes would delete the test runner before it wrote its results.
* **The human-mode test saves and restores a copy of `user://save.json`.** It must never destroy the owner's real save.
* **The Animal Life scene test runs "60 s" of simulation by setting `Game.time_scale = 30` for 120 frames**, because 8 ticks per frame is the documented testing behaviour. This is 48 s of simulated time, and the test asserts more than 45 s.
* **The perf probe measures CPU only.** GPU is not measurable headless; draw calls and triangle budgets are managed by design limits and counted in Phase 9/18.

## Known gaps
* The HUD has never been seen on screen; only headless checks.
* The perf probe prints `agents=0` for Animal Life because it looks at `Game.creatures`; the simulation's animals live in `Sim.agents`. Fix the probe in Phase 5 when agent counts matter.
* Training data shows `trex.glb` has only a run animation. The walk-gait warping fix is planned for P13.1.
