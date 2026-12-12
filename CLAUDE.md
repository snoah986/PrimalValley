# Project: Dino-era human survival game (working title: PRIMAL VALLEY)

## Who I am
- I can't code. Do all the coding, and after every change tell me exactly how to test it in Godot (which scene to open, what to press, what I should see).
- Keep explanations short and in plain English.
- After each feature that works, remind me to commit with git.

## Tech
- Engine: Godot 4 (latest stable), GDScript only, Forward+ renderer.
- Hardware: Lenovo Legion Go 1 (Ryzen Z1 Extreme, integrated 780M graphics, 16 GB shared RAM), docked to a 4K monitor.
- Input: keyboard + mouse.
- Performance is a hard rule: target 60 fps. Render internally at about 1080p or lower and upscale to 4K with FSR 2. Use LODs, occlusion culling, MultiMesh for foliage, and limited dynamic shadows. Never add a feature that drops below 45 fps without telling me first.
- Keep scenes, scripts and data as text (.tscn, .gd, .tres) so you can edit them directly.

## The game
- First-person. A modern-feeling human dropped into a dinosaur-era valley.
- Setting: mostly grounded and scientifically plausible, with "lost world" freedom to mix species from different periods.
- World: one small, dense valley (about 300 m x 600 m, user's choice: small and full of life beats big and empty) with river, forest, plains, cliffs and caves.
- Structure: sandbox with milestone goals (e.g. first fire, first shelter, tribe of 5, survive the dry season).
- Survival: moderate. Hunger, thirst, health and stamina. Forgiving, not brutal.
- Tribe: recruit other humans and assign jobs (gather, hunt, guard, build).
- Death: you continue as any adult tribe member you choose. If the tribe is gone, game over.

## Dinosaur AI (core feature)
- Food chain: predators hunt herbivores and each other without the player.
- Herds and packs: herbivores herd, raptor packs flank.
- Senses: sight cones, hearing radius (player noise level) and smell carried by the wind. Stealth matters.
- Territory: nests and lairs that dinosaurs defend.
- Build the AI as simple state machines (idle, wander, graze, alert, flee, stalk, chase, attack, defend nest). Keep it cheap: update far-away dinosaurs less often.

## Terror system (signature feature)
The first face-to-face sight of a large dinosaur should cause real dread:
- Freeze and tremble: brief movement lock or slowdown, heartbeat, heavy breathing, tunnel vision and blur.
- Scale and sound: ground-shaking footsteps, camera shake scaled by size and distance, low roars.
- Fear meter: builds with proximity, size and line of sight. High fear hurts aim, stamina and noise (panicked breathing gives you away). It fades slowly when safe, and familiarity with a species reduces it a little over time.
- Tribe panic: tribe members can freeze, scream or scatter based on their own fear.

## Assets
- Free only: Sketchfab (check each model's licence and record credits in CREDITS.md), Poly Haven, Quixel Megascans via Fab, freesound.org.
- Build every feature with placeholder shapes first, then swap in real models.

## Build order (one slice at a time; don't jump ahead)
1. First-person movement on test terrain, with FSR and an fps counter
2. Hunger, thirst, stamina, health, and a day/night cycle
3. One herbivore with wander, graze and flee
4. One predator with senses (sight, hearing, smell) and stalk/chase/attack
5. Terror system and fear meter
6. Gathering, crafting (stone tools, spear, fire), inventory
7. Shelter and camp
8. Tribe members with jobs and panic behaviour
9. Death leading to playing as a tribe member
10. Herds, packs, food chain, territory
11. Milestone goals
12. Real valley terrain, real assets, performance pass

## Progress (status notes for future sessions)
- Slices 1-11 built with placeholder shapes and tested headlessly in Godot 4.5.1.
- Slice 12 partly done. Valley shrunk on user request to ~300 m x 600 m (denser, less empty); procedural, stands in for a hand-crafted one. Ground/bark/rock use Poly Haven CC0 textures (assets/textures). Plants/rocks are lightweight procedural meshes (scripts/world/proc_mesh.gd) with wind shaders; Poly Haven plant models were too heavy (millions of polys). Graphics presets on F6 (scripts/world/graphics.gd). Still to do: real dinosaur models/sounds (Sketchfab/freesound), baked occluders, a real performance pass on the Legion Go.
- First PC test (1080p screen): 60 fps locked at FSR Performance before the visual upgrade. Game now defaults to FSR Quality on screens 1440p or smaller. After the visual upgrade (v2) the user reports smooth 55-60 fps.
- Repo: github.com/snoah986/PrimalValley (branch main). User pulls updates with `git pull` in C:/Games/PrimalValley (Git Bash).

## Next updates (agreed plan, in this order)
1. DONE - Menus + saving: main menu (scenes/main_menu.tscn, now the start scene), Esc pause menu (in HUD), settings (scripts/autoload/settings.gd -> user://settings.cfg), save/load one slot + 5-min autosave (scripts/autoload/save_game.gd -> user://save.json). Not saved: carcasses, thrown spears, pterosaurs.
2. DONE - More gameplay: torch (slot 5, light, scares small predators, visible at night), waterskin (Q), bandage (B), flint spear (slot 4), meat skewer (needs lit fire); new materials flint (rocks), hide (butchering), bone (Bone Field). Injuries: bleeding + hurt leg (scripts/player/survival.gd). Weather: clear/cloudy/rain/storm (scripts/world/weather.gd) - rain dulls dino hearing/smell, drains fires/torches, wets ground. Landmarks (terrain shapes in valley_terrain.gd, visuals in scripts/world/landmarks.gd): The Falls, Mirror Lake, Lookout Ridge, The Mire (slows you), Bone Field; "Valley explorer" milestone. Herds walk to water to drink.
3. DONE - Real dinosaur models (assets/models/*.glb, CC BY, credited in CREDITS.md). Species .tres files hold model_path, model_yaw and anim_* names; Creature.build_model() scales by skeleton length, loops idle/walk/run, strips root motion, and falls back to placeholder shapes if no model. Edmontosaurus and Dryosaurus were replaced by Stegosaurus herds and Pachycephalosaurus (no clean, original animated models existed; many Sketchfab dinos are rips from commercial games - avoid those). Textures shrunk to 1K with a GLB rewriter. Sketchfab token is saved in the cloud environment (api.sketchfab.com).
4. DONE - Real sounds: 24 CC0 recordings from freesound.org in assets/sounds/*.ogg (credited in CREDITS.md). Sfx loads them over the synthesised fallbacks; looping ones (wind, river, rain, waterfall, crickets, fire, breath) are played only on dedicated players. Heartbeat is still synthesised.
5. DONE - Valley map (N): drawn from the real terrain (river, lake, mire, forest, cliffs) into one small texture, with discovered landmarks, cave mouths, camp, tribe and your position (scripts/ui/valley_map.gd).
6. DONE - Real human bodies in code: tribe members and strangers have a torso, belt, head with hair and face, jointed arms and knees, feet, and swinging arms while walking (scripts/creatures/human.gd). The player's hand and tribe shouts are still simple.
- Cloud environment "PrimalValley" (personal) allows api.polyhaven.com, dl.polyhaven.org, cdn.freesound.org and holds the freesound API key. The Sketchfab token was saved on the Default environment, so re-request it (request_credential, host api.sketchfab.com) if new models are needed.
- Code map: scripts/autoload (Game state, Sfx, Settings, SaveGame), scripts/world (terrain, foliage, day/night, spawner), scripts/creatures (Species data, Creature base, Dino AI, HumanNPC tribe), scripts/player (player, survival, fear, recipes, spear), scripts/structures, scripts/ui (HUD). Dinosaur stats live in data/species/*.tres.

## Animal Life mode (branch feature/animal-life, built overnight)
- A second mode next to the human game: **Animal Life** on the main menu. The build guide is in `docs/animal_life/`, progress and the morning report in `docs/animal_life/PROGRESS.md`, choices in `DECISIONS_LOG.md`.
- One shared world: **Animal Life** is the only main-menu entrance. The start screen offers the human survivor (the existing human game, unchanged, same save) or an animal. The animal side reads the human save for tribe size, camp and day (`SharedWorld`), so both meet the same tribe. A tribesman killed by an animal is removed from `user://save.json` (`SharedWorld.human_died`), so the human side finds one fewer person; every other save key is kept.
- Done: simulation core (fixed 20 Hz tick, `Sim` autoload, spatial grid, events, agent/body/needs/brain), Deinonychus data, playable raptor in the valley (WASD, Shift, Ctrl, V camera, E eat/drink, click attacks, middle-mouse lock-on, Alt dodge, Space jump, Tab status, H HUD, Esc pause + Save), carcasses that rot, combat with zones/armour/knockback/pin, perception (sight/hearing/smell), death -> hatchling at the den, Animal Life save slots.
- AI: `AIBrain` scores flee, hunt, drink, graze, rest, join and wander from needs, personality and `Beliefs` (decaying memory of animals, water, danger). `AIScheduler` gives near animals full thinking and far ones coarser thinking inside a think budget. T-rex, Triceratops, Stegosaurus and Pachycephalosaurus live in the valley.
- Not done: eating carcasses and stalking by AI, shade and shelter, groups, growth, bloodline, the 2 km world, flyers, crocs, the other 10 animals (greyed out in species select). Next step is P5.5 in `07_PHASES_AND_TESTS.md`.
- Tests: `godot --headless --path . res://scenes/tests/test_runner.tscn -- --only=all` (20 tests, human mode included). Engine used: `C:/Users/Admin/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.
