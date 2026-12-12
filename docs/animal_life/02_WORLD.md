# 02: World (2 x 2 km map, water, weather, disasters, look)

---

## 1. Map layout (2048 m x 2048 m, origin at centre, +Z = south, +X = east)

```
 N   x=-1024                         x=0                          x=+1024
z=-1024 ┌───────────────────────────────────────────────────────────────┐
        │  SNOW PEAKS        ▲▲▲  MOUNTAINS (north + north-west)  ▲▲▲    │
        │  glacier tongue, ice lake, high passes, sabre-cat caves       │
        │        ▲▲ alpine meadow ▲▲      THE FALLS (source)    ▲▲      │
        │  ┌─────────────┐   cold conifer forest     │              ▲ VOLCANO
        │  │ HIGH FOREST │  (dense, dark, misty)     │ river          (NE)  │
        │  └─────────────┘                           │          lava field  │
        │      FOREST HEARTLAND  (the original valley, scaled + kept)    │
        │   Raptor Cave(W)   Lookout Ridge   T-rex lair    hot springs   │
        │   THE MIRE ~~~~       │ river │             ash slopes         │
z=0     │ ───────────── SAVANNAH + PLAINS (centre-south, huge) ──────────│
        │  Bone Field   tall grass  acacia-like trees  Mirror Lake       │
        │  gullies (flash floods)    termite-like mounds   kopjes (rocks)│
        │          │ river widens                                        │
        │   ~~~~~ SWAMP DELTA (south-west): mangroves, channels ~~~~~~   │
        │   ~~~ croc country ~~~  islands  reed beds   │ COASTAL DUNES   │
        │ ═══════ BEACH + TIDE POOLS + CLIFFS (south edge) ══════════════│
z=+1024 │ ≈≈≈≈≈≈≈≈≈≈≈≈≈≈≈ SHALLOW SEA → REEF SHELF → DEEP DROP ≈≈≈≈≈≈≈≈≈│
        └───────────────────────────────────────────────────────────────┘
```

The playable land ends at about z = +880 (beach). Sea extends to z = +1024; beyond the reef
drop-off (z ≈ +960) is **deep water**: mosasaur territory, strong current, and an invisible soft
boundary that pushes swimmers back with a "the current is too strong" message.
Mountains at the north and the east and west edges are the natural walls; peaks are unclimbable
(slope > 55°) except at named passes.

### 1.1 Regions (put these in `data/world/regions.json`)

| Region | Approx area | Ground / plants | Fauna (AI spawns) | Hazards and features |
|---|---|---|---|---|
| **Snow peaks** | N edge, 1800 m x 250 m | snow, ice, scree; bare | sabre-cat (rare), mountain goats-like "Ice Age caprids" (prey), giant condor-like bird (scavenger) | cold exposure, thin ice over the ice lake, avalanches/rockslides, blizzards in cold snaps |
| **Mountains / alpine meadow** | N and NW, 1400 m x 300 m | short grass, flowers, boulders, pine | Pachycephalosaurus herds (summer), sabre-cats, caprids | rockslides on quake, ledges (fall damage), caves (dens), passes |
| **Cold high forest** | NW | tall conifers, moss, fog | Deinonychus pack 2, Compsognathus, small mammals | low visibility, fog banks at dawn |
| **Forest heartland** | N-centre, 900 m x 700 m | the original valley biome, scaled | T-rex, Deinonychus pack 1, Stegosaurus, Triceratops, human tribe camp, Parasaurolophus | caves, Lookout Ridge, The Mire (mud) |
| **Volcano + ash slopes** | NE, 600 m x 600 m | black rock, ash, sparse ferns, hot springs, sulphur vents | few; Ankylosaurus grazes the ash ferns; Quetzalcoatlus rides thermals | heat, toxic gas pockets near vents (damage over time), lava channels in eruptions, earthquakes, ash fall |
| **Savannah + plains** | centre-south, 1600 m x 600 m | tall grass, scrub, lone trees, kopjes (rock outcrops) | big herds: Triceratops, Parasaurolophus, Brachiosaurus (light woodland edge), Pachy; T-rex hunts here; Quetzalcoatlus stalks on foot | long sight lines, grass fires in dry season, gullies (flash floods), stampedes |
| **Mirror Lake** | inside savannah | open water, shore mud | herds drink; Deinosuchus #2 | crocodile ambush at drinking spots |
| **Swamp delta** | SW, 800 m x 400 m | mangrove-like trees, reeds, channels, mud islands | Deinosuchus (main population), Parasaurolophus wading, Compsognathus, fish, turtles | deep mud (mass-based sinking), floods first here, poor footing, ambushes from water |
| **Coastal dunes + beach** | S, full width | sand, dune grass, driftwood, tide pools, sea cliffs (SE) | Pteranodon colony on sea cliffs, sea turtles nest on beach, Compsognathus scavenge, washed-up carcasses | tides cover the lower beach; rogue waves in storms; cliff falls |
| **Shallow sea + reef shelf** | S | sand, seagrass, reef | fish shoals (Pteranodon food), sea turtles, mosasaur in deep water beyond the reef (comes to the shelf edge) | breath, currents, mosasaur breach attacks near the drop |

### 1.2 Landmarks (`data/world/landmarks.json`)
Keep the five originals (The Falls, Mirror Lake, Lookout Ridge, The Mire, Bone Field) at proportionally the same places in the heartland, and add:
**The Smoking Crown** (volcano crater rim), **Glass Tarn** (frozen ice lake), **Sabre Pass** (mountain pass with a den), **Old Giants' Walk** (sauropod migration trail across the savannah, visible worn path), **Kopje Throne** (big rock outcrop with a view), **Drowned Forest** (dead trees standing in the delta), **Rookery Cliffs** (Pteranodon colony), **Turtle Strand** (nesting beach), **Shipwreck-free "Whale Bones"**: a beached marine reptile skeleton, **Hot Springs** (warmth in cold snaps, heals slowly), **The Gullies** (flash flood canyon network).
Each landmark: discovery radius, codex entry, optional milestone ("Valley explorer" becomes "Wanderer": find 10 of 16).

---

## 2. Terrain technology at 2 km

* **Heightmap:** 2049 x 2049 samples at **1 m** spacing (~16 MB as float32). Generated **deterministically from the seed** in code: base noise + region masks + carved features (river spline, gullies, lake basins, volcano cone, peaks, beach slope, dunes). Generate in a background `WorkerThreadPool` task at load with a progress bar. Cache to `user://terrain_<seed>_<version>.bin` (raw `PackedFloat32Array` bytes) so later loads are instant.
* **Region/splat map:** 512 x 512 (4 m) byte map of region ids + a second map of ground type (grass, dirt, sand, mud, rock, snow, ash, scree). Used by the terrain shader, footsteps, sinking, foliage and AI.
* **Streaming cells:** 8 x 8 cells of 256 m. Each cell has a terrain mesh at **3 LODs** (2 m, 8 m, 32 m vertex spacing), with skirts to hide cracks. Cells within 300 m of the camera: LOD0; within 700 m: LOD1; else LOD2. Build cell meshes in worker threads; attach on the main thread at most 1 cell per frame.
* **Collision:** `HeightMapShape3D` per cell, but only for the **3 x 3 cells around the player** (and around any physics events). AI uses `WorldState.height_at(x, z)` (bilinear sample of the array), never physics.
* **Foliage:** reuse the chunked MultiMesh approach (`scripts/world/foliage.gd`, `proc_mesh.gd`) with chunks of 64 m and per-type draw distance (grass 55 m, ferns/shrubs 90 m, trees 600 m with an impostor billboard beyond 250 m). Density from region + slope + water distance + season. Burnt cells (wildfire) switch to burnt variants, then regrow over 3 to 6 in-game days.
* **Occlusion:** bake `OccluderInstance3D` boxes for mountains and big rocks per cell (generated from the heightmap: one box per ridge segment). Enable `occlusion_culling/use_occlusion_culling=true` only after measuring that it helps (log the result).
* **Navigation:** no navmesh. Agents use steering + a **coarse cost grid** (8 m, 256 x 256 bytes): slope, water depth, cliffs, mud, fire. For long trips (migration, return home), run A* on this grid in a worker thread, at most 4 path requests per tick, cached by (start cell, goal cell).

---

## 3. Water system (dynamic levels + fake-fluid looks)

### 3.1 Data
* **Water zones** (`data/world/water_zones.json`): river segments (upper, middle, lower, delta channels), Mirror Lake, The Mire, Glass Tarn, hot springs, sea. Each zone: polygon/spline, `base_level`, `min_level` (drought), `max_level` (flood), `level` (current), `flow` vector field ref, `temperature`, `drinkable`, `salt` (sea is not drinkable).
* **River** is a spline with width and depth per point; flow direction follows the spline; speed 0.5 to 3 m/s (faster in gullies and at the falls, faster in floods).

### 3.2 Behaviour (sim, 1 Hz is enough)
* **Rain → rising water:** each zone has a `catchment` value. Level rises by `rain * catchment * dt` and drains by `drain_rate * dt`, clamped to `[min_level, max_level]`. Upstream zones push into downstream zones with a delay (a flood wave travels down the river over ~2 to 4 minutes).
* **Dry season:** `base_level` falls linearly to `min_level` by the end of the dry season; small pools (marked `ephemeral`) dry out completely. Animals crowd the remaining water (see AI: water is a contested resource).
* **Tides:** sea level follows a sine with period **one in-game day / 2** (two tides per day), amplitude 1.2 m; storm surge adds up to +1.5 m. The lower beach and tide pools flood and drain; turtle eggs below the high-tide line are lost.
* **Flash floods:** in `The Gullies` and marked gully splines: when rain > 0.7 for 60+ s, a flood **front** travels down the gully at 6 to 10 m/s with a 1.5 to 3 m wall of water. Warning: a distant roar sound 15 s before, rumble/camera shake, birds take off. Agents caught in the front are swept (see §3.4).
* **Floods:** river zones above `flood_threshold` spill: low ground (from a precomputed "flood depth" map = level minus terrain height) becomes shallow water. Effects: nests and eggs in flooded cells are destroyed after 20 s underwater; carcasses float downstream; small animals get swept; scent trails are wiped; ground becomes mud after the water recedes (mud lingers 1 in-game day).

### 3.3 Water physics for agents (in `AnimalBody`)
* `depth = water_level - ground_height` at the agent's position.
* `wade` when `depth > 0.25 * hip_height`: speed × `lerp(1, 0.4, depth/hip)`, noise +splash.
* `swim` when `depth > 1.1 * hip_height` (or for swimmers, as soon as depth > 0.5 m): switch to swim locomotion, speed = `swim_speed`, stamina drain × (2 - swim_ability), breath used only when the head is underwater (diving or exhausted).
* **Buoyancy and weight:** heavy animals with low swim ability (Ankylosaurus, Stegosaurus) can wade deep but **sink** if depth > 1.6 × hip: they walk on the bottom, using breath. Brachiosaurus can wade very deep (neck is a snorkel).
* **Current:** in moving water, add `flow * (1 - mass_resistance)` to velocity, where `mass_resistance = clamp(mass / (mass + 2000), 0, 0.95)`. A T-rex shrugs off a flood; a Compsognathus is carried away.
* **Drowning:** `breath` falls while the head is under water; at 0 the agent takes `5% max_health/s`. Grabbed-and-held-under prey (croc) loses breath **3× faster** (panic).

### 3.4 Being swept
If `current_speed * (1 - mass_resistance) > own_swim_speed * 0.8`, the agent is **swept**: control reduced to 25%, tumbled downstream, takes small impact damage at bends, ends in an eddy/bank. Player gets a screen-edge warning and the camera rolls slightly.

### 3.5 Looks (presentation only)
* New shader `shaders/animal/water2.gdshader`: two scrolling normal maps along a **flow map** (baked from the spline: direction + speed per texel), depth-based colour (shallow tint → deep tint via screen depth), **shoreline foam** from depth difference, **rain ripples** (procedural ring normals scaled by `Game.rain`), Fresnel reflection of the sky (no SSR on Low/Medium, SSR on High only for water), cheap refraction (screen UV offset by normal).
* **Ocean:** `shaders/animal/ocean.gdshader` with **3 Gerstner waves** in the vertex shader on a camera-following grid mesh (LOD rings), amplitude scaled by weather, foam on wave crests, shore break foam where depth < 1 m. The same wave function is evaluated in GDScript for buoyancy so floating things bob correctly.
* **Waterfall:** keep `waterfall.gdshader`; add a mist GPUParticles3D (≤ 200 particles) and spray at the plunge pool.
* **Splashes and wakes:** pooled GPUParticles3D emitters (max 16 active) for entering water, attacks, death rolls, flyer dives. Wakes are a decal-like trail mesh behind swimmers (max 8).
* **Underwater:** when the camera is below the surface: blue-green fog, caustic light texture projected on the ground (one `Decal` following the camera), muffled audio (low-pass bus effect), surface seen from below.
* **Flood water** reuses `water2` with a brown silty tint and floating debris (MultiMesh of sticks/leaves moving along the flow).
* Budget: water must cost ≤ 1.5 ms GPU at Medium. On Low, disable refraction and use a single normal map.

---

## 4. Time, seasons, weather

* Keep `DAY_LENGTH = 1200 s`, 6 wet + 6 dry days (12-day year). Growth to adult ≈ 6 days, so a player sees one wet and one dry season while growing.
* **Temperature model** (sim): `air_temp = base_by_region + day_night_swing + season_offset + altitude_lapse (-6.5 °C per 1000 m) + weather_offset`. Snow peaks −10 to 0 °C, savannah 20 to 38 °C, volcano slopes +5 °C, hot springs 35 °C locally, sea breeze cools the coast.
* Weather states: clear, cloudy, fog (dawn, forests and delta), rain, thunderstorm, **heatwave** (dry season), **blizzard** (cold snap, mountains), **ash fall** (after eruptions). Change every 2 to 4 minutes with season-weighted Markov transitions (table in `data/world/weather.json`). Weather can differ by region: the mountains snow while the savannah rains.
* Wind: keep `Game.wind_dir` drifting; strength 0 to 1; gusts. Wind carries scent, fire and ash.
* Lightning strikes (storms): random point, prefers high ground and lone trees; can ignite fires in dry conditions; strikes within 30 m of an agent cause stun (2 s) and fear; a direct hit (rare, 1 in 2000 per storm per exposed agent on peaks) does 60% damage.

---

## 5. Disasters and world events (`data/world/events.json`)

Each event: trigger conditions, warning signs (both visual and audio, and readable by AI as "danger" stimuli), effects, duration, cooldown, save state.

| Event | Trigger | Warning signs | Effects | AI reaction |
|---|---|---|---|---|
| **River flood** | sustained rain in wet season | water rising, louder river, debris | §3.2 | herds move to high ground; crocs follow the flood into new areas; nests relocated by parents if possible |
| **Flash flood** | heavy rain + gully | roar 15 s before, shaking, birds flee | §3.2 wall of water | animals in gullies climb out; smart ones avoid gullies during rain (learned) |
| **Wildfire** | lightning or lava in dry season (also very rarely a human campfire) | smoke column visible 1 km away, smell of smoke carried on the wind, glowing horizon at night | fire spreads on a **4 m fire grid** by fuel (grass fast, forest slower, rock/sand/water none), wind direction and slope (uphill faster). Burning cells: damage 15/s to agents inside, smoke reduces sight and smell. Burnt cells: black ground, then green regrowth that herbivores love (grazing bonus ×1.5 for 3 days). | stampede away from fire, downwind; predators wait at the fire edge to ambush fleeing prey; humans flee to water; Compsognathus and the giant bird pick at burnt carcasses |
| **Earthquake** | random, 1 to 2 per season, more after volcanic activity | tremor rumble 3 s before, birds flee, water ripples | camera shake, agents may stumble (mass-based), rockslides on marked slopes (physics boulders, §6 in mechanics), cave-ins block a cave mouth for a day, trees fall (physics logs that become obstacles/bridges) | panic run to open ground; burrowers stay underground |
| **Volcanic activity** | build-up over the season; **one eruption per dry season** at most, around day 10 to 11 | rumbles, steam, smell of sulphur, quakes increase, animals leave the NE | lava flows down **predefined channels** (2 to 3 baked spline channels, never random), igniting fires; ash fall over half the map for one in-game day: sight −40%, smell −50%, a lung irritation stat for agents caught in heavy ash; bombs (rare falling rocks) near the cone | mass migration away from the NE; lava is impassable; afterwards ash fertilises regrowth (+food) |
| **Drought** | late dry season | pools shrink day by day | ephemeral pools vanish, river level min, plants yellow and give less food, thirst ×1.5 | "last water" hotspots: tension, crocs crowded, predators camp at water; herds trek to the lake and delta |
| **Cold snap / blizzard** | random in the wet season, mountains | sky darkens, temperature drops, wind howls | mountains −15 °C, snow cover expands downhill, glass tarn freezes thicker; body temperature drains; sight 30 m | mountain animals migrate down to the forest and valley (prey moves, so predators follow); sabre-cats appear lower |
| **Heatwave** | dry season | heat haze shader, cicada sound | body temp rises in the open; activity costs more; animals rest in shade at midday (siesta) | AI shifts activity to dawn/dusk; crowds at water and shade |
| **Mass migration** | season change | herds gather and call | sauropods and Parasaurolophus walk "Old Giants' Walk" between savannah and delta | predators follow and ambush at river crossings (big set-piece moment) |
| **Beaching / washed-up carcass** | storms at sea | gulls (pterosaurs) circling the beach | a big marine reptile carcass appears on the beach: huge food source | scavenger rush: crocs, T-rex, Compsognathus, Quetzalcoatlus, humans all converge; fights over it |

Every event posts a world message to the player when witnessed ("Smoke on the horizon..."), and an entry in the codex ("Events survived").

---

## 6. Looking as realistic as possible without lag

Owner priority: **"as realistic as possible, without lag."** Apply in this order (cheapest realism first):

1. **Lighting and atmosphere:** physically-based sky (keep `sky.gdshader` or switch to `PhysicalSkyMaterial`), volumetric fog **only on High** (fog density by region: delta mist, forest fog, ash), height fog on Low/Medium. SDFGI **off** (too heavy for the 780M). Use one directional light with 2 to 3 shadow cascades (`shadow distance 50/90/130 m` for Low/Medium/High), ReflectionProbes baked per region (static), SSAO half-size on Medium/High, glow on Medium/High, tonemap ACES/AgX, auto-exposure on (lower strength).
2. **Materials:** PBR textures from Poly Haven/ambientCG (1K, 2K only for terrain macro), terrain triplanar only on steep slopes, detail normal maps near the camera, **wetness** (existing shader global) darkens and adds gloss, **snow** coverage global by altitude + season, **ash** coverage global after eruptions, **dryness** yellows grass.
3. **Animals:** subsurface-ish skin (wrap lighting in shader), wetness on animals after swimming/rain (gloss + darker for 60 s), mud and blood decals on animals (up to 4 per animal, fade over time), breath fog in cold air (small particles), eye shine at night (emissive eye reflection on predators).
4. **Motion:** foot IK on slopes (`SkeletonIK3D` or the 4.5 `LookAtModifier3D`/`TwoBoneIK` equivalent available, only within 40 m), spine bend to terrain normal, head look-at towards targets (within 60 m), tail physics via simple spring chain (within 40 m), procedural breathing scale on the chest. Animation blending via `AnimationTree` blend spaces (idle→walk→trot→run by speed) for agents within 80 m; beyond, plain `AnimationPlayer` loops; beyond 170 m, no animation; beyond 400 m, no view.
5. **Effects:** dust puffs from big footsteps (pooled), grass bending around agents (pass up to 16 nearest agent positions to the grass shader as a uniform array), footprint decals (last 64 near the player), trampled grass trails along migration paths (baked into the splat map over time).
6. **Graphics presets:** extend `scripts/world/graphics.gd` with an Animal Life version: Low / Medium / High / **Ultra (desktop GPUs only, warns on Legion Go)**. Every expensive feature listed above has a toggle tied to the preset.

**Never:** real-time GI (SDFGI/VoxelGI) by default, per-agent shadow-casting lights, more than 2 shadow-casting lights, MSAA (use FSR + TAA from FSR2), screen-space reflections on Low/Medium, transparent overdraw piles (limit particle counts).
