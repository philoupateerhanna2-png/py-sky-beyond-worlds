class_name Controls
extends RefCounted
## Every ship key as a named action, registered at runtime. A remap is one
## line in KEYS, not a hunt through the scripts. Three contexts share the
## action names; each context decides what an action does, so the same key
## can mean throttle on the ground and thrust in space.

const KEYS := {
	"ship_throttle_up": [KEY_W],
	"ship_throttle_down": [KEY_S],
	"ship_steer_left": [KEY_A],
	"ship_steer_right": [KEY_D],
	"ship_roll_left": [KEY_A],
	"ship_roll_right": [KEY_D],
	"ship_rudder_left": [KEY_Q],
	"ship_rudder_right": [KEY_E],
	"ship_climb": [KEY_SPACE],
	"ship_descend": [KEY_CTRL],
	"ship_boost": [KEY_SHIFT],
	"ship_brake": [KEY_SPACE],
	"ship_gear": [KEY_G],
	"ship_lights": [KEY_L],
	"ship_engine_mode": [KEY_T],
	"ship_shields": [KEY_X],
	"ship_weapons": [KEY_V],
	"ship_target": [KEY_TAB],
	"ship_dampers": [KEY_Z],
	"ship_freelook": [KEY_ALT],
	"ship_fire": [],
}

const MOUSE_ACTIONS := {
	"ship_fire": MOUSE_BUTTON_LEFT,
}


static func install() -> void:
	# TAB is a game key now: take it away from UI focus cycling, or every
	# target press would also jump the focus ring around the HUD
	if InputMap.has_action("ui_focus_next"):
		InputMap.action_erase_events("ui_focus_next")
	if InputMap.has_action("ui_focus_prev"):
		InputMap.action_erase_events("ui_focus_prev")
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var keys: Array = KEYS[action]
		for k in keys:
			var ev := InputEventKey.new()
			ev.keycode = int(k)
			ev.physical_keycode = int(k)
			InputMap.action_add_event(action, ev)
	for action in MOUSE_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var mb := InputEventMouseButton.new()
		mb.button_index = int(MOUSE_ACTIONS[action])
		InputMap.action_add_event(action, mb)


static func down(action: String) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


static func held(action: String) -> bool:
	return down(action)
