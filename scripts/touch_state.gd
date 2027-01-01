extends Node
## The thumb's hand on the game. The touch layer writes here; the player and the
## weapon read here. Nothing is injected into the input queue, so the game's own
## key handlers can never fire from a button press.

var active := false
var held := {}
var trigger := false
var suppress_look := false
var look := Vector2.ZERO


func reset() -> void:
	held.clear()
	trigger = false
	suppress_look = false
	look = Vector2.ZERO


## Hand the accumulated drag to whoever is looking, and empty it.
func take_look() -> Vector2:
	var d := look
	look = Vector2.ZERO
	return d


## A key is down if the keyboard says so or a thumb does.
func down(code: int) -> bool:
	return Input.is_key_pressed(code) or bool(held.get(code, false))


func set_key(code: int, on: bool) -> void:
	if on:
		held[code] = true
	else:
		held.erase(code)


## On a phone the trigger is the FIRE button and nothing else, so a tap on a
## panel button never discharges the weapon.
func fire() -> bool:
	if active:
		return trigger
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
