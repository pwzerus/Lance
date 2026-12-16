extends "test_paired137.gd"
## Measure the two mounted solves without enabling the serial trace path.
## Both worker timestamps belong to one job. Read only after successful join.
class Sample137:
	extends "res://scripts/core/joust_match.gd"
	var sent137:=0
	var started137:=0
	var done137:=0
	var returned137:=0
	var timings137=[]
	var totals137=[0,0,0,0,0]
	var peaks137=[0,0,0,0]

	func _start_pair_task123(rider,value:Dictionary,targets:Dictionary,delta:float)->int:
		sent137=Time.get_ticks_usec()
		var ticket=super._start_pair_task123(rider,value,targets,delta)
		returned137=Time.get_ticks_usec()
		return ticket

	func _worker_pair123(rider,value:Dictionary,targets:Dictionary,delta:float)->void:
		started137=Time.get_ticks_usec()
		super._worker_pair123(rider,value,targets,delta)
		done137=Time.get_ticks_usec()

	func _wait_pair_task123(ticket:int)->int:
		var before=Time.get_ticks_usec()
		var code=super._wait_pair_task123(ticket)
		var end=Time.get_ticks_usec()
		if code==OK and phase=="charge":
			var spans=[started137-sent137,done137-started137,before-returned137,end-before]
			totals137[4]+=1
			for i in range(4):
				totals137[i]+=spans[i]
				peaks137[i]=maxi(peaks137[i],spans[i])
			if end-sent137>5000 and timings137.size()<32:
				timings137.append([time_elapsed,returned137-sent137,end-sent137,spans])
		return code

var traced137
func make_match137(mode,player,enemy,random_seed):
	traced137=Sample137.new(mode,player,enemy,random_seed)
	return traced137

func play(n:int,option:int,campaign:bool)->Dictionary:
	var row=super.play(n,option,campaign)
	row.solver137={"columns":["dispatch_to_start","worker","main","wait"],"peak":traced137.peaks137,
		"totals_and_count":traced137.totals137,"slow":traced137.timings137}
	return row
