# 06: Humans in the shared world, controls, camera, HUD, menus, audio

---

## 1. Humans (smart and fragile, growing into a rival)

### 1.1 Who they are
One tribe (start 8 to 12 people: adults, children, 1 to 2 babies carried by adults) with a camp in the forest heartland near water (reuse the human-mode art: `human.gd` body building, campfire, shelter, stockpile visuals). A second small band can appear later (tribe split when big).

### 1.2 Agents
Humans are `Agent`s with `species = human` (`data/animals/human.tres`, `ai_only = true`): 70 kg adult (child 25 kg, baby 6 kg carried), walk 1.4, run 6, sprint 7.5 for 12 s, swim 0.6, climb 0.5 (trees!), sight 80 m, hearing 40 m, smell 15 m, health 100, terror_rating 0.15 (0.4 with fire at night for animals that fear fire).

### 1.3 Behaviour set (utility actions)
Gather (plants, wood, fibre, berries), Fish (spears at the falls/river pools, traps in shallows), Hunt (group of 2 to 4 hunters with spears: small and medium prey, scavenge kills by driving off small predators with fire and shouting), Guard camp (fires at night, torches, watch posts), Build (shelters, fences/palisade, fire pits, **traps** (pit traps on trails, snares for small animals)), Care (children stay near adults; adults carry babies), Flee (to trees, caves, water, or the camp fire), Signal (shouts that alert the whole tribe), Revenge (track an animal that killed a member: memory), Avoid (big animals' known areas), Trade? (no, single tribe).

### 1.4 Tools and tactics
Fire (torches scare most animals unless they are starving or very bold; burning spears in later eras), thrown spears (damage 30 to 70 depending on era), spear walls (group bracing: charging animals take damage), climbing trees to escape, hiding in caves too small for big predators, poisoned bait (late), pit traps (break legs of medium animals), noise drives (banging and shouting to herd prey into traps).

### 1.5 Growth over time (owner: humans also become an apex threat)
Tribe **era** advances by **days survived** and **successes** (food stored, hunts won), stepping up roughly every 3 to 4 in-game days if the tribe is doing well:
| Era | Population | Tools | Behaviour |
|---|---|---|---|
| 1 Survivors | 8 to 12 | stone spears, torches, fire | avoid big animals, hunt small prey, gather |
| 2 Hunters | 12 to 18 | flint spears, traps, fences | group hunts of medium herbivores, drive raptors off kills, fish runs |
| 3 Warriors | 18 to 25 | fire spears, palisade, pit traps, bola | hunt juveniles of big species, kill raptors that threaten the camp, burn grass to drive herds (they can start wildfires!) |
| 4 Rivals | 25 to 35 | everything + organised big-game hunts | can bring down a lone adult T-rex or Triceratops with traps + fire + many spears; claim territory; expand camp |
Era also drops: starvation, attacks, disasters can set the tribe back. Players can **suppress** the tribe (as predators) or leave it alone; the AI tribe reacts with fear or revenge. Cap population for performance.

### 1.6 Children and babies (content rules apply, see `00` §1.6)
* Children play near camp, gather berries close by, follow adults; babies are carried. If an adult carrying a baby panics and drops it (fear check), the baby is placed on the ground (a basket); adults try to recover it.
* Flyers (Quetzal) and predators may target children (`prey_value` high, risk low, unless adults are near: adults' group defence raises risk a lot). A successful grab plays the cut-away: no blood, no on-screen death, a scream, a tribe reaction (mourning near the campfire, then **revenge and fortification**: more fires, sentries, nets/roof covers against flyers).
* Players can choose not to: no mechanic forces it.

### 1.7 Humans vs animals
They hunt Pachy, Parasaur juveniles, comps, fish, eggs; avoid big animals early; fight raptors at camp; use fire against everything. They react to disasters (flee floods to high ground, wildfires to water). They remember individual animals (a "man-eater" T-rex gets hunted later in era 3 to 4).

---

## 2. Controls (Animal Life; separate actions, prefix `al_`, human-mode bindings untouched)

Add actions in code (like `Game._setup_input()`), in a new `scripts/animal/input/animal_input.gd` that is called only when Animal Life starts. Settings screen gets a **rebinding** page for Animal Life actions (KBM and controller separately) saved in `user://settings.cfg` section `[animal_input]`.

| Action | Keyboard + mouse | Controller (Xbox layout; show PlayStation glyphs if detected) |
|---|---|---|
| Move | WASD | Left stick |
| Look / camera | Mouse | Right stick |
| Sprint (hold) / toggle option | Left Shift | L3 (click) or hold LB setting |
| Low stance / crouch / submerge | Left Ctrl or C | B (toggle) |
| Jump / pounce release / take-off / flap | Space | A |
| Light attack | Left click | RT (tap) |
| Heavy attack (tap) / Grab-hold (hold) | Right click | LT (tap/hold) |
| Special 1 | Q | RB |
| Special 2 | R | LB |
| Dodge | Left Alt (+direction) or double-tap direction | B (tap while moving) — if conflicts with crouch toggle, crouch = hold B, dodge = tap B; make configurable |
| Interact (eat, drink, pick up, drop, nest, groom, climb on) | E | Y |
| Sense mode (toggle) | F | X |
| Call wheel (hold) / quick call | T (hold for wheel), 1 to 4 quick calls: 1 friendly, 2 threat, 3 alarm, 4 mating | D-pad (up friendly, right threat, down alarm, left mating), hold D-pad up = wheel |
| Rest / sleep (hold) | Z | hold Y while still |
| Camera toggle 1st/3rd person | V | R3 (click) |
| Lock-on (hold) | Middle mouse | Hold R3 (if click toggles camera, make lock-on a long-press) |
| Status panel (needs, injuries, skills) | Tab | View/Back |
| Lineage / family panel | J | hold View |
| Map | M | D-pad hold down |
| Codex / milestones | K | from pause menu |
| Pause menu | Esc | Menu/Start |
| HUD mode cycle (Minimal → Full → None) | H | from pause menu |
| Debug overlay (dev only) | F9 | — |
| Existing dev keys kept | F2 render scale, F3 FPS, F4 time ×30, F6 graphics | — |

**Flyer controls (airborne):** mouse/right stick = steer (yaw + pitch), W = speed up (pitch down slightly), S = flare/brake, Space/A = flap (stamina), Shift/L3 = **dive** (fold wings), Ctrl/B = land when near ground, Right click/LT hold = talons ready (grab on contact), release = drop. Auto-level when no input. Optional "assisted flight" setting (default on): keeps altitude above ground ≥ 5 m unless diving.
**Swimming:** Space = surface/up, Ctrl = dive down, croc submerge = low stance.
**Controller:** aim assist on by default, deadzones configurable, vibration (rumble on footsteps of big animals, hits, grabs; toggle), on-screen glyphs swap automatically by last input device.

---

## 3. Camera

* **Third person (default):** `SpringArm3D` with collision, distance scaled by animal size (comp 2.5 m → Brachio 28 m), height offset by stage, shoulder offset option, FOV 70 (setting). Smooth follow with lag proportional to mass (heavy animals feel heavy). Auto-pull-in under canopy and in caves. Look-behind button (hold C on controller? keep it to a setting).
* **First person "eyes" (V):** camera at the head bone with species eye offset; head-bob from the gait; small animals feel tiny, big ones see over trees. Terror effects hit hardest here. Flyers in first person get a gentle horizon-locked camera (motion-sickness setting: reduce roll).
* **Cinematic moments** (short, skippable, never during player control unless the player is grabbed/dead): grabbed by a croc (camera goes underwater), carried by a flyer (camera dangles), being swept by a flood, first sight of a much bigger animal (a slight zoom).
* **Photo mode** (later phase, optional): free camera, time freeze.

---

## 4. HUD (Minimal default, Full, None; H cycles)

* **Minimal (default):** no permanent bars. Small **stat rings** fade in near the bottom-centre for 4 s whenever a need crosses a threshold or changes fast (hunger, thirst, stamina, health, temperature, breath). Hold Tab for all rings + injuries. Directional sound captions (accessibility, on by default). Compass hidden; a wind indicator appears when sense mode is on. Group orders/hints appear as short text lines.
* **Full:** permanent bars (hunger, thirst, stamina, health, energy, temperature, growth %), compass strip with landmarks and calls, wind arrow, noise meter, group list.
* **None:** nothing (except pause menu and critical messages like "Drowning!" shown as a pulsing vignette, no text).
* **Body-language cues in every mode:** limping, panting, shivering, thin body, mud/wet look, blood decals, breathing sound.
* **Status panel (Tab):** needs, injuries (with zone diagram on a silhouette), skills, traits, perks, stage and growth, diet notes.
* **Map (M):** reveal-as-you-explore map drawn from the heightmap (like the existing `valley_map.gd`, scaled up): regions, landmarks, your nest, group members, last-known positions of your offspring, water levels (flood areas tinted), fire areas.
* **Codex (K):** species entries unlocked by sighting (with real-science notes and the lost-world disclaimer), events survived, milestones, lineage history.

---

## 5. Menus
* **Main menu:** add "Animal Life" (keep everything else).
* **Species select:** grid of 13 cards (locked ones show a hint), 3D turntable of the chosen animal with stage slider preview, info (diet, size, difficulty stars: Easy (Trike, Stego, Anky, Parasaur), Medium (Deino, Pachy, Croc, T-rex), Hard (Comp, Ptera, Quetzal, Sabre), Very hard (Brachio hatchling)), start options: sex, colour variant, starting stage (hatchling default; others need "Sandbox" or after unlock), difficulty, world seed (random or typed), save slot.
* **Pause:** Resume, Save, Load, Settings, Controls, Codex, Quit to menu, Quit to desktop. World freezes.
* **Lineage screen:** on death (see `04` §9).
* **Settings additions:** difficulty, HUD mode, captions, camera distance/FOV/shoulder, motion-sickness options, assisted flight, aim assist, controller deadzones and vibration, rebinding, graphics preset + individual toggles, population density (Low/Normal/High: changes tier-0/1 caps, warns about fps).

---

## 6. Audio
* Reuse `Sfx` and the 24 sounds; add per-species vocal sets (calls by type: contact, alarm, threat, mating, distress, juvenile chirps; pitch by stage), footsteps per mass class and ground type (sand, mud, water, snow, rock, grass, leaves), water (river by flow speed, waves, rain on water, splashes, underwater muffle), fire (crackle, roar of a big fire front), wind by altitude, volcano rumbles, thunder distance delay (light → sound delay by distance), flash flood roar, earthquake rumble, ice cracking, mosasaur breach.
* Sources: freesound.org CC0 first. Where nothing fits, synthesise in code like the existing heartbeat (layered filtered noise + pitch envelopes) or **pitch/filter existing recordings** (e.g. bellow pitched down for Brachio infrasound, hiss for croc, growl layered for sabre-cat).
* **Audio budget:** max 32 simultaneous voices, priority by loudness × proximity; far calls are rendered as one "distant calls" bus with reverb. Underwater and low-health low-pass. Big animal infrasound = low-frequency rumble + controller rumble.
* Accessibility: every important sound has a caption type (direction + icon).
