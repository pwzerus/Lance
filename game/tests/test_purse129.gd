extends SceneTree
## Counterfactual purchases replay real outcomes; the audit never fights with these kits.
const Catalog=preload("res://scripts/core/catalogue.gd")
const Condition=preload("res://scripts/core/horse_condition.gd")
const Campaign=preload("res://scripts/core/campaign.gd")
const BASKETS={
	"reach":["eng_lance_long_0","horse_grey","eng_helmet_1","eng_lance_long_2","eng_shield_2","eng_armor_2","horse_e1","eng_lance_long_4","eng_helmet_3","horse_courser"],
	"brace":["eng_lance_stout_0","horse_chestnut","eng_shield_1","eng_armor_1","eng_shield_3","eng_armor_3","eng_lance_stout_3","horse_steady"]
}
var state:Node
var folder:String
var errors:Array[String]=[]

func _initialize()->void:call_deferred("run")

func check(ok:bool, message:String)->void:
	if not ok:errors.append(message)

func shopping(basket:Array, purchase_log:Array, match_index:int)->String:
	for id in basket:
		if id in state.profile.owned:continue
		var item:Dictionary=Catalog.find(state.items,id)
		if item.is_empty() or item.get("legacy",false):
			errors.append("Invalid shopping target "+id)
			return "error"
		if state.profile.renown<Catalog.required_renown(item):return "renown"
		if state.profile.coins<int(item.price):return "coins"
		var before:int=state.profile.coins
		state.purchase(id)
		if id not in state.profile.owned or not state.equip(id):
			errors.append("Could not purchase/equip "+id)
			return "error"
		check(before-int(state.profile.coins)==int(item.price),"Wrong debit "+id)
		purchase_log.append({"id":id,"price":int(item.price),"match":match_index})
	return "complete"

func replay(label:String,basket:Array,observed:Array,campaign:bool,learning:bool=false)->Dictionary:
	var path:=folder+"/"+label
	DirAccess.make_dir_recursive_absolute(path)
	state.save_path=path+"/qa_profile.json"
	state.backup_path=path+"/qa_backup.json"
	state.profile=state.default_profile()
	state.session_awarded.clear()
	var purchases:=[]
	var checkpoints:=[]
	var waits:={}
	var earned:=0
	var spent:=0
	var level:=1
	var balance0:int=state.profile.coins
	var previous_log:=0
	var count:=20 if campaign else observed.size()
	for i in range(count+1):
		var result:Dictionary={}
		if i>0:
			if campaign:
				# Ten first clears in twenty attempts, or twenty straight clears.
				var outcome:=1 if not learning or i%2==0 else (-1 if i%4==1 else 0)
				result=state.award_level(label+str(i),level,outcome)
				check(result.get("first_clear",false)==(outcome>0),label+" first clear")
				if outcome>0:level+=1
				else:check(result.coins==0 and result.renown==0,label+" no defeat/draw purse")
			else:
				var row:Dictionary=observed[i-1]
				var winner:=int(row.result.winner)
				var outcome:=0 if winner<0 else (1 if winner==0 else -1)
				result=state.award_match(label+str(i),outcome,"arena")
				check(int(row.coins)==balance0+earned+int(result.coins),label+" observed purse at "+str(i))
			earned+=int(result.coins)
		var block:=shopping(basket,purchases,i)
		if i>0:waits[block]=int(waits.get(block,0))+1
		for j in range(previous_log,purchases.size()):spent+=int(purchases[j].price)
		previous_log=purchases.size()
		check(int(state.profile.coins)==balance0+earned-spent,label+" balance at "+str(i))
		if i in [0,5,10,20,count]:
			var stats:Dictionary=state.player_stats()
			var kit={"reach":stats.reach,"lance_handling":stats.lance_handling,"power":stats.power,
				"shield_capacity":stats.shield_capacity,"speed":stats.speed,"stability":stats.stability,
				"weight_kg":snappedf(Condition.load_kg(stats),.1),"gallop_cost_per_second":snappedf(Condition.drain_rate(stats),.1)}
			checkpoints.append({"matches":i,"earned":earned,"spent":spent,"balance":state.profile.coins,"renown":state.profile.renown,"owned_new":purchases.size(),"next_limit":block,"stats":kit})
	var before=state.profile.duplicate(true)
	state.profile=state.default_profile()
	state.load_profile()
	check(state.profile==before,label+" disk round trip")
	return {"checkpoints":checkpoints,"purchases":purchases,"next_purchase_limit_after_match":waits}

func run()->void:
	var input:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--input="):input=arg.trim_prefix("--input=")
	state=root.get_node("GameState")
	if folder.is_empty() or input.is_empty() or DirAccess.dir_exists_absolute(folder) or not "--test-profile" in OS.get_cmdline_user_args() or not state.save_path.contains("qa_"):
		quit(2)
		return
	var play=JSON.parse_string(FileAccess.get_file_as_string(input))
	if not play is Dictionary or not play.get("long_qa_completed",false) or play.get("mode","")!="arena" or play.matches.is_empty():
		quit(2)
		return
	var routes:={}
	for id in BASKETS:
		routes["free_"+id]=replay("free_"+id,BASKETS[id],play.matches,false)
		routes["campaign_"+id]=replay("campaign_"+id,BASKETS[id],[],true)
		routes["learning_"+id]=replay("learning_"+id,BASKETS[id],[],true,true)
	var stock:=[]
	for item in state.items:
		if item.get("legacy",false) or int(item.price)<=0:continue
		stock.append({"id":item.id,"slot":item.slot,"price":int(item.price),"gate":Catalog.required_renown(item),"region":item.get("region","")})
	var encounters:=[]
	for i in range(1,21):
		var card=Campaign.level(state.items,i)
		encounters.append({"level":i,"role":card.archetype,"mode":card.mode,"quality":card.quality,"boss":card.boss})
	var report=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"passed":errors.is_empty(),"errors":errors,"observed_matches":play.matches.size(),"routes":routes,"first_20_opponents":encounters,"catalogue":stock},"  "))
	report.close()
	quit(0 if errors.is_empty() else 1)
