extends RefCounted

## Positions are in the logical battle viewport, after letterboxing. Never
## sample an OS cursor, camera transform, active opponent or frame duration.
const LEAN_DEAD_ZONE := 10.0
const LEAN_TRAVEL := 116.0
const COAST_ON := 88.0
const COAST_OFF := 52.0
const AIM_SCALE := .78
var roles := {}
var origins := {}
var lean := 0.0
var aim := Vector2.ZERO
var coasting := false

func press(id: int, point: Vector2, midline: float) -> bool:
	if roles.has(id): return false
	var role := "lean" if point.x<midline else ("boost" if roles.find_key("aim")!=null else "aim")
	if roles.values().has(role): return false
	roles[id]=role
	origins[id]=point
	if role=="aim": aim=point
	return true

func drag(id: int, point: Vector2) -> float:
	match roles.get(id,""):
		"lean":
			var delta: Vector2 = point-origins[id]
			lean = -signf(delta.y)*clampf((absf(delta.y)-LEAN_DEAD_ZONE)/LEAN_TRAVEL,0.0,1.0)
			# Drag inwards to stop spurring without losing the chosen posture.
			if delta.x>=COAST_ON: coasting=true
			elif delta.x<=COAST_OFF: coasting=false
		"aim":
			var movement := (point.y-aim.y)*AIM_SCALE
			aim=point
			return movement
	return 0.0

func release(id: int) -> void:
	match roles.get(id,""):
		"lean":
			lean=0.0
			coasting=false
		"aim": aim=Vector2.ZERO
	roles.erase(id)
	origins.erase(id)

func boosting() -> bool:
	if roles.is_empty(): return false
	return roles.find_key("boost")!=null or (not coasting and roles.find_key("lean")!=null)

func clear() -> void:
	roles.clear()
	origins.clear()
	lean=0.0
	aim=Vector2.ZERO
	coasting=false
