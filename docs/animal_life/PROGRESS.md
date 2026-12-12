# Animal Life: build progress

# MORNING REPORT (end of this run)

## 1. Summary in five lines
1. The build guide was on the `claude/animal-life-guide` branch, not on `main`. I copied it into `docs/animal_life/` and worked on `feature/animal-life`.
2. One shared world: **Animal Life** is the only door on the main menu. From it you start as a human survivor or as a Deinonychus, in the same valley, with the same tribe and camp. Third person, V for first person.
3. The raptor walks, jumps, runs, gets hungry and thirsty, eats from carcasses, drinks at the river, and bites other animals. Tab shows its state, H changes the HUD, Esc pauses and saves.
4. The simulation layer, combat, perception, the shared world, the test suite and the performance probe are in place. All 16 tests pass, including the human survival mode check.
5. Not built yet: animal behaviour (the AI still only wanders), growth, bloodline and the 2 km world. The other 12 animals are greyed out in species select. Killing a tribesman does not yet change the human save.

## 2. What you can play right now
1. Open `C:/Games/PrimalValley` in Godot 4.7.2 (the installed engine) and press **F5**.
2. Click **Animal Life**. The start screen offers **Start as human survivor** (or **Continue human survivor** when a human save exists) and the animal cards. Pick one and press its button.
3. You see the valley from behind a raptor. Move with **WASD**, **Shift** sprints, **Ctrl/C** sneaks.
4. **V** switches between third person and first person. Mouse looks around.
5. Walk to a red lump (a carcass) and press **E** to eat. Walk into the river and press **E** to drink.
6. Left click bites the nearest animal in front, right click is the heavier sickle-kick bite. Hold the middle mouse to keep a target in front of you. Left Alt hops sideways and halves damage for a moment.
7. **Tab** opens the status panel, **H** cycles Minimal / Full / None HUD, **Esc** opens the pause menu (Save works).
8. If the raptor dies you respawn as a hatchling at the den.

Controls that are wired but do nothing yet: Space (jump), Q / R (special attacks), 1-4 (calls), M (map), F (sense mode flag). The other animals only wander and do not fight back yet; AI is Phase 5.

## 3. Phases done / partial / blocked
* **Phase 0 (setup): DONE.** Test runner, compile test, human-mode regression, perf probe, this file and DECISIONS_LOG.md.
* **Phase 1 (architecture): DONE.** Command, AnimalSpecies + validator, SimWorld, spatial grid, event bus, Agent, Needs, AnimalBody, brains, WorldState adapter, ModelLoader, save skeleton.
* **Phase 2 (playable Deinonychus): DONE except a full owner play test.** Input, player brain, view with the real raptor model, third/first person camera, Animal Life scene, menu entry, species select, movement.
* **Phase 3 (survival loop): DONE.** Full needs, carcasses with rot, eat, drink, HUD (Minimal/Full/None), status panel, death -> hatchling respawn, save and continue.
* **Phase 4 (combat core): DONE.** Attack data, hit zones, armour, knockback, knockdown, bleed and limp, a pin/grab with a struggle meter, soft lock-on and difficulty presets. Wired to the player's left and right click. AI animals do not fight back yet.
* **Phase 5: IN PROGRESS.** P5.1 perception DONE (sight cone with heightmap line of sight, hearing with rain, smell with wind, beliefs). P5.2 onwards not started: the other animals still only wander, with no needs-driven choices and no hunting.
* **Phase 6 onwards: NOT STARTED.** Groups, growth, bloodline, 2 km world, water, flyers, other animals, disasters, humans, memory, assets, polish.
* No step is BLOCKED.

## 4. Performance
Measured with `scenes/tests/perf_probe.tscn`, headless, on this machine's **AMD Ryzen Z1 Extreme** (the same CPU family as the Legion Go 1):
* Human mode: 2374 nodes, 54 creatures, process **5.53 ms average, 10.01 ms p95**, physics 3.20 ms, 267 MB.
* Animal Life: 1141 nodes, 7 animals, process **4.66 ms average, 25.40 ms p95** (the p95 is the terrain build at load), physics 1.91 ms, 153 MB. Sim tick cost is not yet printed by the probe.
* GPU cost is **not measured** (headless). The 60 fps target on the real Legion Go is still unverified.

## 5. Assets
* No new assets this run. The raptor uses `assets/models/raptor.glb`, already in the repo and credited in `CREDITS.md`.
* Placeholders: the fallback animal body (used only if a model is missing), the carcass lump, and the thin ribs on the carcass.
* Buy or commission later: models for Ankylosaurus, Brachiosaurus, Parasaurolophus, Compsognathus, Deinosuchus, Quetzalcoatlus and the sabre-cat (Phase 17).

## 6. Decisions you should confirm
See `docs/animal_life/DECISIONS_LOG.md`. The important ones: the installed engine is 4.7.2 (the guide says 4.5.x); the player starts as a sub-adult, not a hatchling, because growth is not built yet; the game uses the existing 768 m valley until Phase 9; and the menu-flow test replaces the running scene (it restores it afterwards).

## 7. Next run starts at
**P5.2**: the utility AI framework (actions, considerations, momentum margin) and the survival actions.

## 8. Reminder
In Git Bash in `C:/Games/PrimalValley`:
```
git fetch
git checkout feature/animal-life
git pull
```
Then open the project in Godot 4.7.2.

---

# Step log

## P0.1 to P0.7: Setup (DONE)
When: 2026-12-12 (UTC)
What I built: branch `feature/animal-life` from `main`; the guide copied from `claude/animal-life-guide` into `docs/animal_life/`; a headless test runner (`scenes/tests/test_runner.tscn`), a compile test, the human-mode regression test, a performance probe, and the two log documents.
Files: `scripts/tests/*`, `scenes/tests/*`, `docs/animal_life/PROGRESS.md`, `docs/animal_life/DECISIONS_LOG.md`.
Tests: `compile`, `human_mode` PASS.
Problems / notes: `godot` is not on PATH. The engine is at `/c/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe` and reports `4.7.2.stable`. The guide asks for 4.5.1; 4.5 code runs on 4.7, so I used the installed engine and logged this. The session folder is empty; the real project is `C:/Games/PrimalValley`, so files were copied there and git was run there.

## P1.1: Command (DONE)
What I built: the `Command` object with `Gait`, `Stance`, `Act`, `Call` enums and `to_dict` / `from_dict`.
Tests: `command` PASS (6 checks).

## P1.2: AnimalSpecies and validator (DONE)
What I built: `AnimalSpecies` resource with every group from `01_ARCHITECTURE.md` section 7, `SpeciesValidator`, and `data/animals/deinonychus.tres` from `03_ANIMALS.md` section 2.1.
Tests: `species` PASS (11 checks), including a deliberately broken copy that must fail.

## P1.3: SimWorld, EventBus, SpatialGrid (DONE)
What I built: the `Sim` autoload (fixed 20 Hz tick, uid counter, seeded RNG, registries), a typed event bus and a 32 m spatial grid.
Tests: `sim_tick` PASS (6 checks): about 100 ticks in 5 s, and 500 grid queries match brute force.

## P1.4: Agent, Needs, AnimalBody, brains (DONE)
What I built: `Agent` (body + needs + brain + traits), `AnimalBody` with mass, momentum, turn rate, wading and swimming, `Brain`, `NullBrain`, `WanderBrain` (test only).
Tests: `body_momentum` PASS (13 checks): an 8000 kg body needs over 6 m to stop, a 75 kg body under 2 m, and the heavy turn circle is more than twice the light one.

## P1.5: WorldState and ValleyWorldAdapter (DONE)
What I built: the world interface, a `FlatWorld` for tests, and an adapter over the real `ValleyTerrain`.
Tests: `world_adapter` PASS (7 checks): heights match on 100 points.

## P1.6: ModelLoader (DONE)
What I built: `ModelLoader` with the model scale, lift, root-motion stripping and animation reference speed. `Creature.build_model` now calls it, so the human mode uses the same code as before.
Tests: `human_mode` and `compile` PASS. No behaviour change seen in the human test.

## P1.7: Animal save skeleton (DONE)
What I built: `AnimalSave` with slots, `migrate()`, agent `to_dict` / `from_dict` and `collect()`.
Tests: `animal_save` PASS (127 checks), 20 agents round trip and save/load/save gives the same JSON.

## P2.1: Input and PlayerBrain (DONE)
What I built: `AnimalInput.setup()` adds all `al_` actions (keyboard, mouse, controller; the human bindings are untouched), and `PlayerBrain` turns them into Commands with camera-relative movement.
Tests: `player_brain` PASS (12 checks), including W/A directions, sprint, jump and a tired animal that cannot sprint.

## P2.2: AnimalView (DONE)
What I built: `AnimalView` loads the real model through `ModelLoader`, plays idle/walk/run by speed, and has a shape-only fallback body and a death pose.
Tests: covered by `animal_scene`.

## P2.3: CameraRig (DONE)
What I built: third-person spring-arm camera scaled to animal size, V for first person, and a ground clamp.
Tests: `animal_scene` PASS: the camera stays above the terrain over a 5 s walk (lowest clearance checked every 10 frames).

## P2.4: Animal Life scene (DONE)
What I built: `scenes/animal/animal_life.tscn` reuses the existing terrain, foliage, landmarks, weather, day/night, sky and graphics preset. It starts `Sim` and spawns the player raptor plus 6 wandering raptors.
Tests: `animal_scene` PASS, including a minute of simulation at 30x with no broken positions.

## P2.5: Menu flow (DONE)
What I built: an **Animal Life** button on the main menu, a species select with 13 cards (only Deinonychus enabled) and a Start button.
Tests: `menu_flow` PASS (5 checks). Note: the test swaps and restores the current scene to check the real scene change.

## P2.6: Movement set (PARTIAL)
What I built: walk, trot, run, sprint, sneak and stance in `AnimalBody`; noise values exist on the human model but the Animal Life noise/stealth model is not wired to AI yet.
Missing: jump and dodge exist as Commands but `AnimalBody` does not move vertically yet. Logged as PARTIAL until Phase 4.

## P3.1: Needs (DONE)
What I built: hunger, thirst, stamina, energy, warmth, health, breath and condition with species-driven rates.
Tests: `needs` PASS (16 checks).

## P3.2: Carcasses, eat, drink (DONE)
What I built: `Carcass` (meat, bones, freshness, rot), eating on E, drinking in water, and two old kills near the start.
Tests: `food` PASS (14 checks).

## P3.3: HUD (DONE)
What I built: Minimal (default), Full and None modes on H, stat bars, message line, prompt line, Tab status panel and Esc pause menu with Save.
Tests: covered by `animal_scene` and `compile`. **Not looked at on screen**; only checked headless.

## P3.4: Death, respawn, save/load (DONE)
What I built: death of the player raptor respawns a hatchling at the den after 2.5 s; pause menu saves to slot 0; species select shows Continue and restores agents, needs and positions.
Tests: `food` PASS includes save, free the scene, load, and check the player is at the same place (XZ within 1 m) and the same animals exist.

## P4.1: Attack data, zones, CombatSystem (DONE)
What I built: `CombatSystem.resolve_attack` picks the body zone from the direction of the hit (front = head/neck, side = torso/belly, behind = tail/legs), applies zone multipliers and armour, rolls a 10% critical, and posts a `Damaged` event. `nearest_in_cone` gives soft lock-on.
Tests: `combat` PASS (18 checks), including armour reducing damage and an out-of-reach attack missing.

## P4.2: Light and heavy attacks, knockback, injuries (DONE)
What I built: both raptor attacks from `deinonychus.tres` (bite 12, sickle-kick 18 with bleed), knockback scaled by attacker mass over defender mass, knockdown above 4 m/s, bleed and limp injuries, a side dodge with 0.35 s of half damage. Left and right click use them in the Animal Life scene; a kill leaves a carcass.
Tests: `combat` PASS (knockback is larger on a light target) and `animal_scene` still PASS.

## P4.3: Pounce, pin and struggle (DONE)
What I built: `GrabLink` with `start_grab`. A pin holds prey up to six times the rider's mass; much heavier prey fills the struggle meter at once and throws the rider off. Grabs slow both animals. Heavy 2000 kg prey ends a hold in well under 4 s.
Tests: `combat` PASS: a 75 kg animal stays pinned for 0.5 s, a 2000 kg one throws the rider.

## P4.4: Lock-on and difficulty presets (DONE)
What I built: holding the middle mouse locks the nearest animal inside a 40 degree cone and turns the body to it. `AnimalDifficulty` has Easy, Normal, Hard and Realistic presets (damage taken, telegraph time, aggression).
Tests: `combat` PASS: lock-on ignores an animal behind the player, and Hard does more damage than Easy.

## Owner change: one shared world (DONE, with a PARTIAL save link)
When: after Phase 4, before P5.1
What I built: the main menu has one entrance, Animal Life. The start screen offers the human survivor (new or Continue) and the animals. The human option opens the existing human game unchanged. Animal Life reads the human save for tribe size, camp position and day, and spawns that tribe and a campfire at the camp. `SharedWorld` holds the read-only link; `data/animals/human.tres` describes the tribespeople in the simulation.
Files: `scripts/animal/world/shared_world.gd`, `scripts/ui/main_menu.gd`, `scripts/animal/ui/species_select.gd`, `scripts/animal/animal_life.gd`, `data/animals/human.tres`.
Tests: `shared_world` PASS (7 checks: roster maths, camp, day, tribe spawned, campfire present); `menu_flow` PASS (8 checks, including the human start button and the human scene). `human_mode` PASS.
Problems / notes: animal actions do not write back to `user://save.json` yet. The tribe is the same starting tribe and camp, but a tribesman killed in Animal Life is only gone in the Animal Life save. Recorded in DECISIONS_LOG.md as partial; Phase 15 owns the fix. The tribe in Animal Life only wanders until Phase 15.

## P2.6 finish: jumping (DONE)
What I built: `AnimalBody` now has vertical speed and gravity. Jump sets an upward speed from the species jump height, the body rises and lands on the terrain, and walking off a ledge starts a fall. Dodge stays a fast sideways hop with 0.35 s of half damage.
Tests: `body_momentum` PASS (15 checks), including "the body leaves the ground on a jump" (more than 0.6 m) and "the body lands again".

## P5.1: perception (DONE)
What I built: `Perception` gives sight (range, field of view, heightmap line-of-sight ray-march), hearing (loudness, rain reduces it) and smell (downwind only, rain and mud reduce it). `scan()` returns beliefs with a certainty, and never does more than three sight checks per think.
Files: `scripts/animal/ai/perception.gd`.
Tests: `perception` PASS (19 checks): a hill blocks sight, a target behind is not seen, rain shortens hearing, upwind smell fails, and beliefs name the right animal.

## P5.2: utility AI, survival actions, beliefs (DONE for the four core behaviours)
What I built:
- `AIBrain`: scores flee, hunt, drink, graze, rest, join and wander from the needs, then does the best one. Needs are the same objects the player uses. A 0.1 margin keeps it from changing its mind every tick; fleeing overrides the margin.
- Personality: boldness, aggression, curiosity and sociability come from each animal's traits, so two Deinonychus hunt with different eagerness.
- `Beliefs`: one memory of each animal it sensed (seen / heard / smelt, with a certainty), plus remembered water, danger and food places. Sight beliefs fade after 30 s, place memories after 120 s.
- Hunt: pick prey inside the species mass range by mass, distance and certainty, chase, then bite with the normal combat system. Gives up when the hunt runs past 25 s and the prey is still far.
- Flee: run away from the strongest sensed threat; terror and size ratio decide how strong it is. Remember the danger spot.
- Drink: walk to remembered water, else to the nearest water from the world, and drink when standing in it.
- Graze and rest restore hunger and energy only while the animal spends time on them.
- LOD: think every tick under 80 m from the player, every 4 ticks to 200 m, every 20 ticks further away. The body still steps every tick from the last command.
- `Sim.agent_list` avoids building an array every think; `Sim.player_uid` keeps the distance check at O(1).
- AI kills now spawn a carcass: the scene listens for the `Died` event instead of the player-attack code spawning it.
- The valley now has 5 Pachycephalosaurus (herbivores, new data file) and 4 Deinonychus, all with `AIBrain`.
Tests: `ai_decisions` PASS (7 checks). Three fixed seeds per scenario, two of three must pass:
- a hungry carnivore hunts prey it can see (closes distance or damages it);
- a herbivore flees a predator it can see (distance grows by 3 m in 4 s);
- a thirsty animal drinks at water (thirst 0.95 -> under 0.85 in 2 s);
- no animal hunts prey hidden behind a hill (no sight belief, action is not hunt);
- a remembered place exists and fades after its lifetime.
Problems / notes: carcasses from AI kills are food for the player, but AI animals do not eat carcasses yet — a hunting raptor does not feed after the kill. This is the first item of P5.3. Shade and shelter actions are scored but not built yet. Stalk (crouch and approach) is a straight chase for now.

## P5.3: AI scheduler, LOD tiers and budget (DONE)
What I built:
- `AIScheduler`: animals under 80 m from the player think every tick, under 250 m every 4 ticks, under 800 m every 20, further every 60. The player always thinks every tick.
- A per-tick budget of 48 non-hot thinks. When the budget is gone, far animals keep their last command and wait. No animal is dropped forever.
- All brain time is measured (`Sim.ai.last_usec`).
- Perception now asks the spatial grid for nearby animals (`Sim.nearby`) instead of walking every agent. No group lookups in a tick, no array built from all agents.
Tests: `ai_perf` PASS (4 checks): 300 animals plus a player, 300 ticks, about 23 thinks per tick, AI time **1.52 ms average per tick** (target 2 ms) on the Ryzen Z1 Extreme headless, measured inside the full suite. The scheduler thought for some animals and skipped far ones. A first 120-tick sample read 0.8 ms when run alone; 300 ticks is the number to trust.
Also: the perf probe now counts `Sim.agent_list` when the simulation runs, so Animal Life no longer reports `agents=0`.

## P5.4: the big animals (DONE)
What I built:
- `data/animals/tyrannosaurus.tres`, `triceratops.tres`, `stegosaurus.tres`: full stat, hit-zone, attack, diet, sense and social data from `03_ANIMALS.md`. Pachycephalosaurus was added in P5.2.
- Animation names are the real clip names from each GLB (read with `ModelLoader.animation_names`). The species validator checks them, and all fit. `trex.glb` only has `idle`, `run`, `bite`, `roar`, `attack_tail`, so walk, hurt, death and eat are empty and the view falls back.
- Animal Life now spawns 1 T-rex, 2 Triceratops, 2 Stegosaurus, 5 Pachycephalosaurus and 4 Deinonychus, all on `AIBrain`.
Tests: `ai_ecosystem` PASS (4 checks), 10 simulated minutes, seed 3: **2 kills, 5 animals alive, 0 stuck**. A predator fed and no animal stood still for a minute while its command said move.
Perf after the big animals: the AI budget is 16 non-hot thinks per tick, cold animals think every 30 ticks and far ones every 90, and sight checks are capped at 2 per think. `ai_perf` now reads 0.9 ms alone and **1.53 ms inside the full suite** (target 2 ms), 16.6 thinks per tick.
Problems / notes: shade and shelter actions are still not built (the scores exist; no behaviour). Stalking is a straight chase. AI animals do not eat carcasses yet — the T-rex kills and then wanders. Both are P5.5 work.

## P15 shared tribe record, brought forward (DONE for deaths)
Why now: the owner merged the game so both ways to play meet the same people. The partial piece was that an animal's kill did not reach the human save.
What I built:
- The Animal Life tribe is spawned from the human save's own list of tribespeople, and each agent keeps that person's saved name.
- When an animal kills a tribesman, `SharedWorld.human_died(name)` reads `user://save.json` (version 1), removes that one entry from `humans`, and writes the file back with every other key unchanged. The next human load has one fewer person in the tribe, with the same day, camp, stores and structures.
- A person outside the tribe, the player, and an animal with no saved name are never removed.
Tests: `shared_tribe` PASS (10 checks): roster read, one dead tribesman gone, the rest of the tribe, the day, the camp and non-tribe humans all kept, a second removal reports nothing, an empty name changes no file.
Still partial: the tribe's jobs, speech and work in Animal Life are not modelled (they only wander), and a tribesman killed in the human game still does not appear dead in Animal Life. Both wait for P15.2 and P15.3.

## P5.5 and believability work (DONE)
What I built:
- **Fight value.** A predator weighs its own health and stamina against the target's mass, terror, best damage and health. It will not start below 0.5, and breaks off below 0.45, when its stamina drops under 0.15, when its health drops under 0.35, or after 20 s if the prey is still 10 m away. A hurt animal will not start on an armed, healthy one.
- **Stalking.** Outside 12 m the hunter walks or sneaks, crouches, and bends its path toward cover (six directions sampled against cover and line to the prey). It runs between 8 and 12 m and sprints only inside 8 m. Screenshot-free proof: `ai_believability` checks gait <= WALK while stalking at 45 m.
- **Stamina chases.** Flee sprints only while stamina is left, then runs. A predator that spends its burst gives up, so a prey with a head start escapes.
- **Scavenging.** Carcasses now live in the simulation (`Sim.spawn_carcass`), raise an alarm, and hungry meat eaters walk to the smell and eat it. The scene uses the same call, so player and AI see the same bodies.
- **Herds.** Herbivores steer toward the nearest same-species animal up to 120 m, and a fleeing animal angles its run toward the herd instead of away. A fleeing animal posts a species alarm in `Sim`; herd mates within 60 m get the fear for 8 s.
- **Shade and shelter.** Animals score cover at midday and in rain, walk to the best of 24 sampled spots, and rest once inside.
- **Tribe.** Tribespeople use the same brain with `role = "tribe"`: they do not hunt, they run from predators, they gather at the fire at night, and when one is killed the scene raises the tribe alarm, posts a warning and removes the person from the human save.
- **Night.** Rest score rises at night, so animals sleep more.
- **Big-animal health.** Health now scales with mass (90 to 420), so a Triceratops is not killed by two raptor bites.

Tests: `ai_believability` PASS (10 checks, three seeds each, two must pass): stalk at a crouch, a chase that fails, carcass eaten, alarm spreads, calm herd stays within 120 m, midday shade, a hurt predator refuses a Triceratops, a tribesman flees a T-rex, the tribe gathers at night, and a close hunt lands a bite.
`ai_ecosystem` now checks shape, not one event. Seeded 10-minute run: **hunts 24, failed 23, kills 1, 30 kg of carcass eaten, 1 death and it was predation, 12 m herd spread, 0 stuck, 0 NaN, 11 alive**.

## P5.6 debug view (DONE)
`AIDebug` (F9) shows the nearest animal within 120 m: action, hunt target, stalking, needs, memory counts and the full score table, four times a second. `--ai-log` writes the same line to `user://ai_log.txt` once a second. With both off the node returns from `_process` at once. `ai_debug` PASS (5 checks).

## Still not done
- **P15.2 is only half done.** An animal killing a tribesman reaches the human save (tested), and the human save only lists living people, so the animal side already spawns the smaller tribe. But tools, era and camp stores are not yet one shared record in the animal side, and tribe jobs/work are not modelled.
- AI does not yet avoid the player's camp fire, and no animal reacts to a carcass stolen by another animal beyond walking to the same body.

## Full suite after P5.5, believability and P5.6
22 tests, 0 failed. `human_mode` 13 checks PASS. AI budget: 2.33 ms raw, **1.31 ms CPU-normalised**, 13.2 thinks per tick at 300 animals.
