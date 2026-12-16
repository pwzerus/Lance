extends "res://scripts/battle.gd"
var log137=[]
var count137:=0
func _update_views()->void:
	count137+=1
func _consume_events(events:Array)->void:
	log137.append_array(events)
func dispose137()->void:
	for node in [charge_split.surface,charge_split.picture,charge_split.painted_field,charge_split.seam,charge_split]:
		node.free()
