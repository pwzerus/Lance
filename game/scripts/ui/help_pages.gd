extends RefCounted
const UI = preload("res://scripts/ui/ui_factory.gd")

static func build(parent: Control, credits: bool, on_rules: Callable, on_credits: Callable, on_back: Callable, license_path: String) -> void:
	UI.button(parent,"玩法速查",Rect2(70,111,235,48),on_rules,not credits)
	UI.button(parent,"制作与许可",Rect2(322,111,235,48),on_credits,credits)
	UI.button(parent,"返回营地",Rect2(1160,111,215,48),on_back)
	var cards = [
		["催马与收速","按住左键或空格催马，松手后逐步收速。\n一路催马可能在交锋前力竭。松开恢复马力，预留提速距离，争取在交锋时达到高速。"],
		["枪、盾与身体","鼠标上下选枪尖高度；骑手会有限度地稳住枪线。1 / 2 / 3 护头、胸、腹，右键或 Q 循环。\nW / S 倾身，纯鼠标用滚轮、中键回正。频繁移盾使盾臂疲劳，保持盾位即可恢复。"],
		["竞技场 · 比武计分","最多三轮，落马或失去比赛能力提前结束；每轮换新枪但不治疗。\n盾牌实接 1 分，胸腹实击 2 分，头盔实击 3 分，实接断枪另加 1 分。轻触 1 分，擦偏不计分。"],
		["实战 · 伤势与保护","实战允许死亡。有效头部重击可当场结束；头盔、盾牌和擦偏仍可保命，反复有效头伤会累积。\n断枪后保留残柄。本局死亡不会删除收藏。"],
		["装备有取舍","在营地选择行装试配，先试骑，再决定换马还是添置防具。试骑不计胜负。\n厚衣可以减轻正面伤害，也会增加负重。坐骑各有速度、稳定和耐力优势。"],
		["为什么命中却没伤到人","先碰盾就先结算盾击，不会穿盾再打头。头盔外缘会擦过，护甲减伤则仍算命中。\n胸腹暴露时正面受击可能落马，盾牌格挡仍会传递冲力。结算点「命中复盘」查看实际接触。"]
	]
	if credits:
		cards = [
			["骑枪与桂冠","GALUMU 项目的历史题材单机骑枪游戏。\n四地区与年代构成收藏路线；\n跨时代配装并非同期原装复原。\n游戏数值不代表历史伤亡统计。"],
			["引擎与字体","Godot Engine 4.5.1 · MIT\nNoto Sans SC、志莽行书、站酷小薇、Pirata One、Almendra、Alegreya · SIL OFL 1.1\n完整声明见发布包的 licenses 文件夹。"],
			["美术与音频","美术包含 AI 辅助图像、程序绘制和分件动画整合，不宣称全部由人工逐像素绘制。\n音效与旋律由项目程序生成；未使用其他商业游戏的音频。"],
			["考据与制作","装备结构与年代参考博物馆藏品和文献。历史手记说明参考来源与改编范围。\nCodex 与 Claude 参与开发、整理和验证；玩家无需安装这些工具。"],
			["当前游玩范围","Windows 单机，使用鼠标与键盘。\n可选纯鼠标姿态操作。\n无联机、剧情战役或拔刀近战。\n无付费抽取或云存档。\n手机触控和手柄尚未验收。"],
			["保存与隐私","进度存于你的 Windows 用户文件夹；自动档、备份及三个手动槽各自保留。\n游戏不要求联网账户。查阅博物馆来源时，才会打开你点击的外部网页。"]
		]
	for i in range(cards.size()):
		var card = UI.sheet(parent,Rect2(70+(i%3)*440,187+(i/3)*253,425,235))
		card.name = "help_card_%d" % i
		UI.label(card,cards[i][0],Vector2(22,18),24,UI.GOLD,381)
		UI.label(card,cards[i][1],Vector2(22,65),19,UI.INK,381)
	if credits:
		var button = UI.button(parent,"打开许可文件夹",Rect2(70,720,300,49),func():OS.shell_open(license_path))
		button.disabled = license_path.is_empty() or not DirAccess.dir_exists_absolute(license_path)
		UI.label(parent,"许可随完整发布包提供。" if not button.disabled else "完整版权与许可文件随 Windows 发布包提供。",Vector2(400,731),18,UI.MUTED,960)
	else:
		UI.label(parent,"Esc 暂停 / 结算回营地　·　R 重开　·　F11 全屏　·　H 结算详情（详细模式可查看判定）",Vector2(70,731),20,UI.MUTED,1300)
