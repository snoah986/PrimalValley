class_name Species
extends Resource
## All the numbers that make one kind of dinosaur behave differently.
## Edit the .tres files in data/species to tune them.

@export var display_name := "Dino"
@export_enum("herbivore", "carnivore") var diet := "herbivore"
@export_group("Body")
@export var length := 4.0           ## metres, nose to tail
@export var hip_height := 1.5
@export var quadruped := false
@export var color := Color(0.5, 0.45, 0.35)
@export var horns := false
@export var crest := false
@export var plates := false          ## back plates and tail spikes (Stegosaurus)
@export var max_health := 100.0
@export_group("Model")
## A real animated model (.glb). Leave empty to use the built-in placeholder shapes.
@export_file("*.glb") var model_path := ""
@export var model_yaw := 180.0       ## turn the model so its head points forward
## Animation names in the model for each action (empty = not available)
@export var anim_idle := ""
@export var anim_walk := ""
@export var anim_run := ""
@export var anim_attack := ""
@export var anim_roar := ""
@export var anim_eat := ""
@export var anim_drink := ""
@export var anim_hurt := ""
@export var anim_death := ""
@export var anim_sleep := ""
@export_group("Movement")
@export var walk_speed := 2.0
@export var run_speed := 8.0
@export var turn_speed := 3.0
@export var stamina_time := 12.0     ## seconds of running before tiring
@export_group("Senses")
@export var sight_range := 50.0
@export var sight_angle := 140.0     ## full cone, degrees
@export var hearing_range := 40.0    ## heard if distance < range * target noise
@export var smell_range := 60.0      ## only when the wind blows from the target
@export_group("Combat")
@export var attack_damage := 20.0
@export var attack_range := 2.0
@export var attack_cooldown := 1.2
@export var defensive := false       ## herbivore that charges threats instead of fleeing
@export var skittish := 1.0          ## 0..1 how easily it flees from humans
@export_group("Social")
@export var group_min := 1
@export var group_max := 1
@export var pack := false            ## predators that hunt together and flank
@export var territorial := false     ## defends its nest / lair
@export var nest_radius := 25.0
@export var roam_radius := 80.0
@export_group("Food")
@export var prey_max_length := 0.0   ## carnivore: largest prey it will hunt
@export var hunger_rate := 0.002     ## per second (0..1)
@export var meat := 10
@export_group("Fear")
@export var terror := 0.0            ## how scary face to face, 0..1
@export var call_sound := "bellow"
