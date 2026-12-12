# 07: Build phases, tests and reporting

Work **strictly in order**. Each step ends with: tests pass → commit → push → PROGRESS.md entry.
A phase is "done" only when all its steps and the **phase gate** pass. Every phase leaves the game playable.
If a step is BLOCKED, continue with later steps of the same phase that do not depend on it, then later phases that do not depend on it.

---

## 0. Before you start (Phase 0: setup), about 30 to 60 min

**P0.1 Branch.** `git checkout -b feature/animal-life` (or check it out if it exists and `git pull`).
**P0.2 Godot.** Check `godot --version`. If missing, download the official **Godot 4.5.1 stable Linux x86_64** build from the official GitHub releases (`godotengine/godot` → `4.5.1-stable` → `Godot_v4.5.1-stable_linux.x86_64.zip`), unzip into `~/tools/godot/`, alias `godot`. Run `godot --headless --path . --import` once (builds the `.godot/` cache; never commit it).
**P0.3 Test harness.** Create `scenes/tests/test_runner.tscn` + `scripts/tests/test_runner.gd`: discovers every `scripts/tests/test_*.gd` (each `extends RefCounted` with `func run(t: TestCtx) -> void`), runs them, prints `PASS/FAIL name: message`, writes `user://test_results.json`, exits with code 0/1 via `get_tree().quit(code)`. Supports `--only=<name>` user arg (after `--`).
Command: `godot --headless --path . res://scenes/tests/test_runner.tscn -- --only=all`
**P0.4 Script compile test.** `test_compile.gd`: `load()` every `.gd` under `res://scripts` and every `.tscn` under `res://scenes`; fail on any null/error. (Godot prints parse errors; also grep the log for `SCRIPT ERROR` / `Parse Error` and fail if found: wrap the run in `scripts/tests/run_tests.sh` that does this.)
**P0.5 Human-mode regression test** (`test_human_mode.gd`): instance `scenes/main.tscn`, run 600 physics frames (10 s game time) at 1x and 1200 frames at 30x time scale, assert: player exists and alive, `Game.creatures.size() > 10`, at least one Dino changed state, no errors in log, save → load → save produces equivalent JSON (ignore floats < 0.01). This must pass at the end of **every** phase.
**P0.6 Perf probe** (`scripts/tests/perf_probe.gd` + `scenes/tests/perf_probe.tscn`): loads a scene, runs N seconds headless, reports average and p95 of `Performance.TIME_PROCESS` and `TIME_PHYSICS_PROCESS`, custom monitors (`Sim tick ms`, `AI ms`, agent counts by tier), object/node counts, memory. Writes `user://perf_<scene>.json` and prints a summary. Record the **baseline for the human mode** in PROGRESS.md.
**P0.7 Docs.** Create `docs/animal_life/PROGRESS.md` (format §7) and `docs/animal_life/DECISIONS_LOG.md`.
**Gate P0:** test runner works; human regression passes; baseline perf recorded.

---

## Phase 1: Architecture skeleton (no visible change yet)
| Step | Build | Acceptance tests |
|---|---|---|
| P1.1 | `Command`, enums (`Gait`, `Stance`, `Act`, `Call`), `to_dict/from_dict` | `test_command.gd`: round-trip equality |
| P1.2 | `AnimalSpecies` resource + `validate_species.gd`; create `data/animals/deinonychus.tres` (all fields from `03` §2.1) | validator passes; deliberately broken temp resource fails (test creates in memory) |
| P1.3 | `SimWorld` autoload `Sim` (inactive unless `Sim.start(world)`), uid counter, seeded RNG, fixed 20 Hz tick, `EventBus`, `SpatialGrid` | `test_sim_tick.gd`: 100 ticks in 5 s worth of frames; grid query returns correct uids for 500 random points vs brute force |
| P1.4 | `Agent`, `Needs`, `AnimalBody` (kinematic, momentum, terrain-follow via a `WorldState` interface), `Brain`, a `NullBrain` and a `WanderBrain` (test only) | `test_body_momentum.gd`: a 8,000 kg body takes > 6 m to stop from 7.5 m/s; a 75 kg body < 2 m; turning radius larger for heavy |
| P1.5 | `WorldState` interface with `ValleyWorldAdapter` that wraps the existing `ValleyTerrain` (height, normal, water level, in_water). The 2 km world comes in Phase 9. | adapter heights match `ValleyTerrain.get_height` on 100 points |
| P1.6 | Extract `ModelLoader` (static) from `Creature.build_model`; `Creature` now calls it (behaviour identical) | human regression passes; models still load |
| P1.7 | Animal save skeleton: `AnimalSave.save(slot)/load(slot)` with `migrate()`; agents `to_dict/from_dict` | `test_animal_save.gd` round-trip for 20 random agents |
**Gate P1:** all tests + human regression + network checklist (`01` §10).

## Phase 2: Playable Deinonychus (vertical slice, in the existing valley)
| Step | Build | Acceptance |
|---|---|---|
| P2.1 | Input actions `al_*` (KBM + controller) in `animal_input.gd`; `PlayerBrain` with camera-relative movement | `test_player_brain.gd`: simulated input events produce expected `Command`s (use `Input.parse_input_event`) |
| P2.2 | `AnimalView` with `ModelLoader` (raptor.glb), AnimationTree blend by speed, fallbacks per `03` §0 | headless instance has an AnimationPlayer playing idle → walk as speed rises |
| P2.3 | `CameraRig` third person (spring arm, collision, size-scaled) + V first-person | camera never inside terrain over a 60 s scripted walk (sample terrain height under camera) |
| P2.4 | `scenes/animal/animal_life.tscn` using the existing valley terrain + foliage + sky + weather + day/night; spawns the player Deinonychus | scene loads headless, runs 60 s without errors |
| P2.5 | Main menu "Animal Life" button → minimal species select (Deinonychus only enabled; others greyed "coming soon") → start | `test_menu_flow.gd`: pressing the button changes scene to species select; Start loads animal_life |
| P2.6 | Movement set: walk/trot/run/sprint/sneak/jump/dodge, stamina, noise level (reuse noise model from the human player: 0.05 still, 0.15 sneak, 0.4 walk, 1.0 sprint, scaled by mass^(1/3)/75^(1/3)) | scripted input run covers each gait; stamina drains/regens; noise values in range |
**Gate P2:** a human can play a raptor in the valley; owner test steps written in PROGRESS.md.

## Phase 3: Survival loop
| P3.1 | `Needs` full (hunger, thirst, stamina, energy, temperature stub, health, breath, condition) with data-driven rates | unit tests of drain/regen curves at 1x and 30x |
| P3.2 | Food: carcass objects (meat_kg, freshness, plume), eat interaction, drink at water | starving test agent eats from a carcass and hunger rises; drinking works at river |
| P3.3 | Minimal / Full / None HUD (`AnimalHUD`), stat rings, captions, status panel (Tab) | HUD instancing test; mode cycling test |
| P3.4 | Temporary death → respawn as a new hatchling at the den (replaced by bloodline in P8); pause menu with save/load | death triggers respawn; save/load round-trip in the running scene |

## Phase 4: Combat core
| P4.1 | `AttackDef`, hit zones on the standard skeleton (placeholder builder creates bones), `CombatSystem` | zone hit test: attack volume vs dummy hits correct zone |
| P4.2 | Light/heavy/dodge for Deinonychus, knockback, knockdown, bleeding/limp effects | damage formula tests incl. armour; knockback ∝ mass ratio |
| P4.3 | Pounce & Pin (#3) with `GrabLink` + struggle meter | pin a 400 kg dummy succeeds; a 2,000 kg dummy throws the rider after ≤ 4 s |
| P4.4 | Soft lock-on + hard lock-on; difficulty presets (telegraph scale) | lock-on picks nearest target in cone |

## Phase 5: AI brain v1 + port existing species
| P5.1 | Perception (sight cone with heightmap LOS + vegetation density, hearing, smell with wind), beliefs | perception tests: hidden behind hill = not seen; downwind smell works; rain reduces ranges |
| P5.2 | Utility framework (actions, considerations, momentum margin), survival actions (graze, drink, rest, sleep, flee, hunt, scavenge, wander) | `test_ai_decisions.gd`: hungry carnivore with prey near chooses hunt; injured prey chooses flee; thirsty agent goes to water |
| P5.3 | `AIScheduler` + LOD tiers + budget | 300 agents headless: AI time ≤ 2 ms avg in perf probe (CPU-normalised; log the machine) |
| P5.4 | Port T-rex, Triceratops, Stegosaurus, Pachycephalosaurus to `data/animals/*.tres` (AI-driven), spawn them in Animal Life | 10-minute headless sim (30x): at least one successful predator kill, no agent stuck > 60 s (position unchanged while wanting to move) |
| P5.5 | Expected-value fight logic + give-up rules | predator vs strong prey gives up after heavy damage |
| P5.6 | Debug overlay F9 (labels, cones, beliefs) + `--ai-log` | overlay instantiates; log file written |
**Gate P5:** the valley lives with the new AI; the player raptor can hunt Pachy and be hunted by T-rex.

## Phase 6: Social and groups
| P6.1 | Group object, leader, roles (sentry, flanker, juvenile), formation slots, cohesion | herd stays within cohesion radius over 5 min sim |
| P6.2 | Calls as events (types, ranges, credibility), alarm propagation, call wheel for the player | alarm by one member alerts members within range |
| P6.3 | Pack tactics: flank, chase, ambush prediction; pack orders (#4) for the player | pack encircles prey (angular spread > 120° before the attack in ≥ 70% of tests) |
| P6.4 | Joining formula (`05` §4.4) with accept/tolerate/test/reject/attack outcomes | table-driven test of acceptance inputs → expected outcome |
| P6.5 | Circle defence (#18), stampede (#25), mobbing, split/merge, leader challenge | scenario tests for each |
| P6.6 | Bluff display (#22), kill stealing (#21) | stronger hungry agent takes a carcass from a weaker one; bluff avoids fight in ≥ 50% of matched cases |

## Phase 7: Growth, skills, save
| P7.1 | Stages, growth rate by nutrition, stat scaling (`04` §8.1), model scale + baby proportions | a hatchling's mass/speed/damage match formulas at each stage |
| P7.2 | Skills by use (`04` §8.2) | sprinting raises Endurance; capped by stage |
| P7.3 | Milestones (Animal Life list), codex skeleton | milestone fires once and saves |
| P7.4 | Full save/load of everything so far (agents, groups, memory, carcasses), autosave, 3 slots + Continue in species select | save→load→save diff test with 200 agents |

## Phase 8: Bloodline
| P8.1 | Courtship + mate selection (AI judges player) | AI partner accepts only above threshold |
| P8.2 | Nest building, eggs (temperature/incubation/raiders), hatching into AI offspring with inherited traits/perks | eggs hatch in time; cold eggs fail; traits within parent range ± 0.1 |
| P8.3 | Parenting actions (follow parent, feed young, guard) | offspring follow the parent |
| P8.4 | Lineage screen; death → pick offspring; game over when none; Hall of Lineages | death flow test; game-over flow test |
**Gate P8:** the full life loop works for Deinonychus in the valley. **This is the minimum worthwhile result for one night.**

## Phase 9: The 2 x 2 km world
| P9.1 | Deterministic heightmap generator (regions mask, river spline, gullies, lake, volcano, peaks, beach, sea floor) in a worker thread + cache | same seed → identical hash; generation < 20 s; cached load < 2 s |
| P9.2 | Region/ground splat maps, terrain shader v2 (snow/ash/sand/mud/wetness/dryness globals) | shader compiles; region lookup test |
| P9.3 | Cell streaming with 3 LODs, collision 3 x 3, foliage per region, impostors | walking across the map (scripted flight of the camera) never has holes under the player; memory stable |
| P9.4 | Cost grid + async A* path service | path from beach to mountains exists and avoids deep water for non-swimmers |
| P9.5 | Landmarks + discovery + map screen (M) | all 16 landmarks are reachable and discoverable in a scripted tour |
| P9.6 | Switch Animal Life to `World2K` (keep `ValleyWorldAdapter` for tests); spawn tables per region (`data/world/spawn_tables.json`) | 20-minute headless sim at 30x, populations stay within min/max |
| P9.7 | Occlusion boxes per cell; measure with perf probe (log on/off result) | perf entry in DECISIONS_LOG |

## Phase 10: Water
| P10.1 | Water zones, levels, river spline flow, drinkable/salt | zone lookup tests |
| P10.2 | Wade/swim/dive/breath/drown/current/swept/buoyancy in `AnimalBody` | comp gets swept, T-rex does not, in a 2.5 m/s current |
| P10.3 | `water2.gdshader` + flow maps, `ocean.gdshader` (3 Gerstner waves, same function in GDScript), splashes, wakes, underwater effect | shaders compile; buoyancy matches wave height within 0.1 m |
| P10.4 | Rain → rising levels, flood waves downstream, flood depth map effects (nests, carcasses, mud) | heavy-rain scenario floods low delta cells within 5 sim minutes |
| P10.5 | Tides; flash floods with warnings | flash flood front reaches gully end; warning event 15 s earlier |
| P10.6 | Drought shrink + ephemeral pools | pools empty by late dry season |

## Phase 11: Deinosuchus + thermoregulation
| P11.1 | `data/animals/deinosuchus.tres`, placeholder (long low body, 8 tail bones) or found model | validator passes |
| P11.2 | Submerge stance, ripple sense (#2c), ambush lunge, drag, drown, death roll (#2, #2b) | scenario: AI Parasaur drinking at deep spot gets ambushed and drowned; heavy Brachio drags the croc out instead |
| P11.3 | Temperature model + body temperature (#20), basking, cold sluggishness | croc speed lower at 10 °C; basking warms it |
| P11.4 | Mud wallow scent masking (#23), carcass cache underwater | smell detection reduced while muddy |
| P11.5 | Make croc playable in species select | play test steps written |

## Phase 12: Flyers
| P12.1 | `FlyerBody`: take-off types, glide/flap/dive, stamina, lift, assisted flight, landing | flight test: take off from a cliff, glide 300 m, land |
| P12.2 | Thermals and ridge lift (#14), storm gusts | gliding in a thermal gains height without stamina |
| P12.3 | Pteranodon playable (ptera.glb): skim fishing, eagle eye (#14b), colony + mobbing (#15), nesting on ledges, chick stage on ground until juvenile | fish caught on a skim pass over a shoal |
| P12.4 | Quetzalcoatlus (placeholder from scaled ptera rig): ground stalk, swoop and snatch (#1), carry/drag limits, struggle, drop kill (#1b), soaring overview | carry 30 kg ok, 60 kg drag only, 120 kg strike only; drop from 20 m kills a 20 kg target |
| P12.5 | AI flyers use the same mechanics; the old ambient `Pterosaur` stays in the human mode only | AI Quetzal snatches a juvenile in a scenario test |

## Phase 13: Rest of the roster (one step per animal: data + attacks + AI tuning + model/placeholder + play test)
Order: **P13.1 Tyrannosaurus** (#5, #5b, #19; walk-gait warping fix) → **P13.2 Triceratops** (#6, #18, #22, horn clash) → **P13.3 Pachycephalosaurus** (#9, clash) → **P13.4 Stegosaurus** (#7, plate flush) → **P13.5 Parasaurolophus** (#11, bipedal sprint, swim escape) → **P13.6 Compsognathus** (#12, #12b, snatch & run) → **P13.7 Ankylosaurus** (#8, hunker, flip, dig) → **P13.8 Brachiosaurus** (#10, #10b, infrasound, wading) → **P13.9 Sabre-cat** (#17, #17b, ledge ambush, drag, live birth).
Each animal's acceptance: validator passes; its signature scenario test passes; an AI version lives 20 sim minutes without getting stuck; the player version can do every listed control; species select card enabled.

## Phase 14: Weather, seasons, disasters
| P14.1 | Regional weather + temperature + new states (fog, heatwave, blizzard, ash fall) | weather Markov test respects seasons |
| P14.2 | Wildfire grid (spread by fuel/wind/slope, damage, smoke, burnt → regrowth), lightning | fire spreads downwind faster; stops at the river |
| P14.3 | Earthquakes, rockslides (pooled physics boulders), falling logs/bridges, cave-ins | boulder count ≤ cap; logs freeze and save |
| P14.4 | Volcano build-up, eruption, lava channels, ash fall | lava stays in channels; ash reduces sight/smell |
| P14.5 | Drought hotspots, cold snap migration, heatwave siesta behaviour, mass migration, beaching event | AI scenario tests for each reaction |

## Phase 15: Humans in the shared world
| P15.1 | `human.tres`, human view (reuse `human.gd` body builder), camp spawn | humans live 20 sim minutes without errors |
| P15.2 | Behaviour set (`06` §1.3), fire as deterrent, spears, trees/caves escape | humans drive a small predator off with fire |
| P15.3 | Traps, fences, fishing, eras and growth/setbacks | era advances under good conditions in a 30x sim |
| P15.4 | Children/babies with content rules, revenge and fortification | cut-away triggers, no blood on children (assert decals not spawned) |

## Phase 16: Memory, learning, ecosystem
| P16.1 | Episodic memory + relationships + decay; player-specific memories; lineage reputation | attacked Trike charges the player on sight later |
| P16.2 | Spatial memory (danger spots, food, water) + cultural memory in groups | herd avoids the drinking spot where a croc took a member |
| P16.3 | Population model per region, materialise/fold, persistent remote agents, migration | 2-hour 30x headless run: no extinction without recovery; populations oscillate within bounds |
| P16.4 | Emotions → body language (posture offsets, tail, head, gait) | emotion values map to view parameters |
| P16.5 | Play, grooming, mourning, curiosity investigations | scenario tests |

## Phase 17: Assets pass
* For each animal without a model: search Sketchfab (downloadable, animated, CC BY or CC0, original work). Check the licence via the API. Reject rips (`00` §1.5). Import, shrink textures to 1K, map the skeleton to standard bones, map anim roles, credit in CREDITS.md.
* Sounds: freesound CC0 per vocal set and ground type.
* Keep placeholders where nothing good exists. List the missing ones in the morning report under "Assets to buy or commission".

## Phase 18: Realism and performance pass
Graphics presets (`02` §6), foot IK, spine to terrain, look-at, tail springs, wet/mud/blood decals, grass bending, footprints, volumetric fog on High, reflection probes, Jolt comparison, occlusion, perf probe on the full 2 km world with Normal population. Report numbers vs budgets. Add the in-game "performance may drop below 45 fps" warning when High/Ultra or High population is chosen.

## Phase 19: Polish
Codex content, milestones complete, settings rebinding UI, controller glyph swapping, captions, photo mode (optional), tutorial hints (contextual, first time: "Hold F to sense scent trails"), credits screen update.

---

## 2. Scenario test framework (for AI and mechanic tests)
`scripts/tests/scenario.gd`: helper to build a tiny world (flat or a valley crop), spawn agents with given species/stage/traits/needs at positions, set weather/time, run N sim seconds at high speed (headless), and assert outcomes. Every signature mechanic gets at least one scenario. Use fixed seeds; run each scenario with 3 seeds and require ≥ 2 passes for probabilistic behaviour (document thresholds).

## 3. Long soak tests
* `soak_ecosystem`: 2 in-game hours at 30x, Normal population: no errors, no NaN positions, populations in bounds, memory growth < 50 MB.
* `soak_save`: save/load every 5 sim minutes for 1 hour at 30x: no drift.

## 4. Performance probe usage
```
godot --headless --path . res://scenes/tests/perf_probe.tscn -- --scene=res://scenes/animal/animal_life.tscn --seconds=60 --population=normal
```
Headless measures **CPU** only. Record CPU model in PROGRESS.md. Treat budgets as "CPU-normalised": if the cloud CPU is faster than a Z1 Extreme, aim for half the budget. GPU cost is managed by design limits (draw calls, triangles, particle caps) that you **count** in the probe (`RenderingServer.get_rendering_info` is not available headless: count MultiMesh instances, visible-range settings and mesh triangle counts per cell instead and assert them under caps).

## 5. Human-mode regression (every phase)
`godot --headless --path . res://scenes/tests/test_runner.tscn -- --only=human_mode`
Plus: main menu still has Continue/New game/Settings/Controls/Quit working; human save file untouched (hash before/after the test).

## 6. Commit checklist (every step)
- [ ] All tests pass (`scripts/tests/run_tests.sh`), no `SCRIPT ERROR` in output
- [ ] Human regression passes
- [ ] No new warnings from your files (static typing)
- [ ] Data in `.tres/.json`, no magic numbers
- [ ] CREDITS.md updated if assets were added
- [ ] PROGRESS.md entry written
- [ ] Commit message `animal-life P<x>.<y>: ...`, then push

## 7. PROGRESS.md format
```
## P2.3: Third-person camera (DONE | BLOCKED | PARTIAL)
When: <UTC time>
What I built: <2 to 4 plain-English lines>
Files: <list>
Tests: <names> PASS
Perf: <numbers if relevant>
How the owner tests it in Godot: <exact steps: open X, press F5, click Animal Life, press V, you should see...>
Problems / notes: <anything>
```

## 8. The morning report (write at the end of the run, top of PROGRESS.md)
1. **Summary in 5 lines** (plain English; the owner can't code).
2. **What you can play right now:** exact steps (open Godot → F5 → Animal Life → ...), with controls for what works.
3. **Phases done / partial / blocked**, with reasons for blocked items.
4. **Performance numbers** vs budgets and any risk to 60 fps on the Legion Go.
5. **Assets:** what was added (with licences), what is still a placeholder, and a "buy or commission" list.
6. **Decisions you made** that the owner should confirm (link DECISIONS_LOG.md).
7. **Next run starts at:** the exact step id.
8. **Reminder to the owner:** pull the branch (`git fetch && git checkout feature/animal-life && git pull`) in Git Bash in `C:/Games/PrimalValley`, then open the project in Godot 4.5.
9. Update `CLAUDE.md`'s progress section with a short Animal Life status block (don't remove existing content).

## 9. Things you must NOT do (summary)
* Don't touch `main`, force-push, or rewrite history.
* Don't break or restyle the human mode; don't change its save format or controls.
* Don't add plugins/C#/GDExtension; don't use ripped models; don't commit secrets or caches.
* Don't skip tests or weaken them to pass.
* Don't build features out of order "because they're fun"; the order exists so every phase is playable.
* Don't make up results in PROGRESS.md. If something was not tested, say so.
* Don't stop early while there is unblocked work left.
