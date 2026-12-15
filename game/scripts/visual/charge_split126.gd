extends CanvasLayer
## The opponent window draws the existing world canvas. Bodies, animation,
## input, contact effects and audio are owned only by the main battle.
var surface := SubViewport.new()
var picture := TextureRect.new()
var painted_field := TextureRect.new()
var seam := ColorRect.new()
var fraction := 0.0
var world_to_panel := Transform2D.IDENTITY

func setup(field_texture: Texture2D) -> void:
	layer = 2
	surface.disable_3d = true
	surface.gui_disable_input = true
	surface.world_2d = get_viewport().world_2d
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(surface)
	var scenery := CanvasLayer.new()
	scenery.layer = -20
	surface.add_child(scenery)
	painted_field.texture = field_texture
	painted_field.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scenery.add_child(painted_field)
	picture.texture = surface.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	seam.color = Color("ad996e")
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(seam)
	hide()

func frame(amount: float, screen: Vector2, opponent: Vector2, zoom: float, shared: Transform2D, background: TextureRect, pressure: float = 0.0) -> void:
	fraction = amount
	visible = amount > .001
	surface.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if visible else SubViewport.UPDATE_DISABLED
	if not visible: return
	var panel := Vector2(screen.x,screen.y*.5)
	var scale_to_display := get_viewport().get_stretch_transform().get_scale()
	var pixels := Vector2i((panel*scale_to_display).ceil()).max(Vector2i.ONE)
	if surface.size != pixels: surface.size = pixels
	picture.size = panel
	seam.position = Vector2(0,panel.y-2)
	seam.size = Vector2(panel.x,2)
	seam.modulate.a=amount
	picture.modulate.a=smoothstep(0,.55,amount)
	var foot := Vector2(panel.x*(.71-.066*pressure),panel.y*.91)
	var following := Transform2D(0,Vector2.ONE*zoom,0,foot-opponent*zoom)
	world_to_panel = shared.interpolate_with(following,amount)
	surface.canvas_transform = world_to_panel.scaled(Vector2(pixels)/panel)
	var image_size := Vector2(maxf(panel.x+280,panel.y*1.8),0)
	image_size.y = image_size.x/painted_field.texture.get_size().aspect()
	var margin=maxf(0.0,(image_size.x-panel.x)*.5-2.0)
	var field_origin:=Vector2((panel.x-image_size.x)*.5-margin*clampf((opponent.x-720.0)/2350.0,-1,1),foot.y-28-image_size.y*.59)
	painted_field.size = background.size.lerp(image_size,amount)*Vector2(pixels)/panel
	painted_field.position = background.position.lerp(field_origin,amount)*Vector2(pixels)/panel

func contains_point(point: Vector2) -> bool:
	return visible and picture.get_rect().has_point(point)

func unproject(point: Vector2) -> Vector2:
	return world_to_panel.affine_inverse()*(point-picture.position)
