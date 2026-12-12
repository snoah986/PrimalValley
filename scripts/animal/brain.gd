class_name Brain
extends RefCounted
## A brain turns the world (or the player's input) into a Command. Player and AI
## animals use the same body, so the only difference is which brain sits on top.


func think(_agent: Agent, _dt: float) -> Command:
	return Command.new()
