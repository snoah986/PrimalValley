# 03: Animals (13 playable + AI-only fauna)

All numbers are **adult** values unless stated. Stages scale them (see `04_MECHANICS.md` §8).
Put every number in `data/animals/<id>.tres`. Numbers are starting points for tuning, not sacred.

---

## 0. Standard skeleton and model slot

Every animal view uses a **standard bone naming map** so placeholder and real models are interchangeable:

`root, pelvis, spine_1, spine_2, chest, neck_1, neck_2, head, jaw, tail_1..tail_6, l_thigh, l_shin, l_foot, r_thigh, r_shin, r_foot, l_upperarm, l_forearm, l_hand, r_upperarm, r_forearm, r_hand` (+ flyers: `l_wing_1..3`, `r_wing_1..3`; + croc: `tail_1..tail_8`).

* `AnimalSpecies.skeleton_map` maps these names to the real model's bone names. The placeholder builder creates a real `Skeleton3D` with these exact names and simple capsule/box meshes skinned (or attached via `BoneAttachment3D`) to them, so **IK, look-at, hit zones and grabs work on placeholders too**.
* **Required animation roles** (missing ones fall back as listed): `idle` (required), `walk`, `trot` (→walk sped up), `run` (→walk sped up), `sprint` (→run), `swim` (→walk slowed, body lowered), `fly_glide`, `fly_flap`, `dive` (flyers), `attack_light`, `attack_heavy`, `special_1`, `special_2` (→attack), `eat`, `drink` (→eat), `call` (→roar/idle head up), `rest`, `sleep` (→rest), `hurt`, `death`, `limp` (→walk with a procedural hip drop), `crouch_walk` (→walk with body lowered via pelvis offset).
* Known: `trex.glb` has only a run animation. Implement **procedural gait warping**: play run at a reduced `speed_scale` and add procedural pelvis bob reduction so walking reads as walking. Log this as a known weakness until a better model arrives.
* Hit zones (`hit_zones`) are spheres/capsules on bones: `head`, `neck`, `torso`, `belly`, `legs_front`, `legs_back`, `tail`, `wings` (flyers). Each has `armor` and `damage_mult` and an `effect` ("bleed", "limp", "stun", "cripple_wing", "blind_chance").

---

## 1. Roster overview

| # | Animal | Role | Adult mass | Region(s) | Model status |
|---|---|---|---|---|---|
| 1 | **Deinonychus** (first playable) | pack hunter | 75 kg | forest, high forest | have `raptor.glb` |
| 2 | **Tyrannosaurus** | apex predator | 8,000 kg | forest heartland, savannah | have `trex.glb` (run only) |
| 3 | **Triceratops** | armoured defensive herbivore | 7,000 kg | savannah, forest edge | have `trike.glb` |
| 4 | **Stegosaurus** | tail-weapon herbivore | 5,000 kg | forest, river banks | have `stego.glb` |
| 5 | **Pachycephalosaurus** | agile head-butter | 400 kg | mountains (summer), savannah | have `pachy.glb` |
| 6 | **Ankylosaurus** | walking tank | 6,000 kg | volcano slopes, savannah scrub | search / placeholder |
| 7 | **Brachiosaurus** | giant sauropod | 35,000 kg | savannah woodland, delta (migration) | search / placeholder |
| 8 | **Parasaurolophus** | herd duckbill, caller, swimmer | 2,500 kg | savannah, delta, forest edge | search / placeholder |
| 9 | **Compsognathus** | tiny scavenger swarm | 3 kg | everywhere, beach, delta | search / placeholder |
| 10 | **Deinosuchus** | giant crocodilian ambusher | 4,500 kg | delta, river, Mirror Lake | search / placeholder |
| 11 | **Pteranodon** | sea-cliff fishing flyer | 30 kg (6.5 m span) | coast, sea, Rookery Cliffs | have `ptera.glb` |
| 12 | **Quetzalcoatlus** | giant flyer, ground stalker, snatcher | 220 kg (10.5 m span) | savannah, volcano thermals, everywhere | search / placeholder (could scale `ptera.glb` as an interim placeholder with different colours and proportions via bone scaling) |
| 13 | **Sabre-cat** (bonus, "lost world") | mountain ambush predator | 280 kg | mountains, snow peaks, caves | search / placeholder |

**AI-only fauna:** Mosasaurus (deep sea), sea turtles (beach + shallows), fish shoals, Ice Age caprids (mountain prey), giant scavenger bird ("Teratorn-like", mountains/savannah), small mammals (forest floor, burrows), giant dragonflies and insects (ambient), humans (shared world, see `06_HUMANS_UI_AUDIO.md`).

---

## 2. Spec sheet template (every animal follows it)

For each animal below: **Fantasy** · **Body** · **Movement** · **Senses** · **Diet and feeding** · **Attacks and defences** · **Signature mechanics** (numbers refer to `04_MECHANICS.md` §1) · **Social and breeding** · **Weaknesses** · **AI personality ranges** · **Interactions** (who hunts it, who it hunts, special pairings) · **Controls (specials)**.

---

### 2.1 Deinonychus: "the clever pack hunter"
* **Fantasy:** smart, fast, fragile; wins with friends and tactics.
* **Body:** 3.3 m, 0.9 m hip, 75 kg (male 1.1×). Feathered placeholder colour variants (brown, rust, grey, banded). Breath 40 s. Swim 0.5, climb 0.3 (can scramble up fallen logs and rocks ≤ 1.5 m). Comfortable 10 to 35 °C (feathers help in cold).
* **Movement:** walk 2.2, trot 4.5, run 8, sprint 10 m/s for 10 s; turn 270°/s; jump 2 m high / 6 m long. Very responsive (low mass).
* **Senses:** sight 70 m, FOV 160°, night 0.6; hearing 60 m; smell 90 m. **Special: scent trails** (`04 §4`).
* **Diet:** meat, carrion, eggs, small animals; stomach 6 kg; eats 1 kg/s.
* **Attacks:** Light = bite 12 (head/neck zone bonus ×1.3). Heavy = sickle-claw kick 18 + bleed. Special 1 = **Pounce** (#3). Special 2 = **Pack call orders** (#4). Dodge = side hop (0.3 s i-frames-lite: 50% damage reduction, not full invulnerability).
* **Signature:** #3 Pounce & Pin, #4 Pack Orders, #16 Egg thief, #21 Kill stealing (victim of).
* **Social:** packs of 3 to 6 with a leader pair; cave dens; nest = scrape in the den; clutch 3 to 5 eggs, incubation 20 min, both parents guard; juveniles hunt Compsognathus and small mammals.
* **Weaknesses:** low health (90); a T-rex bite kills; Triceratops charge crushes; easily snatched by Quetzalcoatlus as a juvenile.
* **AI traits:** boldness 0.4 to 0.9, aggression 0.5 to 0.9, curiosity 0.5 to 0.9, sociability 0.6 to 1.0, patience 0.3 to 0.8.
* **Interactions:** hunts Pachy, juveniles of everything, humans who stray alone, eggs; mobs a lone Stegosaurus or sub-adult Triceratops with a full pack; flees T-rex, sabre-cat (as rivals of similar niche they fight over kills); follows T-rex at a distance to scavenge.
* **Controls:** RMB hold = aim pounce (arc shown), release = leap; Q = pack order wheel (Hold/Follow/Flank left/Flank right/Attack my target/Retreat).

### 2.2 Tyrannosaurus: "the king"
* **Body:** 12 m, 3.8 m hip, 8,000 kg. Breath 90 s, swim 0.4. Comfortable 5 to 35 °C.
* **Movement:** walk 3, trot 5, run 7.5, burst 9 for 4 s; turn 60°/s (heavy momentum, see weight); no jumping (≤ 0.5 m step-up 1 m).
* **Senses:** sight 110 m, FOV 120° (strong binocular front: targets in the front 55° are detected 1.3× further), night 0.5; hearing 90 m; smell 200 m (best nose in the game). Special: **scent trails** (long range) + **feel footsteps** (big footsteps within 150 m shown as ripples).
* **Diet:** meat, carrion. Stomach 300 kg; eats 25 kg/s; **bone-crunch** gets 20% more food from carcasses and can eat bones (Bone Field nibbles when starving).
* **Attacks:** Light = bite 65 (zone mult). Heavy = **Crush & Shake** (#5): grab ≤ 1,500 kg, shake for 3 s for ×2 damage, then throw. Special 1 = **Roar** (#5b): fear wave in 60 m. Special 2 = shoulder ram (knockback by mass).
* **Signature:** #5 Bone-crush bite, #5b Terror Roar, #21 Kill stealing (bully), #19 Ground shake.
* **Social:** solitary; pairs only in mating season; lair in the forest heartland; nest = mound; clutch 2 to 4; parental care 0.6 (juveniles stay with the mother until sub-adult).
* **Weaknesses:** slow to turn (agile animals circle it), gets out of breath fast in heat, ankylosaur clubs break its legs, Triceratops horns cause deep bleeding, cannot enter small caves or dense thickets (`size` blocks).
* **AI traits:** boldness 0.7 to 1.0, aggression 0.6 to 1.0, patience 0.4 to 0.9.
* **Interactions:** hunts everything ≤ 13 m except healthy adult Brachiosaurus; steals kills; fights other T-rex for territory; humans with fire can drive it off only when it is not starving.

### 2.3 Triceratops: "the tank that charges"
* **Body:** 8.5 m, 2.2 m hip, 7,000 kg. Frill (armour 0.6 on head/neck front), horns. Breath 60 s, swim 0.4.
* **Movement:** walk 2, trot 4, run 6.5 (charge 7.5 for 5 s); turn 70°/s; can't jump.
* **Senses:** sight 50 m, FOV 200°; hearing 60 m; smell 70 m. Special: **peripheral** (detects movement at the edges of view 1.5× further).
* **Diet:** low and mid plants (ferns, cycads, shrubs); stomach 120 kg; grazes 3 kg/s.
* **Attacks:** Light = horn jab 30. Heavy = **Charge** (#6): damage = 45 × (speed/charge speed) × mass factor, knocks down anything under 60% of its mass. Special 1 = **Frill display** (#22 Bluff): intimidation; Special 2 = sweep (swing head sideways, hits two targets).
* **Social:** herds 2 to 8 with a matriarch; nests in a group nesting ground on the savannah; circle defence (#18): adults face outward with juveniles inside.
* **Weaknesses:** blind spot behind; slow to turn; flanks and legs vulnerable to raptor packs; a T-rex attacking from behind wins.
* **Interactions:** hated rival of T-rex; ignores small animals unless they approach the young; drives humans off; tramples Compsognathus.

### 2.4 Stegosaurus: "don't stand behind me"
* **Body:** 9 m, 2.6 m hip, 5,000 kg; plates (armour 0.5 on back), **thagomizer** tail.
* **Movement:** walk 1.8, run 5.5; turn 80°/s; can **pivot on the spot** (fast hind-quarter swing to aim the tail).
* **Senses:** sight 40 m, FOV 220°; hearing 50 m; smell 60 m. Special: **peripheral**.
* **Diet:** low plants only (ferns, horsetails, mosses); stomach 90 kg.
* **Attacks:** Light = tail flick 25. Heavy = **Thagomizer swing** (#7): 40 to 70 (aim by turning; heavy damage at the tail tip, impale wound = long bleed + "spike stuck" slowing the victim). Special 1 = **Plate flush** (#22 Bluff: plates glow red with blood flow (a shader tint), intimidates). Special 2 = rear-brace (stand still, turns faster, ×0.5 knockback).
* **Social:** small herds 2 to 5; no group defence beyond standing ground; nest = scrape.
* **Weaknesses:** slow, low brain = "grudges" short (AI memory decay ×2), belly and neck exposed.
* **Interactions:** T-rex avoids its tail (AI learns after being hit); raptors try to attack the head.

### 2.5 Pachycephalosaurus: "the battering ram"
* **Body:** 4.5 m, 1.4 m hip, 400 kg; dome skull (armour 0.9 head).
* **Movement:** walk 2.5, run 8.5, sprint 9.5 for 8 s; turn 200°/s; jump 1 m; best climber among the big herbivores (climb 0.6, uses mountain ledges).
* **Senses:** sight 70 m, FOV 260°; hearing 70 m; smell 50 m. Special: **peripheral**.
* **Diet:** plants, fruit, seeds, insects (omnivorous nibbler); stomach 15 kg.
* **Attacks:** Light = headbutt 20 (stun 0.5 s on small animals). Heavy = **Charging Ram** (#9): needs a 10 m run-up; 40 dmg + knockdown of anything ≤ 1.5× its mass; can knock raptors off prey. Special 1 = **Dominance clash** (#9b) mini-duel with same species. Special 2 = alarm whistle (herd flees).
* **Social:** herds 3 to 10; seasonal migration: summer mountains, winter savannah; dominance clashes in mating season.
* **Weaknesses:** small, everyone's snack; skittish AI.
* **Interactions:** prey for raptors, T-rex, sabre-cats, Quetzalcoatlus (juveniles); co-herds with Parasaurolophus (they share alarm calls, #11).

### 2.6 Ankylosaurus: "the walking fortress"
* **Body:** 7 m, 1.5 m hip, 6,000 kg; osteoderm armour 0.8 on back/sides/tail; **belly 0.0**; tail club.
* **Movement:** walk 1.6, run 4.5; turn 70°/s; can't jump; heavy (sinks in mud fast, see weight).
* **Senses:** sight 35 m, FOV 200°; hearing 50 m; smell 90 m (good nose for roots and tubers). Special: **dig sense**: smells buried tubers/roots (food source only it and the small mammals can get).
* **Diet:** low plants, roots/tubers (digging), ash ferns; stomach 100 kg.
* **Attacks:** Light = club tap 25. Heavy = **Club smash** (#8): 50 dmg, **leg zone hit = break** (victim limps for 3 min and loses 40% speed; T-rex counter). Special 1 = **Hunker** (#8b): drop flat, belly protected, armour 0.95 everywhere for as long as held (no movement). Special 2 = dig (expose tubers / wallow pit).
* **Social:** solitary or pairs; nest = mound covered with plants.
* **Weaknesses:** **flip vulnerability:** a T-rex (or Triceratops with a well-timed charge from the side) can **flip** a non-hunkered ankylosaur on its back (requires ≥ 1.2× its mass or a side hit at full charge); flipped = belly exposed for up to 6 s or until it rolls back (mash interact).
* **Interactions:** T-rex learns to avoid it unless starving; raptors ignore adults.

### 2.7 Brachiosaurus: "living landscape"
* **Body:** 22 m long, 12 m tall with neck up, 35,000 kg. Breath 120 s; can wade 6 m deep. Largest animal; its feet are hit zones that small animals can bite (minor).
* **Movement:** walk 2, run 4 (only short); turn 25°/s; no jump; enormous momentum (stopping takes 6 m from a run).
* **Senses:** sight 120 m from height (sees over trees), FOV 240°; hearing 100 m; smell 60 m. Special: **infrasound** rumble calls heard 1.5 km by its kind (#11).
* **Diet:** high plants (treetops) only adults can reach; juveniles eat mid plants; stomach 600 kg; eats while walking slowly.
* **Attacks:** Light = stomp 80 on anything under its feet (aim with a ground marker). Heavy = **Tail whip** (#10): 30 dmg + sends small animals flying (physics ragdoll throw). Special 1 = **Rear up** (#10b): stand on hind legs to reach the highest leaves or to slam down (area stomp 120, radius 4 m, ground shake). Special 2 = **Push tree**: topple a dead/marked tree (physics log; creates a bridge across a river or blocks a path).
* **Signature:** #10 Walking landscape: small animals can **shelter under it** (predators avoid attacking prey under a brachiosaur), Compsognathus can **ride** on its back (comp special), its migration path tramples grass permanently.
* **Social:** herds 3 to 8, migrates along Old Giants' Walk between savannah and delta seasonally; lays eggs in a communal sand nest and **leaves** (parental care 0.05): hatchlings must survive alone (hardest start in the game; display that in species select).
* **Weaknesses:** juveniles are prey for everyone; adults vulnerable only to a pack + T-rex team or when sick/old/stuck in mud.
* **Interactions:** humans revere and avoid adults; T-rex hunts juveniles; Quetzalcoatlus snatches hatchlings.

### 2.8 Parasaurolophus: "the voice of the herd"
* **Body:** 9.5 m, 2.6 m hip, 2,500 kg. Breath 120 s, **swim 0.85** (best non-croc swimmer), crest.
* **Movement:** quadruped walk 2.2; switches to **bipedal sprint** 9 m/s for 12 s (fastest big herbivore); turn 120°/s; swim 3 m/s.
* **Senses:** sight 70 m, FOV 240°; hearing 120 m (best ears); smell 70 m. Special: **long-range calls** (#11): hears calls and alarm calls of all herbivores up to 600 m; low "infrasound" contact calls 1 km.
* **Diet:** mid plants, high-ish plants (can rear to 5 m), aquatic plants (delta).
* **Attacks:** Light = kick 15. Heavy = tail slap 20 + knockback. Special 1 = **Herd Alarm** (#11): area alarm that makes all herbivores within 200 m alert (and the AI herd flee). Special 2 = **Escape into water**: dive and swim underwater for up to 60 s, staying hidden from land predators (beware crocs).
* **Social:** big herds 6 to 20, mixed with Pachy; nesting colony in the delta/savannah edge; parental care 0.7 (feeds the young).
* **Weaknesses:** low armour; relies on vigilance and running.
* **Interactions:** prey for T-rex, raptors and crocs at crossings; the "early warning system" of the ecosystem (other species react to its alarm calls).

### 2.9 Compsognathus: "small, fast, everywhere"
* **Body:** 1 m, 0.25 m hip, 3 kg. Breath 20 s, swim 0.3, climb 0.6 (climbs onto logs, rocks and the backs of big sleeping/standing animals).
* **Movement:** walk 1.5, run 8, sprint 9 for 15 s; turn 360°/s; jump 0.8 m.
* **Senses:** sight 40 m, FOV 200°; hearing 50 m; smell 80 m. Special: **scent trails** (carrion only, long range 300 m).
* **Diet:** insects, eggs, carrion, small lizards/mammals, scraps; stomach 0.3 kg (needs to eat often).
* **Attacks:** Light = nip 2 (but bleed on hatchlings). Heavy = **Swarm frenzy** (#12): when 4+ compys attack the same target, damage ×(n/2) and the target's panic rises. Special 1 = **Hitchhike** (#12b): climb onto a large animal (sleeping, grazing or a Brachiosaurus anytime); ride along hidden; jump off. Special 2 = **Snatch & run**: steal a meat chunk from a carcass while bigger animals feed (drop it if hit).
* **Signature:** #12 Swarm, #12b Hitchhike, #16 Egg thief, #13 Scavenger chain.
* **Social:** loose swarms of 4 to 15; nest = burrow-ish scrape under roots; clutch 6 to 10, short incubation (10 min), juveniles independent fast.
* **Weaknesses:** everything eats you (flyers grab you, crocs, raptors, sabre-cats, humans); rain and floods sweep you.
* **AI traits:** curiosity very high, boldness high around carcasses, low elsewhere.

### 2.10 Deinosuchus: "the river's mouth"
* **Body:** 10 m, 1 m hip, 4,500 kg. Breath **30 minutes**. Swim 1.0. Basking: needs warmth (comfortable 22 to 38 °C; **cold makes it sluggish**: speed ×0.6 below 15 °C; it must bask in the sun on banks to warm up, which is when it is vulnerable).
* **Movement:** land: walk 1.2, high-walk 2, **lunge** 6 m/s for 8 m; swim 4, sprint-swim 9 for 4 s; turn on land 50°/s, in water 140°/s.
* **Senses:** sight 50 m (above water), FOV 270°; hearing 40 m; smell 60 m. Special: **ripple sense** (#2c): anything touching or wading in water within 80 m appears as expanding ripples; stronger for heavier/panicking animals. Works at night and underwater.
* **Diet:** meat, fish, carrion; stomach 250 kg; can **store a carcass underwater** (cache) to eat later (rots slower underwater).
* **Attacks:** Light = snap 40. Heavy = **Ambush Lunge** (#2): from submerged stance, explode out of water at prey within 8 m of the shoreline: auto-grab if it hits (target mass ≤ 1.5× own). Special 1 = **Death Roll** (#2b): while gripping, roll: 25 dmg/s, tears limbs zone (cripple), target cannot fight back unless mass > 2× croc. Special 2 = **Drag Under** (#2): pull the grabbed victim into deep water; victim's breath drains 3×; release when the victim drowns (or let go). Stance LOW in water = **submerged**: only eyes and nostrils visible, noise 0.02, sight-detection range against it ×0.2.
* **Signature:** #2 Water ambush, drown & death roll; #2c ripple sense; #20 thermoregulation (basking); #13 carcass cache.
* **Social:** solitary but tolerant at big carcasses (hierarchy by size); females nest in a sand/mound nest near water, guard it and carry hatchlings to water in their mouth (special interact as a parent).
* **Weaknesses:** slow and exposed on land; cold; can be swarmed on land; a T-rex can kill it on land; a Brachiosaurus can stomp it in shallows.
* **Interactions:** ambushes everything that drinks or crosses; humans learn its spots and avoid them (or throw spears from the bank); Compsognathus cleans its leftovers.

### 2.11 Pteranodon: "the fisher of the cliffs"
* **Body:** 6.5 m span, 30 kg. Swim 0.6 (floats; must take off from water by a flapping run, costly). Breath 15 s (dives briefly).
* **Movement:** ground: quadrupedal walk 1.5, run 3 (clumsy, vulnerable). Air: min speed 8, cruise 13, max level 20, dive 30 m/s. Take-off: **standing quad launch** (vault) costs 25% stamina, cliff jump free.
* **Senses:** sight 200 m (eagle-eye zoom while flying), FOV 200°; hearing 40 m; smell 20 m. Special: **eagle eye** (#14b): zoom view highlights fish shoals and small animals.
* **Diet:** fish (primary), small animals ≤ 4 kg (hatchlings, compsognathus, small mammals), carrion bits.
* **Attacks:** Light = beak stab 10. Heavy = **Dive Snatch** (#1): skim/dive grab of a fish or small animal ≤ **6 kg** (carry); heavier than its limit = it just hits and bounces off (both take damage). Special 1 = **Skim fishing**: low pass over water collects fish if a shoal is under you. Special 2 = **Colony mob**: call the colony to mob an intruder at the cliffs (they dive-peck).
* **Signature:** #1 Sky snatch (small class), #14 Thermals and wind, #15 Colony life.
* **Social:** colony on Rookery Cliffs; pair-bonded; clutch 1 to 2 eggs on a cliff ledge; parents feed chicks (bring fish back: parental task).
* **Weaknesses:** helpless on the ground; storms ground it (flight in thunderstorms = random gust tumbles); mosasaur grabs it from the water surface.

### 2.12 Quetzalcoatlus: "death from above (and on foot)"
* **Body:** 10.5 m span, 5 m tall on the ground, 220 kg. Swim 0.3.
* **Movement:** ground: **stalks on all fours** like a giant stork: walk 2.5, run 5; air: min speed 10, cruise 16, max 22, dive 32 m/s. Take-off: quad launch (35% stamina), cliffs, hilltops; **thermals** over sun-heated rock, the volcano and burning areas give free lift (#14).
* **Senses:** sight 300 m (eagle eye), FOV 200°; hearing 50 m; smell 40 m. Special: **eagle eye** + **soaring overview** (circle high over an area to "mark" all animals visible for 20 s).
* **Diet:** small to medium animals, juveniles, eggs, carrion. Stomach 25 kg.
* **Attacks:** Light = beak stab 25 (from the ground: a long-reach downward strike). Heavy = **Swoop & Snatch** (#1): grab a target in flight with feet/beak: **carry** if target ≤ **45 kg**, **drag/lift briefly and drop** if ≤ 90 kg; heavier targets: strike only. **Drop from height** (#1b): release a carried animal from altitude; fall damage by mass and height (see weight physics); then land and eat. Special 1 = ground stalk mode (slow, low noise, beak strike from 3 m reach on anything small that doesn't see it). Special 2 = wing buffet (knock back small attackers).
* **Human children:** adult humans are 70 kg (too heavy to carry; can be dragged 5 m and dropped). Children are 20 to 30 kg (carryable), babies 4 to 8 kg (carried by adults; if the adult drops them in a panic, the baby can be grabbed). **Follow the content rules in `00_READ_FIRST.md` §1.6.**
* **Signature:** #1 Sky snatch (big class), #1b Drop kill, #14 Thermals.
* **Social:** solitary or loose pairs; nest on a hilltop or volcano ledge; clutch 1 to 3.
* **Weaknesses:** grounded and exposed while eating; fragile wings (wing zone hit → "torn membrane": flight speed −50% until healed); rain makes flight cost 2× stamina; storms ground it.
* **Interactions:** hunts juvenile anything, Compsognathus, Pachy juveniles, human children; follows wildfires to snatch fleeing animals; T-rex and raptors can catch it on the ground.

### 2.13 Sabre-cat (bonus, unlocked after reaching adult with any predator, or in sandbox): "the mountain ghost"
* **Fantasy:** the lost-world "mountain lion" the owner asked for: a mammal ambusher from a later age, surviving in the cold mountains.
* **Body:** 1.9 m body (+0.3 m tail), 280 kg. Breath 60 s, swim 0.5, **climb 0.9** (rock ledges, steep slopes up to 60°, big trees' lower branches). Fur: comfortable −15 to 25 °C (overheats in the savannah at noon).
* **Movement:** walk 2, stalk 1 (crouched, noise 0.05), run 11, sprint 13 for 6 s (short), jump 3 m high / 7 m long, **drop from ledges** with no fall damage up to 8 m.
* **Senses:** sight 80 m, FOV 180°, **night vision 1.0** (best in the game); hearing 80 m; smell 70 m. Special: **heat sense** (#17b): in sense mode, warm-blooded animals glow through foliage within 40 m (dinosaurs glow less, matching their metabolism setting).
* **Diet:** meat. Stomach 30 kg. **Drags carcasses** (≤ 2× own mass) into caves or up onto ledges to hide them from scavengers.
* **Attacks:** Light = paw swipe 15. Heavy = **Throat Bite** (#17): from a pounce or a pin, bite the neck zone: 30/s bleed-heavy, target's stamina drains (suffocation hold). Special 1 = **Ledge Ambush**: leap from above onto prey (×2 damage, auto-pin if target ≤ 2× mass). Special 2 = drag carcass.
* **Social:** solitary; den caves in the mountains; **live birth** (no eggs; gestation 25 min; litter 1 to 3 cubs that follow the mother).
* **Weaknesses:** overheats in the heat; low stamina for long chases; big herbivores can trample it; packs of raptors outnumber it.
* **Interactions:** rival of Deinonychus (fights over kills), hunts caprids, Pachy, juvenile dinosaurs, lone humans; humans' fires keep it away.

---

## 3. AI-only fauna

| Animal | Mass | Where | Behaviour | Role |
|---|---|---|---|---|
| **Mosasaurus** | 9,000 kg | deep sea beyond the reef, patrols the reef edge | **Breach attack** (#24): bursts from the water to grab anything on the surface or at the reef edge (swimmers, Pteranodons sitting on the water, turtles, careless Deinosuchus) | why you don't swim out to sea; occasional washed-up carcass when it dies |
| **Sea turtles** | 150 kg | shallows, Turtle Strand | night nesting on the beach (eggs = food for everyone), hatchling run to the sea at dawn (feast event for flyers and compys) | food event |
| **Fish shoals** | (swarm) | sea, river pools, lake, delta | boids (≤ 30 per shoal, GPU-instanced); scatter from splashes; spawn runs up the river in the wet season (bear-like fishing opportunity for T-rex and humans at the falls) | food for Pteranodon, croc, humans, comps |
| **Ice Age caprids** | 60 kg | mountains | sure-footed on cliffs, herds of 5 to 10, alarm whistle | prey for sabre-cats |
| **Giant scavenger bird** | 15 kg | mountains, savannah | circles over carcasses (a **visible sign of a kill**, readable by players and AI from 500 m) | scavenger chain |
| **Small mammals** | 0.1 to 2 kg | forest floor, burrows | scurry, hide in burrows; dig sense can find them | food for comps, juvenile raptors, sabre-cats |
| **Insects and dragonflies** | ambient | everywhere, swarms over water at dusk | visual + sound life; comps and Pachy eat insects (interact on "insect swarm" spots) | atmosphere |

---

## 4. The interaction matrix (who does what to whom)

Rows = attacker/actor, columns = target. Codes: **H** hunts as prey, **J** hunts juveniles only, **S** scavenges from / steals kills, **A** avoids, **F** flees from, **D** defends against (fights back), **I** ignores, **M** mobs (group harass), **G** grabs (flyer/croc).

| ↓ actor / target → | T-rex | Deino | Trike | Stego | Pachy | Ankylo | Brachio | Parasaur | Compy | Croc | Pteran | Quetzal | Sabre | Human |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **T-rex** | D(rival) | H | H | H | H | A* | J | H | I | H(land) | I | H(ground) | H | H/A(fire) |
| **Deino** | F, S | D(pack rival) | J, M | J, M | H | I | J | J, M | H | A | I | H(ground) | D, S | H(lone) |
| **Trike** | D | D | I | I | I | I | I | I | I(trample) | D | I | D | D | D |
| **Stego** | D | D | I | I | I | I | I | I | I | D | I | D | D | D |
| **Pachy** | F | F | A | A | I | I | I | I(co-herd) | D | F | I | F | F | F/D |
| **Ankylo** | D(hunker) | I | I | I | I | I | I | I | I | D | I | I | I | I |
| **Brachio** | D | D | I | I | I | I | I | I | I | D(stomp) | I | D | I | I |
| **Parasaur** | F | F | I | I | I | I | I | I | I | F | I | F | F | F |
| **Compy** | S | S | J(eggs) | J(eggs) | S | S | J(eggs), hitchhike | J(eggs) | I | S | F | F | F | S(camp scraps) |
| **Croc** | H(in water) | H | H | H | H | H | J | H | H | D(rival) | G(on water) | G | H | H |
| **Pteranodon** | I | I | I | I | J(hatchlings) | I | J(hatchlings) | I | G | A | I | A | I | A |
| **Quetzal** | A | J, G | J | J | G(juv), H | I | G(hatchlings) | J | G | A | I | D | A | G(children) |
| **Sabre** | A | D, S | J | J | H | I | J | J | H | A | I | H(ground) | D | H(lone) |
| **Human** | A/fire, later H | D/H | A, later H | A | H | A | A | H | H | A/H(spears) | H(eggs) | D | D/H | (tribe politics) |

`*` T-rex attacks Ankylosaurus only when starving or the ankylosaur is flipped.
"Later H" for humans means after the tribe advances (see humans §1.5).
