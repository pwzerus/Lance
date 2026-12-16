extends "test_field136.gd"
## Independent of event order, camera translation, and side changes in flight.
var examined137:=0
var hidden137:=0
var bad137:={}

func frame136()->void:
	super.frame136()
	var b=match136.get_ref()
	if not is_instance_valid(b) or not is_instance_valid(b.effects) or not b.presentation_ready:return
	var actors:Array=b.effects.bodies
	var badge=b.fall_badge137
	if actors.size()!=2 or b.is_finished or b.paused:
		hidden137+=1
		if badge.is_visible_in_tree():bad137["stale"]=true
		return
	if not badge.is_visible_in_tree():bad137["missing"]=true
	var pin=b._fall_pin137(actors)
	if pin.is_empty() or pin!=b._fall_pin137([actors[1],actors[0]]):
		bad137["identity"]=true
		return
	examined137+=1
	var mine=actors[0] if actors[0].fighter.direction==1 else actors[1]
	var point=mine.get_global_transform_with_canvas()*(mine.visual.detached_pose.torso_transform*Vector2(0,-43))
	var actual=badge.get_global_transform_with_canvas()*pin.anchor
	if actual.distance_to(point)>.5:bad137["wrong torso"]=true
	if not b.combat_safe_rect().grow(-24).has_point(pin.centre):bad137["cropped"]=true
	var projected:Transform2D=badge.get_global_transform_with_canvas().affine_inverse()*mine.get_global_transform_with_canvas()
	var icon:=Rect2(pin.centre-Vector2(24,22),Vector2(48,47))
	for local_point in mine.body_points():
		if icon.has_point(projected*local_point):
			bad137["covered player"]=true
			break

func run()->void:
	await super.run()
	var path=directory136+"/report.json"
	if not FileAccess.file_exists(path):return
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	check(hidden137>0 and (need136<2 or examined137>15),"Insufficient pin coverage")
	check(bad137.is_empty(),"Player marker "+str(bad137))
	report.marker={"double":examined137,"hidden":hidden137,"errors":bad137}
	report.passed=failures.is_empty()
	report.failures=failures
	var out=FileAccess.open(path,FileAccess.WRITE)
	if out==null:quit(2);return
	out.store_string(JSON.stringify(report))
	out.close()
