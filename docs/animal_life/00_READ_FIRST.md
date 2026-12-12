# PRIMAL VALLEY: ANIMAL LIFE (Build Guide for the Overnight Agent)

> **You are an autonomous coding agent building a new game mode while the owner sleeps.**
> This guide is the single source of truth. Read ALL of it before you change any file.
> Where this guide and your own ideas differ, the guide wins. Where the guide is silent,
> choose the option that is simplest, cheapest at runtime, and easiest to change later,
> and write your choice down in `docs/animal_life/DECISIONS_LOG.md`.

The guide is split into files, read in this order:

| File | What it covers |
|---|---|
| `00_READ_FIRST.md` | (this file) Rules, locked decisions, codebase facts, the night plan |
| `01_ARCHITECTURE.md` | Network-ready simulation layer, brains, bodies, data, saving |
| `02_WORLD.md` | 2 x 2 km map, regions, streaming, water/flooding, weather, disasters, graphics budget |
| `03_ANIMALS.md` | All 13 playable animals and AI-only fauna, with full spec sheets |
| `04_MECHANICS.md` | Signature mechanics (25), weight physics, combat, senses, survival, growth, bloodline |
| `05_AI.md` | The AI brain (the game's main selling point) |
| `06_HUMANS_UI_AUDIO.md` | Humans in the shared world, controls (KBM + controller), camera, HUD, menus, audio |
| `07_PHASES_AND_TESTS.md` | The ordered build phases, acceptance tests, test commands, progress reporting |

---

## 0. The prompt the owner pastes into the agent

```
You are building "Animal Life" mode for the Godot 4.5 game in this repository.
Read every file in docs/animal_life/ in numeric order before touching code.
Follow 07_PHASES_AND_TESTS.md phase by phase, in order. Work on branch
feature/animal-life. Commit after every step whose tests pass. Never break the
existing human survival mode. Log everything in docs/animal_life/PROGRESS.md.
If you are stuck on one step for more than 45 minutes of effort, write down why
in PROGRESS.md, mark it BLOCKED, and move to the next step that does not
depend on it. Do not stop early: keep going through phases until you run out
of time or work. Finish by writing the morning report described in section 8
of 07_PHASES_AND_TESTS.md.
```

---

## 1. Non-negotiable rules ("control freak" rules)

Break none of these. If a rule blocks you, log it as BLOCKED. Do not bend it.

### 1.1 Git
1. Work only on branch `feature/animal-life`. Create it from `main` if it does not exist; if it exists, continue on it.
2. **Never** commit to `main`. **Never** force-push. **Never** rewrite history. **Never** delete branches.
3. Commit after every step in `07_PHASES_AND_TESTS.md` once its tests pass. Message format:
   `animal-life P<phase>.<step>: <what changed in plain English>`
4. Push after every commit (`git push -u origin feature/animal-life`). Retry network failures up to 4 times with a 2/4/8/16 s backoff.
5. Never commit secrets, API keys, tokens, `user://` files, `.godot/` cache, or files over 25 MB.
6. If a step's tests fail and you cannot fix them, revert only that step's uncommitted changes (`git restore`/`git checkout -- <files>`), log BLOCKED, and move on.

### 1.2 Don't break what exists
1. The existing **Human Survival** mode must keep working exactly as now: same controls, same save file, same menus. After every phase, run the human-mode regression test (section 5 of `07_PHASES_AND_TESTS.md`).
2. Do not rename or move existing files unless a step tells you to. Add new code in new folders (see `01_ARCHITECTURE.md` §9).
3. Change existing scripts only where a step says so, and only in a backward-compatible way: add optional parameters, add methods, keep old signatures.
4. The human save is `user://save.json` (version 1). Animal Life uses **separate** save files (`user://animal_save_<slot>.json`). Never touch the human save format.

### 1.3 Tech
1. Godot **4.5.x**, GDScript only. No C#, no GDExtension, no paid or closed plugins, no addons from the Asset Library unless the step names them (none do).
2. **Static typing everywhere** (`var x: float`, `func f(a: int) -> void`). Warnings are bugs.
3. Keep all scenes, resources and data as **text** (`.tscn`, `.tres`, `.gd`, `.json`, `.gdshader`). Binary only for imported art/audio.
4. Every tunable number lives in data (`.tres` or `.json`), never as a magic number in logic. Logic files may hold only defaults that the data overrides.
5. Every new script starts with a `##` doc comment saying what it is for, in plain English.
6. No `get_node("../../..")` chains. Use autoload registries, signals, or exported references.
7. No `await` inside simulation ticks. No timers that depend on frame rate: use the fixed sim tick (`01_ARCHITECTURE.md` §2).
8. No per-frame allocations in hot loops (no new Arrays/Dictionaries per creature per tick). Reuse buffers.
9. Never call `get_tree().get_nodes_in_group()` per tick. Use the spatial grid (`01_ARCHITECTURE.md` §6).

### 1.4 Performance (hard rule from the owner)
Target: **60 fps** on a Lenovo Legion Go 1 (Ryzen Z1 Extreme, 780M iGPU, 16 GB shared RAM), docked to 4K, rendering around 1080p, upscaled with FSR 2.
* Never ship a feature that could drop below **45 fps** without the in-game warning and a log entry in PROGRESS.md.
* Budgets per frame on the target: **sim logic ≤ 3.0 ms**, **AI ≤ 2.0 ms** (inside sim), **physics ≤ 2.0 ms**, **draw calls ≤ 2500**, **visible triangles ≤ 3 M at High, 1.5 M at Low**, **VRAM ≤ 3 GB**.
* You cannot run the real hardware. Use the **perf probe** (`07_PHASES_AND_TESTS.md` §4) to measure CPU time headless, and keep counts (agents, draw calls, triangles) under budget by design.

### 1.5 Assets and legality
1. Free and legal only: **CC0** or **CC BY** (credited). Sources: Sketchfab (check every model's licence), Poly Haven, ambientCG, freesound.org (CC0 preferred), OpenGameArt (CC0/CC BY only).
2. **Never** use a model ripped from a commercial game. Warning signs: "ported", "from <game name>", "ripped", "extracted", game logos, suspiciously AAA quality from a new account. If unsure, don't use it.
3. Record every asset in `CREDITS.md`: name, author, URL, licence, what changed.
4. When no good free animated model exists, build a **placeholder** in code (like `Creature.build_dino_body`) with the **standard skeleton** described in `03_ANIMALS.md` §0, so a real model can be dropped in later. Never block a phase on art.
5. Textures at most 2K, normally 1K. Shrink with the existing GLB rewrite approach in the repo history if needed.
6. Network: the cloud environment allows `api.sketchfab.com`, `api.polyhaven.com`, `dl.polyhaven.org`, `freesound.org`, `cdn.freesound.org`. If a download is blocked, log it and use a placeholder.

### 1.6 Content rules
1. Violence is natural-history style: bites, blood decals and limping are fine. No gore close-ups, dismemberment or torture.
2. **Human children and babies** can be targeted by flyers and predators (owner's request), but: no blood and no visible injury on children. A grab plays a cut-away (camera turns to the tribe's reaction, a scream sound, the flyer leaving). Children never die on screen. The tribe reacts (`06_HUMANS_UI_AUDIO.md` §1.6).
3. No real-world brands, people or game names anywhere in the game.

### 1.7 When you are stuck
1. Re-read the relevant guide section.
2. Search the code (`grep -rn`).
3. Try the simplest version that meets the acceptance test.
4. Still stuck after about 45 minutes of effort: log BLOCKED with the exact error, what you tried, and your best guess. Move to the next step that does not depend on it.
5. Never "fix" a test by deleting or weakening it.

---

## 2. Locked decisions (answers from the owner; don't reopen them)

| # | Topic | Decision |
|---|---|---|
| 1 | How it fits | **One shared world.** New main-menu entry **"Animal Life"** next to the existing human game. In Animal Life, the human tribe lives in the world as NPCs who can hunt you. |
| 2 | Roster | **12 playable animals**, plus a 13th bonus (sabre-cat). Must include **flyers that swoop and grab** smaller animals (human children included, if small enough) and a **crocodile that bursts from water, grabs and drowns** prey. At least **15 more signature mechanics** of that calibre (we have 25, see `04_MECHANICS.md`). |
| 3 | Camera | **Third person by default; V toggles first-person "eyes" view.** |
| 4 | Growth | Hatchling to adult in about **2 real hours** (6 in-game days), 4 stages. |
| 5 | Map | **2 x 2 km**, streamed in 256 m cells. |
| 6 | Regions | **All:** mountains + snow peaks, coast + shallow ocean, savannah + plains, swamp delta + volcano, plus the existing valley/river/forest as the heartland. |
| 7 | Era | **Mostly prehistoric**; 2 to 3 "lost world" Ice Age mammals and birds live mainly in the mountains. |
| 8 | Weight | **Full weight system** (mass drives momentum, knockback, shoving, sinking, swimming, falls, lift limits) **plus limited real physics**: ragdoll-style death tumbles, rockslides, pushed logs. Keep it doable now; it will grow later. |
| 9 | Water | **Dynamic water levels** (floods, flash floods, tides, drought) **plus as much fake-fluid realism as the Legion Go can run**: flow maps, waves, foam, splashes, wakes, underwater fog. No real fluid sim. |
| 10 | Death | **Bloodline.** Breed as an adult, lay eggs or give birth; on death you continue as an offspring with inherited traits. Game over when the line ends. |
| 11 | Combat | **A mix**: body-zone hits and grabs (bite-and-hold, pin, death roll, carry-off) + simple inputs (light / heavy / special) + a light stamina-and-dodge layer. **Moderate difficulty, not hard.** Full **controller and mouse/keyboard** support. |
| 12 | Social | Joining same-species groups depends on many factors (personality, kinship, reputation, hunger, season, rank). AI behaviour is the **main selling point**. Future online servers will be filled with AI. |
| 13 | Online | **Network-ready architecture now**, no networking code tonight. |
| 14 | AI brain | **All of**: personality + memory, utility-AI needs, group tactics + roles, learning + ecosystem, **plus more** (emotions, body language, information-carrying calls, parenting, play, curiosity, AI level-of-detail, debug overlay). |
| 15 | Assets | **Free + placeholders**, standard skeleton slot so bought or commissioned models drop in later. |
| 16 | Humans | **Smart and fragile, and growing over time** into a real rival (more people, better tools, eventually able to bring down big animals). |
| 17 | Senses | **Species-specific** senses (scent trails, water-ripple sense, eagle-eye, wide peripheral, long-range call hearing), with accessibility captions for sound cues. |
| 18 | Progression | **Growth + skills.** Smooth growth, skills trained by use, diet affects growth, adults unlock mating/nesting/challenges. |
| 19 | Disasters | **All:** floods + flash floods, wildfire, volcano + earthquakes, drought + cold snap. |
| 20 | Night plan | **Phased, commit each step**, PROGRESS.md log, never break the human game, write a report when stuck, the next run continues. |
| 21 | HUD | **Minimal HUD with a toggle**, plus a **No HUD** option. Body language shows state. |
| 22 | First playable | **Deinonychus** is the vertical slice. |
| 23 | Delivery | This guide lives in the repo at `docs/animal_life/`. |

---

## 3. Facts about the codebase today (verified)

Use these; don't re-derive them.

* `project.godot`: Godot 4.5, Forward+, main scene `res://scenes/main_menu.tscn`, physics 60 ticks/s, FSR 2 (`scaling_3d/mode=2`, scale 0.5), occlusion culling off. Autoloads: `Game`, `Sfx`, `Settings`, `SaveGame`. Shader globals: `dryness`, `wetness`, `wind_strength`. Physics layers: 1 world, 2 creatures, 3 gatherable, 4 player.
* `scripts/creatures/species.gd` (`class_name Species`, a Resource): body, model, animation names, movement, senses, combat, social, food and fear numbers. One `.tres` per species in `data/species/` (deinonychus, pachycephalosaurus, stegosaurus, triceratops, tyrannosaurus).
* `scripts/creatures/creature.gd` (`class_name Creature extends StaticBody3D`): moves by following terrain height with **no physics**. Has `kind`, `size`, `health`, `noise`, `diet`, `speed`, `heading`, `meat_left`, `crouching`. AI LOD: every frame within 70 m, every 4th frame within 180 m, every 10th beyond; animations off beyond 170 m. `build_model(sp)` loads a GLB, scales it by length, loops idle/walk/run and strips root motion; it falls back to `build_dino_body()` placeholder shapes.
* `scripts/creatures/dino.gd` (`class_name Dino extends Creature`): enum state machine `IDLE, WANDER, GRAZE, ALERT, FLEE, STALK, CHASE, ATTACK, DEFEND, EAT, RETURN, SLEEP, REST`; senses in `_sense()`; group array with `group[0]` as leader; `_think_herbivore()`, `_think_carnivore()`, `_flank_point()`.
* `scripts/creatures/human.gd` (`HumanNPC`): tribe members and strangers with jobs and panic, built from code shapes.
* `scripts/creatures/pterosaur.gd`: ambient circling flyers (not hittable).
* `scripts/autoload/game.gd`: global state. `creatures` array (everything the AI perceives), `carcasses`, `wind_dir`, `rain`, `weather`, `time_of_day`, `day`, `DAY_LENGTH = 1200`, `SEASON_LENGTH = 6`, `emit_noise()`, `footstep()`, `register()/unregister()`, `in_safe_zone()`, `fire_near()`.
* `scripts/world/valley_terrain.gd` (`ValleyTerrain`): procedural heightmap, `SIZE = 768`, `CELLS = 512` (1.5 m), chunks of 64 cells, river along z, `get_height()`, `get_normal()`, `water_level(z)`, `is_in_water()`, caves, landmarks, water bodies.
* `scripts/world/spawner.gd`: hard-coded group list, respawn every 90 s out of sight, 6 ambient pterosaurs.
* `scripts/autoload/save_game.gd`: JSON save v1 at `user://save.json`, autosave every 300 s.
* Models in `assets/models/`: `raptor.glb`, `trex.glb` (run anim only, see known weakness), `trike.glb`, `stego.glb`, `pachy.glb`, `ptera.glb`. Sounds: 24 `.ogg` in `assets/sounds/`.
* The owner can't code. `CLAUDE.md` asks that every change ends with plain-English test steps. You will put those in the morning report.

---

## 4. What "done" means for the whole project (the vision)

A player opens **Animal Life**, picks one of 13 animals, hatches (or is born) into a 2 x 2 km living prehistoric world, and survives to adulthood while hundreds of AI animals and a human tribe live believable lives around them. Rivers flood, fires sweep the savannah, the volcano rumbles, flyers snatch the small, crocodiles take the careless at the water's edge. The player finds a group or goes it alone, grows, fights, mates, nests, and continues as their offspring when they die. The AI is so lifelike that players tell stories about individual animals that remembered them.

Tonight's run will not finish all of this. The phases in `07_PHASES_AND_TESTS.md` are ordered so that **every completed phase leaves a playable game**.

---

## 5. Glossary

* **Agent:** any simulated animal or human (AI or player-controlled).
* **Brain:** decides what an agent wants to do and outputs a `Command`. `PlayerBrain` reads input; `AIBrain` reads the world.
* **Body:** executes `Command`s: movement, physics, animation, attacks.
* **Sim tick:** fixed 20 Hz simulation step (§2 of architecture).
* **Stage:** growth stage: hatchling, juvenile, sub-adult, adult.
* **Group:** herd, pack, pod, flock or tribe.
* **Zone (water):** a basin with its own dynamic water height.
* **Cell (world):** a 256 m x 256 m streamed square of the map.
* **LOD tier (AI):** how often and how deeply an agent thinks, based on distance to the nearest player.
