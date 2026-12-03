extends "res://scripts/battle.gd"
## Load only after GameState autoload exists. The real pointer/AI/physics
## methods remain inherited; presentation construction is omitted for small QA.
var consumed: Array = []
var view_updates = 0
var probe_ready122 = false

func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	set_process_unhandled_input(false)
	probe_ready122=true

func _consume_events(events: Array) -> void:
	consumed.append_array(events)

func _update_views() -> void:
	view_updates+=1
