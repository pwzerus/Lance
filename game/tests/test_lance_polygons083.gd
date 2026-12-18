extends SceneTree
const Lance=preload("res://scripts/visual/lance_art.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var report=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report=arg.trim_prefix("--report=")
	if report.is_empty() or FileAccess.file_exists(report) or OS.get_environment("GALUMU_MEMORY_BOUND")=="": quit(2);return
	var rng=RandomNumberGenerator.new()
	rng.seed=830011
	var bad=[]
	var checked=0
	for i in range(36000):
		var stats={"lance_type":["standard","long","stout","light"][i%4],"lance_quality":i%6}
		var length=rng.randf_range(150,330)
		var angle=rng.randf_range(-.65,.55)
		var hand=Vector2(rng.randf_range(-75,75),rng.randf_range(-270,-190))
		var recoil=rng.randf_range(-1,1)
		var rear=i%3==0
		var start=-Lance.BUTT145 if rear else -Lance.GRIP_BACK144
		var end=-Lance.GRIP_BACK144 if rear else length-16
		var upper=[]
		var lower=[]
		var count=Lance.REAR_SAMPLES144 if rear else Lance.FRONT_SAMPLES144
		for step in count:
			var d=lerpf(start,end,float(step)/(count-1))
			var radius=Lance.radius(stats,d,length)
			upper.append(Vector2(d,-radius))
			lower.push_front(Vector2(d,radius))
		var polygon=Lance._mapped(upper+lower,hand,angle,length,false,recoil)
		checked+=1
		var triangles=Lance._rear_indices144 if rear else Lance._shaft_indices
		var invalid=triangles.size()!=6*(count-1)
		for j in range(0,triangles.size(),3):
			var a=polygon[triangles[j]]
			if (polygon[triangles[j+1]]-a).cross(polygon[triangles[j+2]]-a)<=0:invalid=true
		if invalid or Geometry2D.triangulate_polygon(polygon).is_empty():
			if bad.size()<8: bad.append({"stats":stats,"hand":str(hand),"angle":angle,"length":length,"recoil":recoil,"rear":rear,"points":str(polygon)})
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"checked":checked,"invalid_examples":bad},"\t"))
	print("LANCE_POLYGONS083 checked=",checked," invalid_examples=",bad.size())
	quit(0 if bad.is_empty() else 1)
