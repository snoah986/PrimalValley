# Primal Valley

A first-person survival game: a modern human dropped into a dinosaur valley. Godot 4, GDScript.

Open `project.godot` in Godot 4 and press F5. Press H in game for controls.

## What's in it
- A valley (~300 m x 600 m) with a river, conifer forest (north), grassy plains (south), tree ferns, cliffs and two caves
- Hunger, thirst, stamina, health; 20-minute day/night; wet and dry seasons (6 days each)
- Dinosaurs (real animated models): Triceratops (defends its nest), Stegosaurus herds, Pachycephalosaurus (easy prey), Pteranodons overhead,
  a Deinonychus pack (lives in the west cave, flanks), a Tyrannosaurus (lair in the NE forest)
- Dinosaur senses: sight cone, hearing (your noise level), smell carried by the wind
- Terror system: freeze, heartbeat, breathing, tunnel vision, blur, camera shake, fear meter
- Gathering, crafting (axe, spear, campfire, shelter, stockpile), cooking, eating, drinking
- Tribe: recruit strangers (2 food), give jobs, they panic (freeze / scream / scatter)
- Death: continue as a tribe member; game over when nobody is left
- Milestones (M)

## Tuning
Dinosaur numbers (speed, senses, damage, fear) are in `data/species/*.tres` - open them in Godot's Inspector.

## Graphics
F6 cycles Low / Medium / High. F2 changes the internal render resolution (FSR 2).
