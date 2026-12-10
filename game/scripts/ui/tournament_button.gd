extends StyleBox
## Shared vector plate for camp and match controls, drawn only on UI redraw.
## Clipped corners follow the shield and banner geometry used in the camp.
# Face, rim, upper bevel, lower bevel and rivet.
const PAL = {
	"green": [Color("283c34"), Color("637563"), Color("42594a"), Color("15251f"), Color("b59c64")],
	"green_hover": [Color("354d3f"), Color("bbac78"), Color("59715b"), Color("203329"), Color("dfc58d")],
	"green_down": [Color("1b2e26"), Color("8a9474"), Color("14221c"), Color("415543"), Color("ac9767")],
	"brass": [Color("c5a265"), Color("efd399"), Color("dec188"), Color("796039"), Color("765d33")],
	"brass_hover": [Color("d6b579"), Color("ffdf9c"), Color("efcf96"), Color("8e6f44"), Color("80643a")],
	"brass_down": [Color("ac8c53"), Color("dcbf80"), Color("826739"), Color("c6ab72"), Color("68522e")],
	"disabled": [Color("25302b"), Color("4b564a"), Color("323d36"), Color("202a25"), Color("636d5e")]
}
@export_storage var finish: String = "green"

func _init(variant: String = "green")->void:
	finish=variant
	content_margin_left=16
	content_margin_right=16
	content_margin_top=10
	content_margin_bottom=10

func _outline(bounds: Rect2, cut: float)->PackedVector2Array:
	var a:=bounds.position
	var b:=bounds.end
	return PackedVector2Array([
		Vector2(a.x+cut,a.y), Vector2(b.x-cut,a.y), Vector2(b.x,a.y+cut), Vector2(b.x,b.y-cut),
		Vector2(b.x-cut,b.y), Vector2(a.x+cut,b.y), Vector2(a.x,b.y-cut), Vector2(a.x,a.y+cut)
	])

func _draw(canvas: RID, rect: Rect2)->void:
	if rect.size.x<8 or rect.size.y<8:return
	var cut:=minf(6.0,minf(rect.size.x,rect.size.y)*.18)
	if finish=="focus":
		var ring:=_outline(rect.grow(-3),maxf(1,cut-1))
		ring.append(ring[0])
		RenderingServer.canvas_item_add_polyline(canvas,ring,PackedColorArray([Color("fff2c4")]),2.0,true)
		return
	var colors:Array=PAL[finish]
	var frame:=_outline(rect.grow(-.5),cut)
	RenderingServer.canvas_item_add_polygon(canvas,frame,PackedColorArray([colors[0]]))
	frame.append(frame[0])
	RenderingServer.canvas_item_add_polyline(canvas,frame,PackedColorArray([colors[1]]),1.0,true)
	var a:=rect.position+Vector2(cut+2,2)
	var b:=rect.end-Vector2(cut+2,2)
	RenderingServer.canvas_item_add_line(canvas,a,Vector2(b.x,a.y),colors[2],1.0)
	RenderingServer.canvas_item_add_line(canvas,Vector2(a.x,b.y),b,colors[3],2.0)
	# Slim tabs keep their inscriptions clear. Broad plates have two stamped rivets.
	if rect.size.x>=118 and rect.size.y>=36:
		for x in [rect.position.x+9.0,rect.end.x-9.0]:
			var mid:=Vector2(x,roundf(rect.get_center().y))
			if rect.size.y>=52 and finish!="disabled":
				# A chased end strip frames the wide actions like a tournament nameplate.
				var upper:=Vector2(x,rect.position.y+7)
				var lower:=Vector2(x,rect.end.y-7)
				RenderingServer.canvas_item_add_line(canvas,upper,mid-Vector2(0,5),colors[2],1.0)
				RenderingServer.canvas_item_add_line(canvas,mid+Vector2(0,5),lower,colors[2],1.0)
			RenderingServer.canvas_item_add_polygon(canvas,PackedVector2Array([
				mid+Vector2(-2.5,0),mid+Vector2(0,-2.5),mid+Vector2(2.5,0),mid+Vector2(0,2.5)]),PackedColorArray([colors[4]]))
			RenderingServer.canvas_item_add_rect(canvas,Rect2(mid-Vector2.ONE,Vector2.ONE),colors[2])
