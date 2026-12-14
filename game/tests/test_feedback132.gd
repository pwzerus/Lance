extends SceneTree
const Exchange=preload("res://scripts/visual/exchange_director.gd")
const Bank=preload("res://scripts/visual/sound_bank.gd")
var failures=[]
var rows=[]
func _initialize():
	call_deferred("run")

func check(ok:bool,label:String):
	if not ok:failures.append(label)

func cue(edge:float,heavy:bool,scrape:bool)->Dictionary:
	var bank=Bank.new()
	var e={"type":"hit","zone":"shield","attacker":0,"defender":1,"eccentricity":edge,
		"impulse":14.0 if scrape else 50.0,"speed":820.0,"glanced":scrape,"shield_transfer":.3 if scrape else .85}
	# NaN != NaN, even if no code touched the payload.
	var snapshot=var_to_bytes(e)
	var result=bank.impact_cue(e,{"shield_class":"heavy" if heavy else "light"})
	check(var_to_bytes(e)==snapshot,"audio wrote combat data")
	rows.append(result)
	bank.free()
	return result

func run():
	var dir=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):dir=arg.trim_prefix("--folder=")
	if dir.is_empty() or DirAccess.dir_exists_absolute(dir) or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	for scrape in [false,true]:
		var centre=cue(.12,false,scrape)
		var heavy=cue(.12,true,scrape)
		var edge=cue(.94,false,scrape)
		var invalid=cue(NAN,false,scrape)
		check(centre.pitch==invalid.pitch,"non-finite contact")
		check(centre.material=="shield_wood" and centre.kind==("glance" if scrape else "solid"),"material")
		check(centre.cue==edge.cue and centre.db==edge.db and centre.db==heavy.db,"same energy")
		check(heavy.pitch<centre.pitch and edge.pitch>centre.pitch*1.1,"position and mass")
	var first=Exchange.new()
	first.notify_ground132(130)
	first.notify_ground132(NAN)
	check(first.advance_ground132(.1,true)==0.0,"brush")
	var primary=first.sample()
	first.notify_ground132(270)
	first.notify_ground132(720)
	var second=Exchange.new()
	second.notify_ground132(720)
	second.notify_ground132(270)
	var peak=first.advance_ground132(.016,true)
	check(peak==second.advance_ground132(.016,true) and peak<=9.5 and peak>=9.0,"pair order/cap")
	check(first.sample()==primary,"landing restarted hit stop")
	var down=first.advance_ground132(.05,true)
	first.set_paused(true)
	first.notify_ground132(680)
	check(first.advance_ground132(.5,true)==down,"paused")
	first.set_paused(false)
	first.notify_ground132(730)
	check(first.advance_ground132(.08,true)<0.0,"chatter or missing rebound")
	check(first.advance_ground132(.15,true)==0.0,"decay")
	first.notify_ground132(400)
	check(first.advance_ground132(.01,false)==0.0 and first.advance_ground132(.01,true)==0.0,"disabled")
	first.notify_ground132(400)
	first.reset(2)
	check(first.advance_ground132(.01,true)==0.0,"reset")
	var file=FileAccess.open(dir+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"peak":peak,"rows":rows}))
	file.close()
	quit(0 if failures.is_empty() else 1)
