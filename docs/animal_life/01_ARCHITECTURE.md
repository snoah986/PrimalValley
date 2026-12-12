# 01: Architecture (network-ready, data-driven)

Goal: build a single-player game whose **simulation** could run on a server later, with
the **presentation** (visuals, sound, camera, HUD) on clients. No networking code tonight, but
nothing that would prevent it.

---

## 1. The three layers

```
┌────────────────────────────────────────────────────────────┐
│ PRESENTATION  (client-only, may be skipped on a server)   │
│ AnimalView: model, animation, IK, particles, sounds, decals│
│ CameraRig, HUD, menus, post effects, fear screen effects   │
├────────────────────────────────────────────────────────────┤
│ SIMULATION  (authoritative, deterministic-ish, 20 Hz)      │
│ SimWorld: agents, bodies, combat, needs, water, weather,   │
│ fire, carcasses, eggs, events, spatial grid, RNG           │
├────────────────────────────────────────────────────────────┤
│ INPUT / BRAINS                                             │
│ PlayerBrain (input -> Command), AIBrain (utility AI ->     │
│ Command), later: NetworkBrain (remote input -> Command)    │
└────────────────────────────────────────────────────────────┘
```

Rules:
1. **Simulation never reads input** and never touches Camera, HUD, AudioStreamPlayer, particles or materials.
2. **Presentation never changes simulation state.** It only reads it (and interpolates between ticks).
3. **The player and the AI use the same `Command` struct and the same `AnimalBody`.** The only difference is the brain. A player-controlled Deinonychus is the same object as an AI Deinonychus with `PlayerBrain` attached. This is the most important rule in this file.
4. All randomness in the simulation comes from `SimWorld.rng` (a seeded `RandomNumberGenerator`) or per-agent RNGs seeded from it. Never call global `randf()` in sim code.
5. Every agent, carcass, egg, nest, fire and structure has a stable integer **`uid`** assigned by `SimWorld.next_uid()`. References between objects are **by uid**, not by Node reference, in anything that is saved or could be sent over a network. (Node refs are fine as a cache.)

---

## 2. Fixed simulation tick

* `SimWorld` runs at **20 Hz** (`SIM_DT = 0.05`), accumulating `_physics_process` delta (physics stays 60 Hz for the player body and collisions).
* Each tick: `brains.think()` (subject to AI LOD) → `bodies.apply_commands()` → `needs.update()` → `combat.resolve()` → `world_systems.update()` (water, fire, weather, carcasses, eggs) → `events.flush()`.
* Presentation interpolates positions/rotations between the previous and current tick (`AnimalView` keeps `prev_xform` and `curr_xform`).
* `Game.time_scale` (existing F4 30x test speed) multiplies how many sim ticks run per frame, capped at 8 ticks per frame; beyond that, systems take a larger `dt` (accuracy is fine in testing).
* **The player's own body** moves at 60 Hz for responsiveness (client prediction style): it still consumes `Command`s, but the PlayerBrain samples input every physics frame. Write this as `AnimalBody.step(cmd, dt)` so it works at any dt.

---

## 3. Command (the only thing a brain outputs)

```gdscript
class_name Command
extends RefCounted
## What a brain wants its body to do this tick. Same for player, AI and (later) network.

var move: Vector2 = Vector2.ZERO       # desired direction in world XZ, length 0..1
var face: Vector2 = Vector2.ZERO       # desired facing (0,0 = keep / face movement)
var gait: int = Gait.WALK              # STILL, SNEAK, WALK, TROT, RUN, SPRINT
var stance: int = Stance.NORMAL        # NORMAL, LOW (crouch/submerged), REAR (stand tall)
var jump: bool = false                 # jump / pounce / leap / take off
var action: int = Act.NONE             # LIGHT, HEAVY, SPECIAL1, SPECIAL2, DODGE, INTERACT, DROP
var action_held: bool = false          # for holds: bite-hold, death roll, carry
var aim: Vector3 = Vector3.ZERO        # world point for aimed actions (pounce target, tail swipe side)
var call_type: int = Call.NONE         # FRIENDLY, THREAT, DISTRESS, MATING, FOOD, DANGER_AIR, DANGER_GROUND, RALLY
var sense_mode: bool = false           # species sense toggle
var rest: bool = false                 # lie down / sleep
var flight: Vector3 = Vector3.ZERO     # flyers: x = roll/turn, y = pitch, z = throttle (-1 brake .. 1 flap)
var target_uid: int = 0                # optional: who the action is aimed at (AI uses it; player gets auto-target)
```

Serialisable as a small dictionary (`to_dict()`/`from_dict()`); later this is exactly what a client sends a server.

---

## 4. Core classes (new code; all in `scripts/animal/`)

| Class | Extends | Responsibility |
|---|---|---|
| `SimWorld` (autoload `Sim`) | Node | Owns the tick, the uid counter, RNG, the spatial grid, the registries (agents, carcasses, eggs, nests, fires), the event bus. Only active when the Animal Life scene is running; idle in human mode. |
| `AnimalSpecies` | Resource | All data for one animal (see §7). Lives in `data/animals/<id>.tres`. |
| `Agent` | Node3D | Base for everything simulated in Animal Life: `uid`, `species`, `stage`, `body`, `brain`, `needs`, `traits`, `memory`, `group_uid`, `alive`. |
| `AnimalBody` | Node (component) | Kinematic movement with mass and momentum (see `04_MECHANICS.md` §2), terrain following, swimming, flying (subclass `FlyerBody`), grabs and holds, hit zones. Uses a `CharacterBody3D` **only** for the player-controlled agent and for agents within 40 m of the player that need real collision; everything else uses cheap heightmap following like the existing `Creature`. |
| `Needs` | RefCounted | Hunger, thirst, stamina, energy (sleep), body temperature, health, breath, condition (fat), injuries. |
| `Brain` | RefCounted | Interface: `think(agent, dt) -> Command`. |
| `PlayerBrain` | Brain | Reads input actions (KBM + controller), camera-relative movement, auto-target assist. |
| `AIBrain` | Brain | Utility AI (see `05_AI.md`). |
| `AnimalView` | Node3D | Model + animation + IK + effects for one agent. Created/destroyed by the presentation LOD system; agents beyond 400 m have no view at all (impostor or nothing). |
| `CombatSystem` | RefCounted | Resolves attacks, zones, grabs, knockback, damage events. |
| `SpatialGrid` | RefCounted | Uniform grid (cell 32 m) of agent uids for neighbour queries: `query_radius(pos, r, out_array)`. Rebuilt incrementally on movement. |
| `EventBus` | RefCounted | Typed sim events (`Damaged`, `Died`, `Called`, `Grabbed`, `Released`, `EggLaid`, `Hatched`, `StageUp`, `FloodStarted`, `FireIgnited`, `Quake`). Presentation subscribes to make sounds and effects. |
| `WorldState` | Node | Map cells, heights, regions, water zones, fire grid, weather, season (`02_WORLD.md`). |
| `Lineage` | RefCounted | The player's bloodline: living descendants, traits, history (`04_MECHANICS.md` §9). |

### 4.1 Relationship to existing code
* Keep `Creature`, `Dino`, `HumanNPC`, `Pterosaur` untouched for the human mode.
* Animal Life uses `Agent` + `AnimalBody` + `AIBrain`. Port behaviour **ideas** from `dino.gd` (senses, flanking, herd flight), not the class.
* Reuse static helpers freely: `Creature.build_dino_body()` placeholder generation, `Creature.build_model()` model loading logic (extract it into a shared static `ModelLoader` **without** changing `Creature`'s behaviour; `Creature` calls `ModelLoader`).
* Reuse `Sfx`, `Settings`, `Game.wind_dir`, `Game.rain`, `Game.time_of_day`, weather, day/night, foliage and shaders where they work at 2 km. Where they assume the 768 m valley, make a new version under `scripts/animal/world/` rather than bending the old one.
* Humans in Animal Life are `Agent`s with `species = human` and an `AIBrain` with the human behaviour set (`06_HUMANS_UI_AUDIO.md` §1). Do **not** try to reuse `HumanNPC` inside the sim; reuse its **body-building code** for visuals.

---

## 5. Scenes

| Scene | Contents |
|---|---|
| `scenes/animal/animal_life.tscn` | Root of the mode: `WorldState`, `Sim` hookup, `Spawner2`, `PresentationRoot`, `CameraRig`, `AnimalHUD`, `WorldEnvironment`, sun, sky. |
| `scenes/animal/species_select.tscn` | Choose animal, sex, starting stage (hatchling default; adult unlocks after first adult reached, or in "Sandbox" setting), save slot. 3D turntable preview of the model. |
| `scenes/animal/lineage_screen.tscn` | On death: pick a living offspring; family tree; game-over screen if none. |
| `scenes/animal/debug_overlay.tscn` | AI debug overlay (`05_AI.md` §12), F9. |

The main menu (`scripts/ui/main_menu.gd`) gets a new button **"Animal Life"** under "New game" that opens `species_select.tscn`. Continue on the main menu stays human-mode; Animal Life has its own Continue inside species select ("Continue lineage: <name>, day N").

---

## 6. Spatial queries (performance-critical)

* **One** spatial grid for all agents, carcasses, eggs and fires. Cell 32 m. Agents update their cell when they cross a boundary.
* Perception queries use `query_radius` with a reusable result array.
* Line-of-sight: raycasts are expensive. Use the **heightmap ray-march** (sample terrain height every 4 m along the line) + **vegetation density map** (a 4 m grid of 0..1 occlusion from foliage), not physics raycasts, for AI sight. Physics raycasts only for the player's camera and for hit checks within 10 m.
* Each AI agent may do at most **3 sight checks per think**, prioritised: current threat/target, nearest unknown agent, a random one.

---

## 7. AnimalSpecies resource (data, `data/animals/*.tres`)

Create `scripts/animal/data/animal_species.gd` (`class_name AnimalSpecies extends Resource`). Groups and fields (with sensible defaults):

```
id: String                          # "deinonychus"
display_name, latin_name, description (shown in species select)
category: ["predator","herbivore","omnivore","scavenger","piscivore"]
locomotion: ["biped","quadruped","flyer","swimmer_amphibious"]
playable: bool, ai_only: bool, unlock_hint: String
era_note: String                    # one line for the codex ("Late Cretaceous, North America")

[Body]   adult_length, adult_height, adult_mass_kg, hatch_length_frac, hatch_mass_kg,
         stage_length_frac: PackedFloat32Array [hatchling, juvenile, subadult, adult]
         sexual_dimorphism: float (male size mult), color_variants: Array[Color], pattern_variants
         hit_zones: Array[Dictionary]  # {name, bone, radius, armor 0..1, damage_mult, effect}
         breath_seconds, swim_ability 0..1, climb_ability 0..1, can_jump, jump_height
         cold_tolerance, heat_tolerance (degrees C comfortable range)

[Movement] walk, trot, run, sprint speeds (m/s at adult), sprint_seconds, turn_rate_deg,
         accel, decel, swim_speed, swim_sprint, flight: {min_speed, cruise, max, dive, flap_cost, takeoff:"run"|"cliff"|"water"|"standing"}

[Senses] sight_range, sight_fov_deg, night_vision 0..1, hearing_range, smell_range,
         special_sense: ["scent_trails","ripple","eagle_eye","peripheral","infrasound","heat"]

[Diet]   eats: Array[String] (food tags: "meat","carrion","fish","egg","low_plants","mid_plants","high_plants","fruit","insects","aquatic_plants")
         stomach_kg, bite_kg_per_s, digestion_rate, water_need, preferred_prey_mass_range

[Combat] attacks: Array[AttackDef]  # see 04_MECHANICS.md §3
         grab: {can_grab, max_target_mass_ratio, hold_type:"pin"|"bite_hold"|"talon_carry"|"death_roll"|"constrict"}
         defense: {armor_global, block_zones, bluff_display}

[Social] group_type ["solitary","pair","pack","herd","pod","colony","flock"], group_min, group_max,
         territorial, nest_type ["mound","scrape","burrow","cliff_ledge","sand","none"], clutch_size range,
         parental_care 0..1, live_birth bool, gestation_or_incubation_minutes, maturity_stage
         calls: Dictionary call_type -> sound id, call_range by type

[AI]     trait_ranges: {boldness:[min,max], aggression, curiosity, sociability, patience, loyalty, playfulness}
         utility_weights overrides, fear_of: Array[String] tags, tags: Array[String] ("small","large","armored","flyer","aquatic","apex","human")

[Fear]   terror_rating 0..1 (how scary to others), courage_base

[Model]  model_path, model_yaw, model_scale_fix, anim_map: Dictionary role -> anim name,
         anim_ref_speed: Dictionary role -> m/s, skeleton_map: Dictionary standard bone -> model bone

[Growth] growth_minutes_to_adult (default 120), skill_caps, diet_growth_bonus

[Audio]  footstep_set, vocal_set, pitch_by_stage: PackedFloat32Array
```

Write a validator `scripts/animal/data/validate_species.gd` (run in tests) that loads every `.tres` in `data/animals/` and checks required fields, positive numbers, anim names that exist in the model (when a model is set), and sane ranges.

---

## 8. Saving (Animal Life v1 save format)

* Slots: 3 manual + 1 autosave (every 5 real minutes and on stage-up). Files `user://animal_save_<slot>.json`.
* Top level: `{"format":"animal_life","version":1,"seed":int,"sim_time":float,"day":int,"time_of_day":float,"season":..., "weather":{...}, "water_zones":[...], "fire_cells":[...], "world_events":{...}, "player_uid":int, "lineage":{...}, "agents":[...], "groups":[...], "nests":[...], "eggs":[...], "carcasses":[...], "human_tribe":{...}, "ecosystem":{...}, "discoveries":{...}, "milestones":{...}}`
* Each agent: `uid, species, sex, stage, growth, pos, heading, velocity, needs{...}, injuries[...], traits{...}, skills{...}, memory (compressed: top 32 entries), relationships (top 16), group_uid, rank, home, brain_type`.
* Dead/despawned AI beyond 600 m may be saved as **population counts per region** (`ecosystem`) instead of individuals (see `05_AI.md` §9).
* Add a `migrate(data)` function that upgrades older versions step by step. Version every change.
* Save/load must round-trip: a test saves, loads, saves again and diffs the two JSONs (ignoring float noise < 0.01).

---

## 9. Folder map (new)

```
scripts/animal/            Agent, AnimalBody, FlyerBody, SwimBody, Needs, Command, Lineage
scripts/animal/ai/         AIBrain, considerations, actions, memory, personality, group tactics, ecosystem
scripts/animal/combat/     CombatSystem, AttackDef, grabs, hit zones
scripts/animal/data/       AnimalSpecies, validators, loaders
scripts/animal/world/      WorldState, cells/streaming, terrain2k, water zones, fire, events, regions
scripts/animal/view/       AnimalView, ModelLoader, IK, effects, placeholder builders
scripts/animal/ui/         AnimalHUD, species select, lineage, codex, debug overlay
scripts/animal/input/      PlayerBrain, input map setup, controller glyphs
scripts/animal/humans/     human behaviour set for the shared world
scripts/tests/             headless tests and the perf probe
data/animals/              one .tres per animal
data/world/                regions.json, landmarks.json, spawn_tables.json, events.json
shaders/animal/            new shaders (water2, ocean, lava, snow, burnt ground, scent overlay)
scenes/animal/             scenes listed in §5
docs/animal_life/          this guide + PROGRESS.md + DECISIONS_LOG.md
```

---

## 10. Network-readiness checklist (verify at the end of every phase)
- [ ] No sim code reads `Input` or touches presentation nodes.
- [ ] Player and AI share `AnimalBody` and `Command`.
- [ ] All saved/sent references are uids.
- [ ] All sim randomness uses seeded RNGs.
- [ ] Sim state for any agent can be produced with `agent.to_dict()` and restored with `from_dict()`.
- [ ] Events (not direct calls) tell presentation what happened.
- [ ] The sim can run with presentation disabled (`--headless` test does exactly this).
