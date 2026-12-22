extends SceneTree
const M=preload("res://scripts/core/joust_match.gd")
const C=preload("res://scripts/core/catalogue.gd")
const DT=1./120.
var rows=[]
var state
var shift=0
var path=""
func _initialize():call_deferred("run")
func fixture(shield,side,phase,style,velocity):
	var loadout={"armor":"eng_armor_2","helmet":"eng_helmet_2","horse":"horse_bay","shield":shield,"lance":"lance_ash"}
	var stats=C.stats(state.items,loadout)
	var m=M.new("arena",stats,stats,189)
	m.phase="charge"
	var d=m.fighters[side]
	var a=m.fighters[1-side]
	for f in m.fighters:
		f.speed=velocity
		f.gait_phase=phase
		f.guard=.43
		f.guard_target=.43
		f.acted=true
		f.boost=true
		f.lance_stability=1.
		f.gait_moving=true
	# Advance the entire solver one step earlier or later, including gait.
	for i in 25+shift:m.advance_terminal_pose113(DT)
	if style=="loose" or style=="strain":
		d.unsteady=1.
		d.fidget=15.
	if style=="strain":d.seat_strain=.88
	if style=="empty":d.balance=0.
	var at=M.shield_position(d)
	var contact={"attacker":1-side,"defender":side,"type":"hit","speed":2.*velocity,"shaft_alignment":1.,"position":at,"zone":"shield","shield_region":"center","lever":0.0,"eccentricity":0.0,"combat_elevation":0.}
	var before=d.seat_support
	m._apply_contact(contact)
	var r=[shield,side,phase,style,velocity,d.shield,contact.damage,contact.impulse,contact.seat_impulse,contact.body_load133,d.balance,d.hp,contact.shield_transfer,before,d.unseated]
	var lowest=d.seat_support
	for tick in 168:
		m.step(DT)
		lowest=minf(lowest,d.seat_support)
		if d.unseated:break
	r.append(d.unseated)
	r.append(lowest)
	r.append(shift)
	rows.append(r)

# Synthetic boundary probe only. No assumption that users can dial in strain.
func run():
	state=root.get_node("GameState")
	var sweep=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg=="--phase":sweep=true
	if not state.save_path.contains("qa_") or path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2)
		return
	var issues=[]
	for gear in (["eng_shield_5"] if sweep else ["eng_shield_0","eng_shield_5"]):
		for speed in ([460.] if sweep else [380.,460.,520.]):
			for idx in (16 if sweep else 4):
				for delta in ([-1,0,1] if sweep else [0]):
					shift=delta
					for style in (["loose"] if sweep else ["calm","empty","loose","strain"]):
						for side in 2:
							fixture(gear,side,idx*TAU/16 if sweep else idx*1.57,style,speed)
						if rows[-2][15]!=rows[-1][15] or absf(rows[-2][9]-rows[-1][9])>.01:issues.append(rows.size())
						if style in ["calm","empty"] and rows[-1][15]:issues.append(rows.size())
						if style=="strain" and speed>=460. and not rows[-1][15]:issues.append(rows.size())
				FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":issues}))
				await process_frame
	print("CONTACT153 ",rows.size()," failures ",issues)
	quit(0 if issues.is_empty() else 1)
