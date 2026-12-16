extends SceneTree
## Compare the old immediate garment and the reusable surfaces at the exact
## same pixel coordinates. Test images are never part of a timing sample.
const HorseSkin137=preload("res://scripts/visual/horse_skin.gd")
const Gait=preload("res://scripts/visual/horse_gait.gd")
var preview:Node2D
var skin
var old:=false
var reference:=ArrayMesh.new()
var tint:=Color.WHITE

func _initialize()->void:call_deferred("run")

func paint()->void:
	if skin.caparison==null:return
	if old:
		preview.draw_mesh(reference,skin.coat,Transform2D.IDENTITY,tint)
		skin._cloth_vertices136()
		RenderingServer.canvas_item_add_triangle_array(preview.get_canvas_item(),skin.cloth_indices,skin.cloth_points,PackedColorArray([tint]),skin.cloth_uv,PackedInt32Array(),PackedFloat32Array(),skin.caparison.get_rid())
	else:skin.draw(preview,tint)

func run()->void:
	var path:=""
	var directory:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--folder="):directory=arg.trim_prefix("--folder=")
	if path.is_empty() or directory.is_empty() or FileAccess.file_exists(path) or not root.get_node("GameState").save_path.contains("qa_") or not "--test-profile" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(directory)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(640,440)
	skin=HorseSkin137.new()
	preview=Node2D.new()
	root.add_child(preview)
	preview.position=Vector2(320,345)
	preview.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	preview.draw.connect(paint)
	await process_frame
	var rows:=[]
	var bad:=[]
	var frames:={}
	for i in range(12):
		var style=["velvet","linen","wool"][i%3]
		preview.scale.x=-1 if i%2 else 1
		tint=Color(.79,.82,.89) if i>=6 else Color.WHITE
		skin.set_caparison(style,"bend")
		var phase:=.791*i
		var pose=Gait.body(phase,470.0,true,.78,.75)
		skin.advance_cloth(.016,470,.75,phase)
		skin.update(pose,Gait.leg(1,phase,470,true,.78),Gait.leg(3,phase,470,true,.78))
		frames[skin.mesh.get_instance_id()]=true
		if i==0:
			var arrays=[]
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=skin.vertices
			arrays[Mesh.ARRAY_TEX_UV]=skin.uvs
			arrays[Mesh.ARRAY_INDEX]=skin.indices
			reference.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES|Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
			reference.custom_aabb=AABB(Vector3(-320,-330,-1),Vector3(650,440,2))
		reference.surface_update_vertex_region(0,0,skin.vertices.to_byte_array())
		old=true
		preview.queue_redraw()
		await RenderingServer.frame_post_draw
		var a=root.get_texture().get_image()
		old=false
		preview.queue_redraw()
		await RenderingServer.frame_post_draw
		var b=root.get_texture().get_image()
		var changed:=0
		var worst:=0.0
		if a.get_width()<420 or a.get_height()<250 or a.get_pixel(320,218)==a.get_pixel(0,0):bad.append("missing horse "+str(i))
		if a.get_data()!=b.get_data():
			for y in range(a.get_height()):
				for x in range(a.get_width()):
					var delta=a.get_pixel(x,y)-b.get_pixel(x,y)
					var diff=maxf(absf(delta.r),maxf(absf(delta.g),absf(delta.b)))
					if diff>.0:changed+=1
					worst=maxf(worst,diff)
		if worst>2.01/255.0 or i in [0,7]:
			a.save_png(directory+"/before"+str(i)+".png")
			b.save_png(directory+"/after"+str(i)+".png")
		if worst>2.01/255.0:bad.append(i)
		rows.append({"style":style,"changed":changed,"peak":worst})
	if skin.cloth_pair137.size()!=2 or frames.size()!=2:bad.append("buffer count")
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows":rows,"passed":bad.is_empty(),"failures":bad}))
	f.close()
	quit(0 if bad.is_empty() else 1)
