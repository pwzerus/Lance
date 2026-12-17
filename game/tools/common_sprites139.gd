extends SceneTree
## Offline original pixel sprites for the common wardrobe. All drawing is
## integer-grid work, with one transparent pixel around the ink silhouette.
## Run --headless --path game --script res://tools/common_sprites139.gd -- --test-profile
const ROOT := "res://assets/art/commons139/"
const INK := "21191c"
var sheet: Image
var unit := 1.0
var failed := false

func start(w:int,h:int,scale_factor:float=1.0):
	sheet=Image.create(w,h,false,Image.FORMAT_RGBA8)
	unit=scale_factor

func dot(x:int,y:int,c:Color,width:int=1):
	var rect=Rect2i(x-width/2,y-width/2,width,width).intersection(Rect2i(Vector2i.ZERO,sheet.get_size()))
	if rect.has_area():sheet.fill_rect(rect,c)

func line(ink:String,points:Array,weight:float=1):
	var a=Vector2.ZERO
	var width=maxi(1,roundi(weight*unit))
	for k in range(0,points.size(),2):
		var b=(Vector2(points[k],points[k+1])*unit).round()
		if k>0:
			var count=maxi(1,ceili(maxf(absf(a.x-b.x),absf(a.y-b.y))))
			for i in count+1:
				var xy=a.lerp(b,float(i)/count)
				dot(roundi(xy.x),roundi(xy.y),Color(ink),width)
		a=b

func poly(ink:String,points:Array):
	var pts=PackedVector2Array()
	var y_low=sheet.get_height()
	var y_high=0
	for i in range(0,points.size(),2):
		var v=Vector2(points[i],points[i+1])*unit
		pts.append(v)
		y_low=mini(y_low,floori(v.y))
		y_high=maxi(y_high,ceili(v.y))
	var c=Color(ink)
	for y in range(maxi(0,y_low),mini(sheet.get_height(),y_high)):
		var scan=y+.5
		var xs=[]
		var a=pts[-1]
		for b in pts:
			if (a.y<=scan)!=(b.y<=scan):
				xs.append(roundi(a.x+(b.x-a.x)*(scan-a.y)/(b.y-a.y)))
			a=b
		xs.sort()
		for j in range(0,xs.size()-1,2):
			var l=maxi(0,xs[j])
			var r=mini(sheet.get_width(),xs[j+1])
			if r>l:sheet.fill_rect(Rect2i(l,y,r-l,1),c)

func oval(ink:String,x:float,y:float,w:float,h:float):
	var ring=[]
	for i in 40:
		var theta=i*TAU/40
		ring.append(x+cos(theta)*w)
		ring.append(y+sin(theta)*h)
	poly(ink,ring)

func outline():
	var base=sheet.duplicate()
	for y in range(1,sheet.get_height()-1):
		for x in range(1,sheet.get_width()-1):
			if base.get_pixel(x,y).a==0 and (base.get_pixel(x-1,y).a+base.get_pixel(x+1,y).a+base.get_pixel(x,y-1).a+base.get_pixel(x,y+1).a)>0:
				sheet.set_pixel(x,y,Color(INK))

func save(id:String, edge:bool=true):
	if edge:outline()
	if sheet.save_png(ROOT+id+".png")!=OK:
		push_error("Could not bake "+id)
		failed=true

func _initialize():
	if not OS.get_cmdline_user_args().has("--test-profile") or OS.has_feature("template"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	hats()
	for i in 4:coat(i)
	donkey()
	print("COMMON139 original plates ",not failed)
	quit(1 if failed else 0)

func hats():
	# The brim crosses the brow, never the eyes. The lower half stays
	# transparent so the player's actual head is drawn through both hats.
	start(82,68)
	poly("88502a",[16,20,21,9,29,4,48,2,60,7,65,19,60,24,19,25])
	poly("c58b40",[20,18,24,9,31,5,47,3,57,8,61,19,47,21,23,21])
	poly("eabc60",[24,15,27,9,35,5,50,6,54,11,47,16])
	line("ffe398",[26,11,33,7,41,6,51,7])
	for i in range(24,58,4):
		line("af7334",[i,12,i+1,14])
		line("f1cb73",[i+2,10,i+3,12])
	poly("512627",[18,15,39,17,62,13,64,21,19,24])
	line("ae4930",[21,17,36,19,53,17,61,15],2)
	poly("603823",[3,24,16,19,36,21,62,17,79,19,78,22,65,24,35,26,7,29])
	poly("c17d36",[3,24,16,19,35,21,62,17,79,19,66,21,31,24,5,27])
	line("ffd987",[4,24,16,20,33,22,60,18,75,19])
	for i in range(9,75,5):
		var y=25-int(i*.075)
		line("85532d",[i,y,i+2,y-2])
	line("efd482",[21,17,16,13,16,9])
	line("efbb54",[17,14,13,13,11,10])
	save("hat_straw139")
	start(86,68)
	line("704224",[25,24,32,44,40,54,51,56,61,45,65,22],2)
	line("42817b",[26,24,34,44,40,52,51,55,60,45,64,22])
	poly("6f3f22",[2,26,41,3,47,3,84,19,78,23,24,27,6,29])
	poly("ba7434",[4,25,42,3,46,3,82,19,54,21,30,22])
	poly("dc9d48",[17,21,42,3,46,3,66,17,46,20])
	poly("e8ba65",[29,19,43,3,45,3,53,17])
	for x in range(12,80,7):
		var base=24-int(x*.065)
		line("8e5627",[43,5,x,base])
		line("efc773",[44,6,x+2,base-1])
	line("83522c",[17,18,39,17,70,14])
	line("f9d682",[4,25,38,22,81,19])
	line("284a45",[7,27,44,24,81,21],2)
	line("6f9882",[38,5,43,2,48,4],2)
	save("hat_cone139")
	start(62,68)
	poly("202e32",[3,59,8,43,8,25,13,13,25,5,39,3,50,9,57,20,54,24,45,17,32,16,22,25,21,44,26,54,45,60,47,66,22,65])
	poly("37554e",[3,59,11,43,10,27,15,13,25,6,40,4,51,12,53,20,39,15,28,15,18,26,19,44,23,54,37,63,21,63])
	poly("547468",[12,30,16,14,27,7,39,5,48,12,33,11,22,15,17,24])
	line("7e9880",[13,23,17,14,27,8,39,6,45,10])
	line("233334",[11,41,14,33,14,47,8,55])
	line("799581",[9,57,15,52,19,46])
	line("b69054",[23,55,18,44,17,26,24,17,35,13,49,16,54,22],2)
	oval("b68539",23,55,4,4)
	oval("edd083",22,54,2,2)
	save("hat_hood139")
	start(55,68)
	poly("624537",[5,43,3,23,10,11,21,5,37,6,46,14,51,25,43,22,26,19,17,27,16,47,10,49])
	poly("ad8c62",[6,40,5,22,11,12,20,6,35,7,44,15,47,22,30,17,20,20,14,29,14,44,10,47])
	poly("d8bd8e",[7,25,11,13,23,7,34,9,41,15,32,15,17,18])
	for i in range(4):
		line("805c48",[21+i*4,7,12+i*9,16,7+i*10,22])
		line("e4ce9e",[22+i*4,8,14+i*9,15,9+i*10,21])
	line("f0d5a4",[10,45,9,31,15,22,24,16,38,17,46,20],2)
	line("77523b",[11,46,19,54,29,57,39,56,45,48],2)
	line("d6bc8d",[11,46,20,53,29,56,38,55,44,48])
	save("hat_coif139")

func coat(id:int):
	start(94,104)
	# A single piece spans the collar and the moving belt mesh. Tailoring
	# changes the neckline, hem, folds and fastenings as well as the dye.
	var palette=[
		["604535","8e6c4d","be9f70","e4cc96","f8e6bc"],
		["322434","582e32","843d34","af5939","d98650"],
		["301f1d","513028","7f482c","a76339","d99958"],
		["1e292b","313f3c","475f55","678575","a4b49a"]][id]
	var deep:String=palette[0]
	var shade:String=palette[1]
	var mid:String=palette[2]
	var light:String=palette[3]
	var edge:String=palette[4]
	var hem=91 if id==2 else 101
	poly(deep,[3,31,6,20,13,14,30,9,35,4,63,5,68,11,83,15,91,21,92,31,82,43,77,59,81,72,88,hem-3,64,hem,49,hem-3,27,hem,8,hem-3,16,71,20,57,13,42])
	poly(shade,[5,29,9,20,20,13,35,10,63,9,80,16,89,24,82,38,74,53,78,71,85,hem-4,62,hem-2,48,hem-6,29,hem-2,11,hem-5,21,62,20,47])
	poly(mid,[12,26,19,17,37,11,65,12,79,19,84,31,71,50,74,71,78,hem-6,65,hem-4,50,hem-9,26,hem-4,19,hem-6,28,62,24,45])
	poly(light,[16,22,31,15,40,16,48,29,63,14,76,21,75,34,67,29,57,48,33,47,25,34])
	line(edge,[14,21,30,15,38,16])
	for x in [22,34,58,72]:
		var d=-1 if x<46 else 1
		poly(shade,[x,66,x+3*d,hem-5,x+8*d,hem-4])
		line(light,[x,69,x+d,hem-7],2)
	if id==0:
		poly(shade,[18,26,28,36,37,43,24,39])
		poly(shade,[27,58,57,55,68,48,58,59,46,61])
		line(edge,[26,33,36,40,48,42])
		line(mid,[72,28,62,43,59,54],2)
		poly(deep,[33,6,46,12,64,7,55,19,51,38,46,22])
		line(edge,[32,8,42,17,47,18,51,32,56,17,64,10],2)
		for y in [21,25,29]:
			line("9b6334",[48,y,54,y-1])
		line(light,[12,94,29,96,50,92,62,96,84,94])
	elif id==1:
		poly(shade,[22,12,31,4,48,8,64,4,77,13,64,29,49,36,32,24])
		poly(mid,[22,12,34,4,49,9,64,5,73,14,57,27,48,31,33,20])
		line(edge,[24,11,36,21,49,27,61,21,68,15],2)
		line(deep,[20,34,29,43,60,53,73,50],3)
		line(light,[26,45,45,53,69,56],2)
		line(shade,[69,38,56,46,42,39],2)
		line("c39456",[13,95,35,95,53,93,67,97,84,94],2)
		for x in range(18,83,6):line("d7a964",[x,91,x+2,93,x+4,91])
	elif id==2:
		poly("a28b63",[10,20,34,8,42,14,61,13,67,9,87,21,77,33,26,32])
		poly(deep,[20,14,38,9,51,28,64,9,79,16,74,33,78,43,69,62,75,83,52,87,50,79,46,86,22,82,28,57,19,37])
		poly("965634",[23,16,37,11,48,29,46,63,29,60,29,44,23,37,27,29])
		poly("76402b",[65,12,75,16,70,32,75,42,65,62,54,63,54,31])
		line(edge,[26,16,36,14,46,29,45,56])
		line(light,[65,14,56,31,56,55])
		for y in range(32,58,6):
			line("dda952",[46,y,54,y+4])
			line("cf9853",[54,y,46,y+4])
			oval("e4a358",27,y,1.3,1.3)
			oval("e4a358",69,y,1.3,1.3)
	else:
		for i in range(9):
			var x=14+i*8
			var dx=(4-i)*1.7
			line(shade,[x,18,x+dx,46,x+dx,65,x,94],2)
			line(light,[x+2,20,x+dx+2,42,x+dx+2,64,x+2,95])
			for y in range(48,62,5):
				line(edge,[x+dx+2,y,x+dx+2,y+1])
		poly(deep,[31,5,40,2,64,3,69,15,58,21,58,64,52,64,52,21,33,14])
		poly("667966",[33,6,41,4,62,5,66,14,56,18,36,13])
		line(edge,[35,6,47,9,63,6])
		for y in [24,38,52]:
			line("70472a",[45,y,64,y+1],4)
			line("c9a261",[45,y-1,64,y])
			oval("dfb96f",59,y,2,2)
	# Belt and ties are intentionally offset in three-quarter view.
	if id==0:
		line(deep,[18,65,45,68,79,64],5)
		line("daaf67",[18,64,45,67,78,63],2)
		line("664529",[39,66,32,78,31,84],3)
		line("c08a40",[40,67,36,75,38,84],2)
		oval("af763b",40,66,4,4)
	else:
		poly("302023",[18,60,49,63,78,60,80,70,47,74,17,70])
		line("875030",[20,65,49,68,78,65],6)
		line("b17340",[19,62,46,65,78,62])
		line("dfa34a",[50,65,61,64,61,71,50,72,50,65],2)
		line("ffe1a0",[51,65,57,65])
		poly("452c20",[19,67,35,69,35,80,30,84,20,82,17,78])
		poly("78462b",[20,69,34,70,34,74,25,77,19,74])
		oval("e8bc61",26,75,1.5,1.5)
	save(["tunic_linen139","tunic_wool139","tunic_leather139","tunic_quilt139"][id])

func donkey():
	# The saddle, bit, limb hinges and planted sole match the same skin
	# rig as the horses. The narrower tail, cross and jaw are new silhouettes.
	# Coordinates below use a 1024 x 683 guide on a 512 x 342 pixel grid.
	start(512,342,.5)
	var shadow="4b3b37"
	var dark="30262a"
	var low="6c5850"
	var mid="8e7863"
	var sun="b7a07f"
	var sand="d9c7a2"
	var cream="f3e0b9"
	var bridle="492623"
	# Narrow stem with a shaggy brush, separated from the hind leg.
	line(dark,[231,220,194,220,168,240,149,280,136,348,127,436,102,521],22)
	line(low,[231,218,189,219,162,243,145,294,126,409,104,520],13)
	line(mid,[211,212,177,221,157,242,139,307,128,391],5)
	poly(dark,[109,470,119,500,113,541,102,589,90,608,90,593,79,622,70,630,72,612,59,624,52,596,63,547,78,524,91,502])
	poly("473537",[102,494,106,540,91,587,91,560,70,605,75,578,60,599,70,559,89,531])
	line("70544a",[92,521,78,551,69,580],4)
	line(low,[109,521,99,559,96,576],3)
	# Legs share the same root under the barrel as the opposite limbs.
	poly(shadow,[191,261,326,242,360,330,352,372,309,416,271,454,242,489,234,572,242,600,253,632,236,641,213,628,203,607,207,576,204,525,193,486,197,464,223,428,239,398,221,346])
	poly(low,[193,269,317,248,340,367,300,417,250,451,227,489,221,523,225,592,242,625,221,628,209,601,211,553,205,508,197,473,220,447,249,388,221,347])
	poly(mid,[216,330,289,351,275,406,256,436,223,464,208,468,233,424,246,385])
	poly(sun,[198,473,231,451,219,474,210,493])
	poly(dark,[199,486,233,495,234,516,229,579,242,617,229,634,212,619,211,598,210,561,205,528])
	line(low,[206,496,215,526,218,581,214,608],6)
	line("9d896e",[205,515,214,551,214,568],3)
	poly(shadow,[645,289,736,303,734,374,715,414,700,462,697,499,686,549,686,585,698,630,670,643,649,608,660,574,660,533,647,493,646,458,632,376])
	poly(low,[650,366,715,383,691,464,688,504,677,547,682,592,693,624,672,630,657,606,664,567,665,514,650,483])
	poly(mid,[675,369,710,373,690,461,669,482,671,424])
	poly("aa977d",[667,450,691,455,679,476,666,482])
	poly(dark,[652,481,689,473,695,498,685,556,685,585,699,627,671,634,652,604,660,568,660,527])
	line("645250",[683,485,679,509,674,553,676,590,684,614],7)
	line(low,[689,488,687,497,683,509],3)
	for x in [232,679]:
		var y=654 if x==232 else 659
		poly(dark,[x-19,y-40,x+11,y-47,x+28,y-31,x+45,y-3,x+45,y+1,x-9,y+1,x-14,y-15])
		poly("705344",[x-11,y-27,x+7,y-32,x+20,y-26,x+38,y-6,x-5,y-6])
		poly("ac8561",[x+4,y-30,x+16,y-31,x+34,y-8,x+18,y-7])
		line("ddba80",[x+12,y-29,x+26,y-12],4)
		line("453536",[x-4,y-8,x+38,y-6],4)
	# Barrel, rump and short, tall-necked mane.
	poly(shadow,[181,281,185,247,203,214,263,188,324,180,394,191,488,203,582,191,646,167,705,120,755,91,839,60,878,69,874,148,832,183,797,253,777,293,759,358,722,392,692,412,631,410,533,401,431,378,349,349,322,371,295,388,240,384,209,353,190,323])
	poly(low,[187,274,196,242,222,213,286,191,360,187,436,200,515,209,597,190,672,156,745,103,829,68,867,72,855,132,804,193,764,269,741,352,713,392,675,404,543,393,423,367,350,331,313,362,269,375,221,349,199,319])
	poly(mid,[189,260,214,221,262,199,323,186,397,194,518,218,615,189,689,147,744,107,822,74,856,88,795,191,762,242,737,308,686,366,609,354,495,332,357,297,345,315,317,331,293,349,270,333,236,324,197,305])
	poly(sun,[197,247,234,216,286,195,346,190,411,200,471,217,408,240,365,244,327,228,274,228,226,250,202,272])
	poly("ceba91",[224,227,260,207,305,196,357,197,381,203,314,204,273,211])
	poly("755e4c",[219,312,250,281,299,274,326,289,312,295,263,300,252,324,249,346,235,340])
	poly("a28a6e",[254,332,285,302,320,300,333,317,309,345,294,396,276,411,285,370])
	poly("c5ab85",[200,258,206,255,199,290,211,319,194,306])
	poly("bea583",[353,328,428,338,523,358,651,374,684,393,584,395,482,381,382,353])
	poly(sand,[386,347,488,363,639,387,557,388,448,369])
	poly("56463f",[738,282,747,330,722,380,701,414,678,433,686,371])
	poly(sun,[636,190,732,124,808,94,819,99,788,144,748,201,701,258,682,311,667,300,679,232])
	poly("b09a7a",[623,231,689,184,660,267,654,325,638,358,602,303])
	poly("625248",[748,248,770,192,797,148,845,110,854,133,819,177,783,251,762,303,755,285])
	poly("9e856d",[682,349,730,291,733,311,711,370,686,403,669,403])
	line("d7bd90",[684,188,727,148,760,126],6)
	# Cross marking continues out from under the pad at the withers.
	poly("453534",[615,182,660,166,662,193,696,243,717,315,692,269,672,247,678,286,641,218])
	poly(dark,[588,191,641,163,637,150,656,154,651,141,673,143,669,130,690,133,687,117,708,120,711,104,727,108,733,94,749,100,757,84,774,91,783,74,802,78,815,67,835,64,863,74,813,90,762,115,706,154,647,183])
	for i in 10:
		var x=664+i*16
		var y=151-i*8
		line("514043",[x,y,x-9,y-12],4)
	# Pale cheek, dark jaw, square muzzle and open eye.
	poly(shadow,[839,70,863,53,896,57,920,74,930,101,943,135,979,182,988,203,978,222,954,227,933,213,916,188,882,178,852,162,832,142])
	poly(mid,[846,80,864,58,897,62,918,81,930,128,949,158,927,182,887,169,853,147,835,124])
	poly(sun,[857,67,890,63,913,83,924,113,906,102,889,108,870,129,849,118])
	poly(low,[845,125,876,123,902,134,918,157,899,170,857,151])
	poly(sand,[911,132,930,137,972,180,982,203,975,218,953,222,933,207,921,178,897,166])
	poly(cream,[928,154,950,161,971,187,963,205,952,210,937,191])
	oval("725d53",971,201,10,14)
	oval(dark,973,200,6,9)
	line("4a3733",[944,211,952,215,968,214],3)
	oval("ddc69f",903,107,17,15)
	oval(dark,907,106,10,9)
	line(dark,[889,101,906,97,917,101],4)
	oval("804030",907,107,6,6)
	oval(INK,908,106,4,5)
	oval("fff6c2",910,103,2.7,2.7)
	line(dark,[852,59,873,64,888,81,913,86,904,77,918,81,908,67,887,55,865,53],7)
	line(bridle,[852,69,871,104,853,159],11)
	line("a4693b",[852,69,871,104,853,159],4)
	line(bridle,[870,99,925,180],10)
	line(bridle,[915,184,952,148],10)
	line("ae7545",[871,99,925,179,951,149],4)
	for pt in [Vector2(868,99),Vector2(929,179)]:
		oval("472d21",pt.x,pt.y,11,11)
		oval("cd9044",pt.x,pt.y,9,9)
		oval(dark,pt.x,pt.y,6,6)
		line("ffe085",[pt.x-6,pt.y-4,pt.x-3,pt.y-7,pt.x+3,pt.y-7],3)
	donkey_saddle()
	save("donkey")
	var base=sheet
	start(22,55)
	poly(dark,[8,53,2,29,2,16,5,5,10,2,15,4,20,18,19,29,13,53])
	poly(mid,[8,51,4,26,4,16,6,6,11,4,16,11,18,20,16,34,12,50])
	poly("6f423c",[10,47,6,25,7,13,10,8,14,12,15,22,12,40])
	line("b5725a",[10,39,8,24,9,14,11,11,13,17],2)
	line(sun,[6,31,4,21,6,12])
	save("donkey_ear")
	var ear=sheet
	start(512,393)
	sheet.blit_rect(base,Rect2i(Vector2i.ZERO,base.get_size()),Vector2i(0,51))
	sheet.blend_rect(ear,Rect2i(Vector2i.ZERO,ear.get_size()),Vector2i(425,24))
	sheet.blend_rect(ear,Rect2i(Vector2i.ZERO,ear.get_size()),Vector2i(409,29))
	save("donkey_icon",false)

func donkey_saddle():
	poly(INK,[392,184,453,203,560,199,603,177,633,244,642,301,563,330,456,316,393,288,377,253])
	poly("31423e",[396,189,461,208,566,201,601,183,628,245,637,298,565,323,457,310,397,285,382,251])
	line("c99854",[391,254,404,279,464,303,561,316,629,293,618,241],6)
	line("819480",[396,250,413,273,467,295,559,309,621,286,613,247],4)
	for x in range(415,600,18):
		var y=roundi(282+minf((x-415)*.24,29.0)-maxf(0,x-550)*.38)
		line("e4bb75",[x,y-6,x+4,y-11,x+10,y-4],3)
	poly("422020",[394,178,408,169,432,173,454,195,494,201,556,196,580,169,596,171,597,202,582,224,578,258,563,282,503,286,464,258,461,241,423,226])
	poly("763d2a",[404,181,415,174,429,180,451,201,494,212,564,201,580,178,592,177,588,201,572,225,570,256,556,276,509,277,469,241,434,223])
	line("b0683f",[410,182,438,209,477,222,546,221,571,211,586,184],8)
	line("d29958",[412,180,437,205,468,216,525,218,567,211],4)
	line("432627",[463,235,527,245,567,235],6)
	poly("3a211d",[520,249,548,247,557,344,535,401,504,392,525,341])
	line("895334",[535,253,541,341,520,393],18)
	line("ba7950",[530,257,536,338,515,391],3)
	line("362524",[523,302,557,301,559,327,523,328,523,302],11)
	line("d99a49",[523,302,557,301,559,327,523,328,523,302],5)
	line("ffe196",[524,302,552,301],3)
