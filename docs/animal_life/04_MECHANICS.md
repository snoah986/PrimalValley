# 04: Mechanics

---

## 1. Signature mechanics (25)

Each one must be: **readable** (the victim and onlookers can see it coming, with a tell of at least 0.4 s unless it is an ambush from stealth), **counterable** (there is a way out), **usable by the AI** (the AI uses the same mechanic through the same `Command`), and **data-driven** (numbers in the species `.tres`).

| # | Name | Who | How it works | Counter / escape |
|---|---|---|---|---|
| 1 | **Sky Snatch** | Pteranodon (≤ 6 kg), Quetzalcoatlus (carry ≤ 45 kg, drag ≤ 90 kg) | Flyer dives at ≥ 15 m/s; when its feet/beak sphere (radius 1 m, Quetzal 1.5 m) touches a target under its lift limit during **heavy** action, the target is **attached** (`GrabLink`) to the flyer's grab bone. Flyer climbs at a rate reduced by `target_mass/lift_limit` (heavier = slower climb, more stamina). Carried prey struggles: the player mashes interact/attack to build a struggle meter; each 1 s of struggle drains the flyer's stamina; if flyer stamina hits 0 or the struggle meter fills, the prey drops. | Look up (shadow on the ground grows as a flyer dives: **visible shadow tell**), stay under trees/cover (flyers can't dive into canopy), group up (the flyer hesitates if ≥ 3 adults are near), be heavier than the limit, fight back (bite the wing zone). |
| 1b | **Drop Kill** | flyers carrying prey | Release the carried prey at height `h`; prey takes fall damage (§2.6). Quetzal AI lifts to 15 to 25 m over rocks before dropping heavy-ish prey. | Struggle early while low; land in water (fall damage ×0.2 into deep water). |
| 2 | **Water Ambush, Drag & Drown** | Deinosuchus | Submerged croc (stance LOW, in water ≥ 0.8 m deep) lunges at a target within 8 m of its snout that is drinking, wading or on the bank within 3 m of the water. Lunge = 0.25 s tell (water bulge + bubbles, *only visible if you are looking at it*), then a fast forward burst. On hit: bite-hold grab on the hit zone (head/neck for drinkers = worst). Croc reverses into deep water (`drag`), prey's movement input works against the croc's pull scaled by mass ratio. Underwater prey loses breath 3× faster. | Don't drink at murky/deep spots (drink at shallow, open gravel bars); drink with the herd (sentries); watch ripples; on grab: mash to struggle, attack the croc's **eyes** (head zone, crit chance to make it release), or be heavy (mass > 2× croc = croc can't drag you; you drag it out). |
| 2b | **Death Roll** | Deinosuchus (held grab) | While holding a grab in water ≥ 1 m: hold special = roll; 25 dmg/s to the gripped zone, 35% chance per second to **cripple** that limb zone; victim cannot attack while rolling unless mass > 2× croc. Costs croc stamina 10%/s. | Victim's struggle meter fills 2× faster when croc stamina < 30%. |
| 2c | **Ripple Sense** | Deinosuchus | Anything touching water within 80 m creates ripple stimuli scaled by mass and speed (panicked thrashing ×3). Shown in sense mode as rings; AI crocs perceive the same stimuli. | Move slowly in water; cross where the water is shallow. |
| 3 | **Pounce & Pin** | Deinonychus, Sabre-cat | Hold to aim (arc preview), release: leap; on hit to target ≤ 2.5× own mass (Deino) or ≤ 2× (Sabre), the attacker **rides/pins** (`GrabLink` pin): Deino stays on the back and rakes (sickle claw bleed 8/s), victim slowed 50% and stamina drains. Heavier targets: the pouncer clings for up to 4 s and then is thrown off. | Victim: buck (dodge input, stamina) to throw the rider; roll in water (rider must let go); a herd-mate can knock the rider off (any hit on the rider). |
| 4 | **Pack Orders** | Deinonychus (also humans' hunters, sabre-cat cubs follow) | Call-wheel orders to AI pack mates who **trust** you enough (relationship ≥ 0.4): Follow, Hold, Flank Left, Flank Right, Attack my target, Retreat, Ambush here. Pack AI obeys with a probability = trust × (1 − own fear). The pack also gives *you* orders as an AI-led member (on-screen hints: "The leader is flanking left."). | Prey: break line of sight to split the pack; herd circle defence. |
| 5 | **Crush & Shake** | T-rex | Heavy bite grabs targets ≤ 1,500 kg; hold to shake (×2 damage over 3 s, high bleed), release to **throw** (physics tumble, §2.7). Can **bite through armour**: ignores 50% of armour (not ankylosaur back plates: only 25%). | The victim's herd-mates hit the T-rex's legs/flanks; small victims can be shaken loose by a struggle meter when the T-rex is hit. |
| 5b | **Terror Roar** | T-rex (also weaker roars: sabre-cat, Triceratops bellow) | 2 s wind-up, then a fear wave: every agent within 60 m gains fear by `terror_rating × courage factor`. Low-courage animals **freeze** 1 to 2 s or **bolt**; players' screens get the terror effects (tunnel vision, shake). Cooldown 30 s. | High courage (adults of big species), groups (courage bonus), familiarity. |
| 6 | **Momentum Charge** | Triceratops (also Pachy ram, Brachio stomp-run, T-rex ram) | Charge needs a 0.6 s wind-up (head down, pawing dust) and ≥ 8 m run-up. Damage and knockback scale with `0.5 × mass × v²`; it knocks down anything under 60% of its mass, and **can flip** an ankylosaur from the side (#8 weakness). The charger commits: turning is limited to 30°/s during the charge; hitting a tree or rock stuns the charger 1.5 s (dramatic, counterable). | Sidestep at the last moment (dodge), lure into trees, attack from behind. |
| 7 | **Thagomizer Swing** | Stegosaurus | Tail sweeps an arc behind/beside; damage peaks at the tip (spikes). On hit: **impale** wound: long bleed (90 s) + "spike stuck" (−20% speed until a dodge/roll removes it, which costs 10 health). Aim by pivoting. | Stay at the front/head; attack from straight ahead; bait the swing then dart in during its 1 s recovery. |
| 8 | **Club Smash & Hunker** | Ankylosaurus | Club hit on a leg zone = **break** (victim limps 3 min, −40% speed). Hunker = flatten, belly protected, armour 0.95, no movement. | Flip it (#6) or attack the belly when it rears or walks; outrun it. |
| 9 | **Ram & Dominance Clash** | Pachycephalosaurus | Ram (needs run-up) knocks down ≤ 1.5× own mass, can knock raptors off pinned prey. **Clash**: two same-species adults in mating season: a timing duel (press heavy when a ring closes: perfect/good/miss), best of 3, the loser yields (rank change, no death). Also available to Triceratops (horn lock pushing contest: mash + direction) and Parasaurolophus (call contest: whose call is "deeper", a rhythm prompt). | Timing; it's a duel. |
| 10 | **Walking Landscape** | Brachiosaurus | Its footprint stomp kills small things it steps on (aimable for the player; the AI avoids stepping on its own young and on non-threats unless panicked). Smaller herbivores **shelter** under adults (predators get an AI penalty to attack there: risk of stomps). Compsognathus can ride it. Migration permanently tramples paths (splat map). | Don't be under it when it panics. |
| 10b | **Rear Up & Tree Push** | Brachiosaurus | Rear: reach top leaves (exclusive food) or slam down (area stomp 120, 4 m radius, ground shake 60 m). Push: topple a **marked** dead tree (physics log, becomes a bridge/obstacle; persists in the save). | — |
| 11 | **Alarm Network & Long Calls** | Parasaurolophus (best), all herbivores (shorter) | Calls are sim events with a **type**, **position**, **sender species** and **reliability** (the sender's credibility memory). Alarm calls propagate: herbivores hearing a reliable alarm become alert and may relay it. Parasaurs hear 600 m, contact calls 1 km. The player hears/sees calls as directional sound + caption ("Distant alarm call (Parasaurolophus) north-east"). **False alarms** (the player can spam alarm) lower the sender's credibility: herds start ignoring that individual (memory, `05_AI.md`). | Predators approach from downwind and silently; killing the sentry first. |
| 12 | **Swarm Frenzy** | Compsognathus | 4+ comps attacking one target: damage × (n / 2), target fear rises, comps' own courage +50%. | Shake them off (bucking), run into water, big stomp. |
| 12b | **Hitchhike** | Compsognathus | Climb onto a resting/grazing large animal (≥ 50× own mass) or any Brachiosaurus: you ride on its back, hidden from flyers and ground predators (sight detection ×0.3), and can pick parasites (small food) and get carried across rivers. Host AI notices with a chance per minute based on its awareness and shakes you off (dodge input to cling). | — |
| 13 | **Carcass Chain** | everyone | Carcasses are rich sim objects: `meat_kg`, `bone_kg`, `freshness` (rots over 1 to 2 in-game days, faster in heat, slower in cold/underwater), **scent plume** grows with rot and drifts downwind (attracts scavengers from up to 400 m), circling scavenger birds visible from afar. Chunks can be **ripped off and carried** (head-carried meat chunk 5 to 30 kg by mass class). Rotten meat causes **food poisoning** chance (−health, vomiting animation) except for Compsognathus/croc/scavenger bird (immune). | — |
| 14 | **Thermals & Wind Flight** | Pteranodon, Quetzalcoatlus | Lift sources: thermal columns over sun-heated rock (daytime, clear), the volcano, wildfires (strong but smoky); **ridge lift** on the windward side of mountains/cliffs (sea cliffs have constant ridge lift). Gliding in lift costs 0 stamina; flapping costs stamina; rain doubles flap cost; storms add gusts (random roll/pitch kicks) and lightning risk. Visual: thermals show as faint shimmering columns in sense mode and as circling birds. | — |
| 14b | **Eagle Eye** | flyers | Sense mode = zoom ×3 and highlight prey-sized animals and fish shoals within 300 m (no wall-hack: only things in line of sight). | Hide under canopy. |
| 15 | **Colony Life** | Pteranodon (also Parasaurolophus nesting colony) | Colony members share vigilance: intruders get mobbed (several AI dive-peck attacks), the colony's alarm sends everyone into the air. Players can mob too. | — |
| 16 | **Nest Raid & Nest Defence** | Compsognathus, Deinonychus, Quetzal, humans (raid); all parents (defend) | Eggs are sim objects with `incubation`, `temperature` (nests must be kept warm: parents sit or cover with plants), `guarded`. Raiders take an egg (carry 1) or eat it on the spot (loud cracking noise). Parents get a strong "nest threatened" utility spike and remember raiders (grudge). | — |
| 17 | **Throat Bite (Suffocation Hold)** | Sabre-cat (also T-rex neck bite variant) | Neck-zone hold: 30 dmg/s bleed and the victim's stamina drains to 0 (can't sprint/attack). The attacker is exposed (its own flanks unprotected; anyone hitting it gets ×1.5 damage). | Herd-mates hit the attacker; victim bucks if mass > 3× attacker. |
| 17b | **Heat Sense** | Sabre-cat | Sense mode: warm-blooded agents glow through foliage within 40 m (mammals bright; birds, comps and raptors medium; big dinosaurs dim; crocs nearly invisible). | Crocs and big cold-ish animals are hard to see this way. |
| 18 | **Circle Defence** | Triceratops (also Stego herds partially, humans with spears) | When a herd member raises an alarm and the threat is a predator the herd can face, adults form a ring facing outward (slots computed around the herd centroid), juveniles inside. Players in the herd get slot guidance (a faint ground marker). | Predators try to panic one animal out of the ring (roar, feints) or to separate juveniles before the ring forms. |
| 19 | **Ground Shake & Footstep Sense** | big animals (≥ 6 m) | Footsteps send shake events (`magnitude ∝ mass^(1/3)`, falloff 150 m). Players feel/see it (camera shake, water ripples in puddles: a nod to the classic "cup of water" moment, done as puddle ripples), AI uses it as a stimulus (small animals hide when big steps approach). T-rex has a "feel footsteps" sense. | Big animals can sneak (slow walk = 30% shake). |
| 20 | **Thermoregulation** | everyone, most extreme for croc, sabre-cat, flyers | Body temperature drifts toward the environment's felt temperature (air temp + sun + shade + wind + wetness + fire nearby + body size inertia: big animals change slowly). Too cold: sluggish (speed and reaction −), stamina regen −, hunger +. Too hot: panting (noise +), thirst ×2, stamina −. Crocs **bask**; sabre-cats seek shade at noon; mountain animals huddle (group warmth bonus when resting together). | — |
| 21 | **Kill Stealing** | T-rex, packs, croc (at water), sabre-cat vs raptors | Agents evaluate a carcass owner: if `my_strength × hunger > owner_strength × owner_resolve`, they approach with a threat display; the owner may yield (drop the kill and leave), bluff, or fight. The player's kills can be stolen too (warning: "A Tyrannosaurus is coming for your kill"). | Drag the kill away (sabre-cat), eat fast, call your pack. |
| 22 | **Bluff Display** | Triceratops frill, Stego plate flush, T-rex stance, Parasaur crest call, raptor feather puff, croc gape, sabre-cat hiss, humans waving fire | Display = posture + sound; the receiver AI estimates the displayer's strength (`perceived_strength = real_strength × (1 + bluff_bonus)` with noise; experienced/old AIs see through bluffs better). Often avoids a fight entirely. | Call the bluff (keep approaching); experience. |
| 23 | **Mud & Water Scent Masking** | all | Wallowing in mud (The Mire, delta mud, flood mud) or swimming removes your scent trail and lowers smell detection ×0.4 for 3 minutes (mud dries off). Also cools you down in the heat. Rolling in a carcass's scent masks you as carrion (sabre-cat and raptor trick, scavenger-like smell). | Sight and hearing still work. |
| 24 | **Breach Attack** | Mosasaurus (AI), Deinosuchus in deep river pools (weaker variant) | From deep water, a vertical/horizontal breach on surface targets (Pteranodons resting on the sea, swimmers beyond the reef). Tell: a shadow under the surface and a wave bulge 0.5 s before. | Stay inside the reef; fly higher; don't float. |
| 25 | **Stampede** | herds (Triceratops, Parasaurolophus, Pachy, Brachio, caprids) | Panic in a big herd (fire, roar, predator charge) becomes a stampede: herd members flow-field along an escape direction with low avoidance; anything small in the path takes trample damage by the herd animals' mass; dust clouds (sight −). Predators use stampedes to isolate the slow. Players inside the herd run with it (steering limited) or get trampled if they go against the flow. | Get to the side; climb rocks; stay with the flow. |

Also implemented (smaller mechanics): **Flip** (ankylosaur, turtles), **Carry young** (croc mouth-carry, sabre-cat scruff-carry), **Feed young** (regurgitate food to chicks/juveniles: Pteranodon, Parasaurolophus, raptors), **Play-fight** (juveniles), **Grooming/preening** (social bonding), **Scent marking** (territory posts that the AI reads), **Food caching** (croc underwater, sabre-cat ledge), **Digging** (ankylosaur tubers, comps for grubs), **Fishing** (T-rex and humans at the falls during the fish run, croc ambush in shallows, Pteranodon skim).

---

## 2. Weight physics (full weight system + limited real physics)

### 2.1 Mass everywhere
Every agent has `mass_kg = adult_mass × stage_curve(growth) × condition_factor (0.8 starving .. 1.15 fat)`. Carried items add mass (a 30 kg meat chunk, a grabbed animal).

### 2.2 Momentum movement (`AnimalBody`)
* `velocity` is integrated, never set directly: `accel = clamp(desired_vel - velocity, ...) * accel_rate(mass)`, with `accel_rate = base_accel × (ref_mass / mass)^0.25` and a separate `decel_rate`. Turning rate falls with speed for heavy animals: `turn = turn_rate × lerp(1, 0.35, speed / run_speed × mass_factor)`.
* Effect: a T-rex at full run needs ~10 m to stop and cannot turn sharply; a raptor stops in 1.5 m.
* **Slopes:** uphill speed × `cos(slope)^(mass_factor)`, downhill gains speed (heavy animals risk sliding on slopes > 30°: they "skid", losing control briefly). Max walkable slope: small 50°, medium 40°, large 32°, Brachio 25°. Sabre-cat and caprids 60°.
* **Ground types:** friction and sink per ground type: mud (sink depth by ground pressure = mass / foot area; above a threshold an animal gets **stuck**: struggle to free itself, stamina drain; very heavy animals in deep mud can become trapped for good, a natural trap predators exploit), sand (−15% speed, heavy −25%), snow (deep snow slows by mass; light animals walk on crust), ice (low friction: slides, the momentum system makes this fun; **thin ice** on Glass Tarn breaks under ≥ 500 kg at thin spots: the agent falls into icy water: cold + swim), scree (slip chance on steep scree), ash (slows slightly, leaves tracks).

### 2.3 Collisions and shoving (no full physics: impulse model)
* Agents have a body capsule (radius by species/stage). When two overlap, separate them by mass ratio: the lighter one moves `overlap × M_heavy / (M_a + M_b)`.
* **Shove:** a moving agent pushing into a lighter one transfers momentum: lighter gets `Δv = (m_heavy / (m_heavy + m_light)) × v_rel × restitution`. A walking Brachio pushes everything aside; a raptor bumps off a Stego.
* **Knockback** from attacks: impulse `J = attack.force × (attacker_mass)^0.33`; `Δv = J / defender_mass`. If `Δv > knockdown_threshold (4 m/s)`, the defender is **knocked down** (1 to 2.5 s on the ground: vulnerable), small creatures are **thrown** (§2.7).

### 2.4 Grabs and carrying (`GrabLink`)
* A `GrabLink` joins holder and held: `holder_uid, held_uid, bone, type (pin, bite_hold, talon_carry, death_roll, constrict, mouth_carry), strength`.
* Holder speed × `1 - clamp(held_mass / (holder_mass × carry_ratio), 0, 0.9)`. If the held is heavier than the holder can lift, it is **dragged** (held's feet stay on the ground) instead of carried.
* Escape: struggle meter fills by `held_strength_input × (held_mass / holder_mass)^0.5 × (1 + panic)` and empties by holder's grip strength. AI struggles too.
* Flyers: lift budget `L = lift_limit × (stamina > 0 ? 1 : 0.4)`; vertical speed = `climb_rate × (1 - held_mass / L)`; beyond `L` the flyer can't climb and must drop or land.

### 2.5 Swimming and buoyancy
See `02_WORLD.md` §3.3. Density factor per species: armoured animals sink (`density 1.1`), most float slightly (`0.95`), flyers float high (`0.7`).

### 2.6 Falling
* Fall damage when vertical impact speed `v > v_safe` with `v_safe` by mass: comps 12 m/s (nearly immune), raptors 8, humans 7, medium 6, large 4.5, Brachio 3. Damage = `(v - v_safe)^2 × mass_factor × 2` percent of max health. Landing in deep water ×0.2, in snow ×0.5, in mud ×0.6.
* Sabre-cat exception: no damage up to 8 m drops (§2.13 in animals).
* Big animals falling from ledges is deadly: the AI's pathing treats ledges as cliffs for large animals.

### 2.7 Limited real physics (allowed now, budgeted)
* **Death tumbles and throws:** when an agent dies or is thrown, switch its body to a `RigidBody3D` proxy (capsule + mass) for up to 4 s, then freeze it as a carcass. If its model supports physical bones (Godot `PhysicalBoneSimulator3D`), use a ragdoll for agents within 40 m; else animate a death clip on the proxy. **Max 4 active proxies**; older ones freeze early.
* **Rockslides:** marked slopes spawn 6 to 20 `RigidBody3D` boulders (simple convex meshes, pooled) on earthquakes or when a big animal stomps/rears near a "loose rock" marker. Boulders deal damage by kinetic energy and freeze after resting 3 s, becoming static obstacles saved by position.
* **Logs:** falling trees (quake, push, fire) become `RigidBody3D` logs, then freeze as static colliders (bridges across streams). Max 10 dynamic at once.
* **Floating debris:** flood debris is visual MultiMesh only (no physics).
* Use **Jolt** physics if it passes all tests and the perf probe (`physics/3d/physics_engine = "Jolt Physics"` is built into Godot 4.4+). Log the comparison in DECISIONS_LOG.md; keep the default engine if Jolt causes any regression in the human mode.

---

## 3. Combat (moderate difficulty; KBM + controller)

### 3.1 Inputs
Light attack, Heavy attack (tap = heavy, hold = grab/hold variant when the species has one), Special 1, Special 2, Dodge, plus movement/stance. Same on controller (see `06` controls).

### 3.2 AttackDef (data, per species)
```
id, input: "light"|"heavy"|"special1"|"special2"
windup_s, active_s, recovery_s           # telegraph, hit window, vulnerability
reach_m, arc_deg, hit_bones: Array        # where the hit volume comes from (head/jaw, tail tip, foot, horns)
damage, force, bleed, stun_s, armor_pierce 0..1
stamina_cost, cooldown_s
requires: "none"|"run_up"|"submerged"|"airborne"|"holding"|"stage>=juvenile"
grab_type: "" or pin/bite_hold/talon_carry/death_roll
zone_bonus: Dictionary zone -> mult
anim_role: String
```

### 3.3 Resolution
1. On the active frame(s), test the attack volume (sphere sweep along the hit bone's path; ≤ 3 sphere tests) against defender **hit zones** within reach (spatial grid first, then bone-zone spheres).
2. `damage = base × zone_mult × (1 - armor × (1 - armor_pierce)) × size_ratio_factor × skill_factor × (crit 1.5 on 10% chance for head/neck/eyes from behind or from stealth)`.
3. Apply zone effects: legs → limp/break chance, neck → heavy bleed, head → stun chance, tail → reduced balance (slower turns), wings → torn membrane, belly → big bleed (anky weak spot), eyes (head sub-zone, small) → "blinded" (sight −50% for 60 s) for croc/T-rex rare.
4. Knockback/knockdown per §2.3.
5. Emit `Damaged` event (presentation: blood decal, hurt anim, sound, hit-stop 40 ms only for the player's hits).

### 3.4 Moderate difficulty helpers (owner: "not too hard")
* **Soft lock-on:** light auto-aim towards the nearest threat in a 40° cone (KBM optional, controller default). Lock-on button (middle mouse / R3 hold) for hard lock.
* **Telegraphs:** every AI heavy attack has a wind-up with a sound cue and a subtle glow-free posture change. Difficulty setting multiplies wind-up time (Easy ×1.5, Normal ×1.0, Hard ×0.75).
* **Dodge:** 0.35 s directional hop/roll; damage ×0.5 during it (not invulnerable); costs 15% stamina; cooldown 0.6 s.
* **Stamina** gates spam: every attack costs stamina; at 0 stamina, attacks are slower and do −30%.
* **Retreat is valid:** AI predators give up when they take heavy damage relative to expected food value (`05_AI.md`), so fighting back works.
* Difficulty presets (Easy/Normal/Hard/Realistic) scale damage taken, needs drain, AI aggression, telegraph time.

---

## 4. Senses (player side)

* **Base senses** are always on: what the camera sees, 3D audio with **directional sound captions** (accessibility; on by default in Minimal HUD: small arrows with icons at the screen edge for: footsteps of large animals, calls, splashes, breaking twigs behind you).
* **Sense mode** (F / controller X, toggle): the species special sense, costs nothing but slows you to a walk while active:
  * **Scent trails** (Deino, T-rex, Compy): recent paths of agents shown as faint coloured ribbons (colour = food/prey/threat/same species) aging over 3 minutes; **blood** trails brighter; scent **plumes** from carcasses drift downwind; wind direction shown as drifting motes. Rain fades trails 3× faster; water and mud wipe them.
  * **Ripple sense** (croc): rings on the water surface for water contacts within 80 m.
  * **Eagle eye** (flyers): zoom + highlight prey-sized things and fish shoals in line of sight; thermals shimmer.
  * **Peripheral** (Trike, Stego, Pachy): edge-of-screen motion pings (where movement happened outside the view), wider FOV.
  * **Infrasound / long calls** (Brachio, Parasaur): a radar-like pulse showing the directions of herd members and calls within 1 km.
  * **Heat sense** (sabre-cat): warm bodies glow through foliage within 40 m.
  * **Dig sense** (anky): buried tubers glow faintly within 20 m.
* Night vision factor changes the darkness of the post-process for that species at night (sabre-cat sees well, Trike poorly).
* **Smell is a real stimulus** for the player too: a "smell" caption appears: "You smell blood to the east (fresh)" when downwind of something within your smell range.

---

## 5. Survival needs

| Need | Behaviour | Feedback (no-HUD cues) |
|---|---|---|
| **Hunger** (stomach fill + energy reserve) | stomach empties by digestion; reserve (fat/condition) used when empty; full adult hunger cycle ≈ 30 min, hatchlings ≈ 15 min (they need to eat often) | thinner body (blend shape or spine-scale), slower, growls (sound), sluggish when starving |
| **Thirst** | 20 min cycle; ×1.5 dry season, ×2 heat, ×0.6 rain; croc ×0.3 | panting, tongue/mouth open, darker screen edges |
| **Stamina** | spent by sprint, jump, attack, swim, struggle, flap; regen after 1 s; max reduced by injury, hunger and cold | heavy breathing audio, slower anims |
| **Energy (sleep)** | falls over the day; resting/sleeping refills; sleep only when no known threat within 50 m; sleeping in a group/den/nest is safer (sentries wake you) | yawns, stumble when exhausted, vision vignette blinks |
| **Body temperature** | §1 #20 | breath fog, shivering, panting |
| **Health** | regenerates when fed + watered + rested; injuries limit max health until healed | limping, blood decals, sounds |
| **Breath** | underwater/dust/ash; drowning | bubble cue, muffled audio |
| **Condition (fat)** | 0.8 to 1.15 mass factor; affects growth, endurance in cold, attractiveness to mates | body shape |
| **Lungs (ash)** | heavy ash exposure reduces max stamina until it clears | coughing |
| **Illness** | food poisoning (rotten meat), infected wound (untreated bleeding wounds that get dirty in mud: −regen, fever) | vomiting, sluggish |

### 5.1 Injuries (zone-based)
`bleed (light/heavy)`, `limp (leg)`, `broken leg (3 min, −40% speed, no sprint)`, `crippled limb (death roll: −50% that limb)`, `torn wing (flyers)`, `impaled spike (stego)`, `blinded (temporary)`, `concussion (stun repeated: wobbly camera)`, `infection`. All heal over time when resting and fed; licking wounds (interact while resting) halves bleed duration; mud on a wound stops bleeding faster but risks infection (choice!).

---

## 6. Diet and feeding

* Food sources are tagged objects: plants by height band (low ≤ 1 m, mid 1 to 4 m, high 4 to 12 m), fruit trees (seasonal), aquatic plants, tubers (buried), insect swarms, fish, eggs, carcasses (meat/bone), small animals.
* Feeding = interact while facing food. Rate = species `bite_kg_per_s`. Wrong diet = cannot eat (carnivores can't graze; herbivores can't eat meat).
* **Diet quality** feeds growth: eating your preferred foods gives growth bonus (e.g. juvenile carnivores grow faster on fresh meat than carrion; high-browse herbivores grow faster on top leaves).
* Plants deplete and regrow (existing `resource_field.gd` idea) faster in the wet season and after fires/ash.

---

## 7. Fear and courage for animals (adapting the Terror system)

* Reuse the terror concept: a **fear meter** 0..1 per agent (player too). Inputs: perceived threats (terror rating × size ratio × distance × visibility × being hunted ×1.6), roars, disasters, injury, being alone (social species ×1.3), darkness (diurnal species), versus **courage**: base + stage (adults braver) + group size nearby + traits (boldness) + familiarity (per species seen) + health.
* Player effects at high fear: heartbeat, breathing (adds noise), tunnel vision (existing `fear.gdshader`), shaky camera, slower stamina regen. **First sight freeze** applies to animals that are much bigger than you (size ratio ≥ 4 and terror ≥ 0.5): a hatchling Triceratops seeing a T-rex freezes; an adult T-rex barely notices a Triceratops.
* As a **big predator**, the player sees the reverse: prey animals' panic reactions, and a "dominance" feeling (a gentle camera-shake on your own footsteps and roars).

---

## 8. Growth and skills

### 8.1 Stages
| Stage | Growth % | Length frac (default) | Notes |
|---|---|---|---|
| Hatchling / newborn | 0 to 15 | species `stage_length_frac[0]` (≈ 0.12 to 0.25) | stays near parent/nest; can't do heavy attacks; very high growth from food; flyers can't fly yet (chicks stay on the ledge until juvenile; a short juvenile "first flight" tutorial) |
| Juvenile | 15 to 45 | ≈ 0.45 | can hunt small things; play-fights; first flight; can join groups as juniors |
| Sub-adult | 45 to 85 | ≈ 0.75 | full move set except breeding and leader challenge; most vulnerable to rivals |
| Adult | 85 to 100 | 1.0 | breeding, nesting, leadership challenges; growth beyond 100 adds "prime" bonus (slow), and very old age later (future) |

* Growth over ~120 real minutes at normal nutrition (`growth_minutes_to_adult`). `growth_rate × nutrition_factor (0 starving .. 1.4 well fed + good diet) × rest_factor`.
* All derived stats scale with length fraction `f`: mass ∝ f³, speeds by a per-species curve (hatchlings are quick but low stamina), health ∝ f^2.5, damage ∝ f^2, senses (sight/hearing) ∝ f^0.5, terror_rating ∝ f^2 (babies aren't scary), model scale = f (with a "baby proportions" bone tweak on the placeholder: bigger head and eyes for hatchlings).
* Stage-up: a short moment (sound + message "You are now a juvenile"), autosave, milestone.

### 8.2 Skills (train by use, 0 to 100, cap by stage)
`Endurance` (sprinting/swimming time), `Strength` (damage, carry, grip), `Stealth` (noise and sight detection), `Senses` (range), `Swimming`, `Flying` (flyers: stamina use, manoeuvre), `Fighting` (wind-up speed, dodge efficiency), `Social` (trust gain speed, call credibility). Each skill gives up to +20% to its stats at 100. They are inherited partly (see bloodline).

### 8.3 Milestones (Animal Life)
First meal, First drink, Survive the first night, Juvenile, Sub-adult, Adult, First kill / first escape from a predator, Join a group, Become a leader, Win a clash, First nest, First hatchling, Grandchild, Survive a flood, Survive a wildfire, Survive the dry season, Survive a cold snap, Witness an eruption, Find 10 landmarks (Wanderer), Species-specific (e.g. Croc: "Death roll"; Quetzal: "Drop kill from 20 m"; Compy: "Ride a Brachiosaurus"; Trike: "Hold the circle against a T-rex"; Brachio: "Survive to adult" (the hardest)).

---

## 9. Breeding and bloodline

* **Courtship** (adults, any season but most in early wet season): find a same-species adult of the opposite sex with relationship ≥ 0.3 (or high attractiveness = condition × health × rank × traits); perform the species courtship (display + call + approach; some species need a clash win: Pachy, Trike males). AI partners judge you with their utility system.
* **Eggs:** nest building (gather plant material / dig scrape, 30 to 60 s of interaction depending on nest type), lay a clutch (`clutch_size` range, condition-scaled), incubate (`gestation_or_incubation_minutes`, 10 to 25 real minutes) by sitting on/covering/guarding (temperature model: too cold = slower, cold too long = eggs die; flood = lost). **Live birth** for the sabre-cat (gestation, then cubs in the den).
* **Offspring:** each hatchling is a real AI agent with `brain = AIBrain` and `family_uid` = your lineage. They inherit traits: each trait = average(parents) + mutation noise ±0.1; colour pattern from either parent; a random **heritable perk** chance 10% (e.g. "Keen nose", "Thick hide", "Long legs", "Cold-hardy", "Calm mind") with small effects (+10%). Parental care affects survival (feeding them, guarding them, leading them to water: offspring follow you with a `follow_parent` utility).
* **Death → continue:** the lineage screen lists living descendants (any stage) with portrait, stage, location, health and traits; the player picks one and takes over (PlayerBrain swaps onto that agent; the old body becomes a carcass). If none: **lineage ended**: show a summary (generations, days survived, kills, offspring, milestones) and offer New lineage / Load / Main menu.
* Lineage stats persist in the save and in a local "Hall of Lineages" (user://lineages.json) for bragging rights.

---

## 10. Nests, dens and homes
* Nest types: mound (vegetation, heat from rotting plants), scrape (ground), burrow (comps), cliff ledge (flyers), sand (croc, turtle), den cave (raptors, sabre-cat). The first nest/den becomes your **home**: resting there restores energy faster and is safer (AI respects others' nests as territory).
* AI groups have homes (from spawn tables). Homes move when floods, fire or eruptions destroy them (AI relocation behaviour).
