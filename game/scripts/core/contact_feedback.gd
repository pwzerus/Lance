extends RefCounted
## Resolved-contact presentation only. No RNG, damage or control writes.
static func number(value: Variant, fallback: float=0.0) -> float:
	return float(value) if (value is float or value is int) and is_finite(float(value)) else fallback

static func shield_loading(event: Dictionary) -> float:
	var transfer=clampf(number(event.get("shield_transfer"),.30 if event.get("glanced",false) else 1.0),0.0,1.0)
	# A scrape should not inherit the same speed-driven whole-body kick as a
	# square blow. Incoming energy still excites the shield, proportionally
	# to the actual transfer. Damage is deliberately not the volume control.
	return clampf(maxf(number(event.get("impulse"))/85.0,clampf(number(event.get("speed"))/900.0,0,1)*.82*transfer),0,1)

static func shield_text(event: Dictionary) -> String:
	var region=str(event.get("shield_region","face"))
	var part={"center":"盾心","face":"盾面","rim":"盾缘"}.get(region,"盾面")
	if event.get("glanced",false):return part+"滑开"
	if float(event.get("balance_left",100))<35 and float(event.get("seat_support",1))<.65 and float(event.get("seat_impulse",event.get("impulse",0)))>=25:return part+"失衡"
	if float(event.get("impulse",0))>=40:return part+"重击"
	return part+"挡住"

static func explanation(event:Dictionary)->String:
	var zone=str(event.get("zone",""))
	if event.get("type","")=="unseat":
		return "伤势与坐稳是两件事：血量尚多，也可能因冲击失去鞍座支撑。" if float(event.get("defender_hp_after",0))>=60 else "骑手失去支撑后落马；落马并不要求血量先归零。"
	if zone=="shield":
		if event.get("glanced",false):
			if float(event.get("position_factor",1))<float(event.get("angle_factor",1)):
				return "枪尖沿盾缘滑开，未击中盾后的身体。" if event.get("shield_region","rim")=="rim" else "枪偏离盾心，沿盾面滑开，未击中身体。"
			return "枪先被倾斜的盾面带偏，没有击中盾后的身体。"
		return "来枪先被盾牌截住。盾承受损坏，冲力仍会传给持盾的骑手。"
	if zone=="head" and event.get("glanced",false):return "枪尖擦过头盔外缘，未正对头部压入；碰到轮廓不等于正中。"
	if zone in ["body","flank","head"]:
		if event.get("attacker_lance_broken_before",false):return "残枪已接触骑手，但长度和力量均减弱。"
		if float(event.get("support",1))<.70:return "确实击中骑手，但调枪尚未稳定，冲力没有充分传递。"
		if float(event.get("damage",0))<17:return "确实击中骑手；护具和此次冲速限制了损伤，不是擦过。"
		return "枪尖实际接触骑手，按冲速、入射方向和防护结算损伤。"
	return "以第一次实际接触为准，每杆枪每轮只结算一次命中。"

static func next_attempt(event:Dictionary)->String:
	if event.get("zone","")=="shield":return "下次观察盾位，提前把枪线移向露出的胸腹；枪盾移动都需要时间。"
	if float(event.get("support",1))<.70:return "提前完成大幅调枪，接近时只作小幅修正。"
	if event.get("zone","")=="head" and event.get("glanced",false):
		var geometry:Dictionary=event.get("contact_geometry",{})
		if geometry.has("point") and geometry.has("head"):
			return ("枪线偏高：稍压低枪尖。" if Vector2(geometry.point).y<Vector2(geometry.head).y else "枪线偏低：稍抬高枪尖。")+"先稳住再接触，也可改攻更大的胸腹区域。"
		return "将枪线移向头盔中部，也可先练习更大的胸腹目标。"
	return "保留这次有效枪线，同时提前把盾移到对手来枪的位置。"
