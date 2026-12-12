class_name AnimalDifficulty
extends RefCounted
## Difficulty presets for Animal Life. They scale how hard enemies hit and how long
## their heavy attacks telegraph, not the world itself.

enum Level { EASY, NORMAL, HARD, REALISTIC }

const PRESETS := {
	Level.EASY: {"name": "Easy", "damage_taken": 0.6, "windup": 1.5, "aggression": 0.8},
	Level.NORMAL: {"name": "Normal", "damage_taken": 1.0, "windup": 1.0, "aggression": 1.0},
	Level.HARD: {"name": "Hard", "damage_taken": 1.4, "windup": 0.75, "aggression": 1.2},
	Level.REALISTIC: {"name": "Realistic", "damage_taken": 1.8, "windup": 0.7, "aggression": 1.35},
}

static var level := Level.NORMAL


static func preset() -> Dictionary:
	return PRESETS[level]


static func damage_taken() -> float:
	return float(preset().damage_taken)


static func windup_scale() -> float:
	return float(preset().windup)


static func set_level(next: Level) -> void:
	level = next
