extends "res://tools/common_sprites139.gd"
## GEAR-158. Original game silhouettes, authored on a one-pixel grid.
## Run --headless --script res://tools/wardrobe158.gd -- --test-profile
const NAMES=["courier","dyer","scout","scale","falcon","dawn"]
const GOLD=["502b21","8e4d23","c28738","f2c462","fff0ae"]
const IRON=["202136","343951","596785","8ca5b7","e4eaf0"]
const RED=["371928","632035","a83440","dc604e","ffac6c"]
const PINE=["15292c","204138","34715b","67a376","b1cc89"]
const BLUE=["191e38","272f59","355588","5688ad","8bcacb"]
const RUSSET=["361e24","5d3027","975033","ce8243","efb56a"]

func _initialize():
	if not OS.get_cmdline_user_args().has("--test-profile") or OS.has_feature("template"):
		quit(2)
		return
	civilian_hats()
	for i in range(2,6):helm(i)
	for i in 6:garment(i)
	print("GEAR158 baked 12 sprites ",not failed)
	quit(1 if failed else 0)

func stud(x:int,y:int,size:int=1):
	oval(GOLD[0],x,y,size+1,size+1)
	oval(GOLD[2],x,y,size,size)
	dot(x,y-1,Color(GOLD[4]),size)

func civilian_hats():
	start(78,68)
	poly(PINE[0],[12,20,17,9,28,5,42,3,55,6,62,17,75,14,66,23,33,26,12,23])
	poly(PINE[2],[16,19,20,10,33,6,45,5,55,8,60,17,38,21])
	poly(PINE[3],[23,12,42,5,52,8,38,10,30,15])
	line(PINE[4],[28,9,38,6,45,6])
	# Swept felt brim with a gilt clasp and a split pheasant feather.
	poly(PINE[1],[9,10,30,16,47,18,73,15,59,23,29,25,14,21])
	poly(PINE[2],[11,11,29,17,48,19,71,16,58,21,28,22,16,20])
	line(GOLD[3],[10,10,31,16,46,17,73,15])
	line(PINE[3],[13,12,28,18,43,19])
	poly(RUSSET[1],[2,3,14,3,23,9,26,17,16,13])
	poly(GOLD[3],[3,3,12,4,19,8,15,8,22,11,15,11,23,14,17,13,8,8])
	line(GOLD[4],[3,3,15,6,25,16])
	stud(25,17,3)
	save("hat_courier158")
	start(62,68)
	poly(RED[0],[6,16,16,6,34,2,47,6,53,14,52,22,24,24,15,35,17,51,4,61,8,40,3,29])
	poly(RED[2],[6,18,18,7,31,4,40,5,49,10,51,20,25,24,14,32,11,48,6,55,8,35])
	for j in 3:
		line(RED[1],[9+j*4,26,13+j*4,16,27+j*4,8,35+j*4,6],3)
		line(RED[3],[10+j*4,24,16+j*4,15,28+j*4,8])
	oval(RED[1],29,19,25,7)
	poly(RED[3],[5,18,14,14,31,14,52,18,48,21,26,18,10,21])
	line(RED[4],[9,16,17,14,30,14])
	line(RED[2],[7,22,23,19,47,22],2)
	line(GOLD[3],[10,24,25,21,44,23])
	line(RED[3],[11,27,6,33,10,41,9,50])
	stud(15,22,2)
	save("hat_dyer158")

func helm(i:int):
	var p=RUSSET if i==3 else IRON
	start(78 if i==2 else 58,68)
	var x=10 if i==2 else 0
	# Rolled neck guard and articulated cheek plate, behind the brow.
	poly(p[0],[x+7,17,x+22,17,x+17,34,x+19,46,x+10,53,x+2,48,x+6,37])
	for j in range(4):
		var y=26+j*6
		line(p[2],[x+7,y-5,x+4,y,x+13,y+3,x+16,y],4)
		line(p[3],[x+4,y,x+13,y+3,x+16,y])
		stud(x+9,y,1)
	if i==3:
		poly(p[1],[4,23,11,13,28,2,42,9,51,21,50,25,6,28])
		poly(p[2],[9,23,16,13,28,3,43,12,48,21])
		poly(p[3],[15,18,28,4,36,10,41,20,28,19])
		line(GOLD[3],[28,3,34,13,35,22],3)
		line(GOLD[4],[28,3,32,11,34,17])
		poly(IRON[0],[33,20,38,20,42,39,36,41])
		line(GOLD[2],[35,22,39,38],3)
		line(GOLD[4],[34,22,38,36])
	else:
		oval(p[0],x+28,23,23,18)
		# Cut the dome at brow height. The eye opening is real alpha.
		sheet.fill_rect(Rect2i(x+16,23,36,22),Color.TRANSPARENT)
		poly(p[2],[x+6,22,x+11,13,x+19,8,x+31,5,x+43,11,x+49,21])
		poly(p[3],[x+15,18,x+19,10,x+31,6,x+41,11,x+44,19,x+29,18])
		line(p[4],[x+17,15,x+21,10,x+30,7,x+37,9],2)
		line(p[1],[x+27,7,x+33,13,x+34,21],2)
		line(p[4],[x+29,7,x+35,13,x+36,19])
	line(p[0],[x+5,24,x+29,21,x+50,22],5)
	line(GOLD[2] if i!=2 else p[3],[x+6,23,x+29,20,x+49,21],2)
	for j in 5:stud(x+9+9*j,23 if j<2 else 21)
	if i==2:
		poly(p[1],[3,29,17,20,36,18,59,18,75,23,42,23,11,30])
		line(p[3],[4,28,16,21,32,19,57,18,74,22],2)
		line(p[4],[6,27,17,21,28,20])
		line(GOLD[2],[23,25,30,47,40,52,48,50],2)
	if i==4:
		poly(RED[0],[3,21,6,9,16,3,35,2,43,8,24,10,12,14])
		line(RED[2],[4,17,9,9,18,5,33,4,40,7],4)
		line(RED[3],[6,13,13,6,23,3,34,3])
		line(GOLD[3],[5,21,11,13,25,8,42,8],2)
		poly(p[2],[7,24,17,22,21,28,18,36,23,44,18,49,9,42])
		line(GOLD[3],[17,23,20,29,17,36,21,44,18,48])
		stud(14,28,3)
		line(p[3],[31,20,55,22],3)
		line(GOLD[3],[19,45,28,52,38,53,44,51])
	if i==5:visor()
	save("hat_"+NAMES[i]+"158")

func visor():
	poly(IRON[0],[9,19,43,19,53,26,56,35,46,50,39,58,14,54,6,44])
	poly(IRON[2],[8,33,32,36,54,32,48,44,41,54,23,52,12,47])
	poly(IRON[3],[32,36,54,32,46,43,38,49])
	line(GOLD[2],[10,38,21,49,36,53,43,51,49,44],3)
	line(GOLD[4],[14,42,22,48,36,52,43,50])
	poly(IRON[2],[8,20,35,18,51,21,54,24,32,25,17,30])
	poly(IRON[3],[15,26,33,20,48,21,51,23,30,23])
	line(IRON[4],[20,23,34,19,48,20])
	poly(IRON[1],[14,32,38,29,51,28,55,34,39,46,24,43])
	poly(IRON[2],[17,32,41,30,52,29,53,34,39,43,26,41])
	poly(IRON[3],[39,31,51,29,53,33,40,41])
	line(IRON[4],[22,31,40,30,51,28])
	line(GOLD[3],[39,29,40,43])
	for j in range(4):
		line(IRON[0],[23+4*j,34,25+4*j,38])
		line(IRON[3],[24+4*j,34,26+4*j,38])
	stud(13,29,4)
	line(GOLD[3],[19,9,27,3,37,8],2)

func garment(i:int):
	start(94,104)
	var p=[PINE,BLUE,PINE,RUSSET,RED,IRON][i]
	var seam=[GOLD,IRON,GOLD,GOLD,GOLD,GOLD][i]
	var hem=[91,100,99,95,98,101][i]
	poly(p[0],[3,30,6,19,14,14,32,9,38,5,61,5,68,10,85,16,91,24,84,39,77,59,87,hem-4,62,hem,49,hem-6,28,hem,7,hem-4,18,59,13,42])
	poly(p[1],[5,28,9,19,26,13,35,10,63,9,82,16,89,25,74,52,77,69,84,hem-6,64,hem-2,48,hem-10,27,hem-2,10,hem-5,21,58,19,43])
	poly(p[2],[14,18,36,10,64,11,81,19,76,41,69,58,75,81,78,hem-6,64,hem-4,48,hem-12,24,hem-5,17,hem-7,24,64,22,48])
	poly(p[3],[27,19,36,13,56,13,73,20,67,41,59,57,47,63,35,53,33,39,23,30])
	for x in [22,36,53,67]:
		var j=1 if x>46 else -1
		poly(p[1],[x,64,x+2*j,hem-5,x+8*j,hem-7])
		line(p[3],[x,70,x+j,hem-9],2)
	if i!=5:
		line(seam[2],[11,hem-8,29,hem-5,48,hem-11,63,hem-5,83,hem-8],2)
		line(seam[3],[13,hem-9,29,hem-6,48,hem-12,63,hem-6,81,hem-9])
	match i:
		0:
			poly(PINE[0],[4,24,26,12,50,18,71,10,90,22,79,36,55,43,34,39,10,31])
			poly(PINE[2],[5,22,33,10,56,17,70,11,88,21,73,32,55,39,28,35,9,29])
			for k in 4:line(PINE[3],[11+k*8,26+k*2,30+k*4,16],2)
			line(GOLD[3],[7,28,23,34,54,40,73,34,86,26],2)
			line(RUSSET[0],[67,12,21,69],9)
			line(RUSSET[2],[67,12,21,69],6)
			line(GOLD[3],[65,11,21,66])
			stud(48,35,3)
		1:
			for x in [26,68]:
				line(RUSSET[0],[x,12,x+3,33],6)
				line(RUSSET[3],[x,12,x+3,33],3)
			poly(BLUE[0],[27,25,73,25,72,60,80,94,31,97,19,93,28,61])
			poly(BLUE[2],[29,27,71,27,70,58,77,91,31,95,22,91,30,62])
			line(BLUE[4],[29,29,69,29],2)
			for x in range(31,70,9):line(BLUE[3],[x,31,x-3,51,x,59],2)
			for y in [83,88]:line("d8c89d",[23,y,40,y+2,74,y-1],2)
			stud(33,26,2)
			stud(66,26,2)
		2:
			for y in range(22,89,4):
				for x in range(19,78,5):
					if 29<x and x<69 and y<72:continue
					line(IRON[0],[x-2,y-1,x,y+2,x+2,y-1],2)
					line(IRON[3],[x-1,y,x,y+1,x+1,y])
			poly(PINE[1],[27,13,41,12,53,24,65,11,74,15,68,53,72,91,48,82,27,91,32,60])
			for x in [29,69]:line(GOLD[3],[x,15,x+2,41,x,86])
			for j in 3:
				var n=8+4*j
				line(PINE[3],[51-n,36+j*9,51,26+j*7,51+n,37+j*9],4)
			line(GOLD[3],[51,25,51,56],2)
		3:
			for row in 9:
				var y=17+row*8
				var w=3 if row in [0,1,2,7,8] else 2
				for j in range(-w,w+1):
					var x=47+9*j+row%2*4
					poly(RUSSET[0],[x-5,y,x+5,y,x+5,y+8,x,y+12,x-5,y+8])
					poly(RUSSET[2] if j<0 else RUSSET[3],[x-4,y+1,x+4,y+1,x+4,y+7,x,y+10,x-4,y+7])
					line(GOLD[3],[x-3,y+4,x-3,y+7,x,y+9])
					dot(x,y+3,Color(GOLD[4]))
		4:
			for j in range(6):
				var x=22+10*j
				line(RED[1],[x,17,x+1,52,x,84],2)
				for y in range(21+j%2*4,87,9):stud(x,y)
			for y in [25,41,55]:
				line(RUSSET[0],[41,y,58,y],6)
				line(RUSSET[2],[42,y,57,y],3)
				stud(51,y,2)
			for s in [-1,1]:
				line(GOLD[3],[51,38,51+s*13,27,51+s*20,17],2)
				line(GOLD[2],[51,38,51+s*15,31])
		5:
			for j in range(-4,5):
				var x=50+7*j
				line(IRON[1],[x,19,50+j*6,40,50+j*3,64],3)
				line(IRON[4] if j>=0 else IRON[3],[x+2,18,52+j*6,40,52+j*3,63],2)
			for j in range(4):
				var y=65+j*7
				poly(IRON[0],[21-j*2,y,76+j*2,y,80+j*2,y+8,50,y+14,16-j*2,y+7])
				line(IRON[2],[20-j*2,y+3,49,y+9,76+j*2,y+4],6)
				line(IRON[4],[20-j*2,y+2,49,y+8,76+j*2,y+3])
				for x in [27,69]:stud(x,y+6)
			for j in 8:
				var pt=Vector2(50,34)+Vector2.RIGHT.rotated(j*PI/4)*16
				line(GOLD[2],[50,34,pt.x,pt.y],3)
				line(GOLD[4],[50,34,pt.x,pt.y])
			stud(50,34,7)
			oval(BLUE[1],50,34,4,4)
			dot(49,32,Color(BLUE[4]),3)
	fasten(i)
	save("coat_"+NAMES[i]+"158")

func fasten(i:int):
	var piping=GOLD if i>1 else RUSSET
	line(INK,[32,11,38,17,50,21,60,19,68,11],8)
	line(piping[2],[32,11,38,17,50,21,60,19,68,11],4)
	line(piping[4],[31,10,38,16,50,20,60,18,68,10])
	line(INK,[20,60,47,64,75,61],10)
	line(RUSSET[1],[20,60,47,64,75,61],7)
	line(RUSSET[3],[20,58,47,62,75,59])
	line(GOLD[2],[45,60,56,60,56,68,45,68,45,60],3)
	line(GOLD[4],[45,67,45,60,56,60])
	line(GOLD[3],[51,64,58,64],2)
	for x in [25,34,64,71]:stud(x,62)
	if i<=1:
		var x=25 if i==0 else 65
		poly(INK,[x-11,59,x+11,59,x+11,76,x+6,81,x-8,81,x-12,74])
		poly(RUSSET[2],[x-9,61,x+9,61,x+9,74,x+6,79,x-7,79,x-10,73])
		line(RUSSET[0],[x-10,65,x,72,x+9,65],3)
		line(RUSSET[4],[x-10,64,x,71,x+9,64])
		stud(x,70,2)
