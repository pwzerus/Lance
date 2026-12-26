# 任务、审查建议与文件认领

## 2026-12-25　ROUTE-166 / LEVEL-167　卡牌大白话与 200 关（Claude，已交出）

codex/v0.6，基线 f88759e。提交 87d4567 → 5ac8578。新包 v0.6.0-c40。用户反馈：没想过做流派，看不懂“流派”和“冲击”，盾很难碎，靠盾碎的卡没用；要 200 关，宿敌仍按每 10 关一位；目标是 App Store。

卡牌（ROUTE-166）：

- 取消“流派”的说法和页面。代码里仍按种子分组发牌（Journey.groups），只影响每次能拿到哪些牌。
- “冲击”改叫“伤害”，“调枪”在卡上写成“转枪速度”，“移盾”写成“换盾速度”。选牌页加一句说明。
- 靠盾碎生效的四张卡换了效果：以牙还牙、不服输、护身符、换盾侍从。规则在 core/knacks164.gd。

关卡（LEVEL-167）：

- 80 关增加到 200 关，共二十章。第 1 到 80 关的数据与 c39 完全相同，同种子对局轨迹也相同。
- 第 81 关起每章一条公开规矩，规则在 core/rules167.gd，对双方一样。对局模型新增 max_passes167（1、3、5 轮）和 shield_scores167。
- 关卡页每屏八章，左右翻页。赛点、战报、复盘和马力表都按 1、3、5 轮排版。
- 新增第 90 到 200 关十二位宿敌和十二件信物，名册可滚动。
- 第 81 关起首通奖励固定为 1068 银币，冠军关 1368 银币。

验证：

test_rules167 检查 200 关数据、每条规矩的效果和旧存档接第 81 关，并用脚本骑手在 13 个后期关卡各跑 3 到 5 场，没有卡死或算错分。“对手先得 2 分”的关，普通脚本骑手 10 场赢 1 场，判断更好的 15 场赢 9 场；第 80 关两种骑手都是 5 场赢 1 场。四张新卡在普通对局会生效：以牙还牙 9 场 10 次；不服输、换盾侍从、护身符合在一起跑 6 场，分别 8、4、3 次。第 1、7、16、29、40、53、66、80 关同种子对局与 c39 逐帧相同。
test_levels_scene167 在独立桌面渲染关卡页、宿敌名册、一轮制和五轮制对局，中英文截图已人工查看。五轮满场的画面是把双方枪伤调低后跑出来的，不是自然对局。英文翻译检查 28158 句，无漏译。
rival160（第 200 关一位）、rival_scene160、wager161、wager_scene161、knacks164、quest_scene164、levels092、layout110、tour162（中英文）、expedition 的 rules/layout/exit/ui/gate131、load133、rules115、save098、save_ui087、catalog_ui082、frontdoor110、setup132、help087、shop130、experience122_honors、body163 通过。以上都是后台自动测试，没有接管桌面。

Windows c40 用 Godot 4.5.1 官方引擎与模板导出，包源 5ac8578，完整性校验通过，Play-Latest.cmd 指向 c40，保留 c39。发布包在独立桌面跑完关卡页、一轮制对局、远征、押注和自带冒烟流程，均正常退出，采样私有内存峰值 697 MiB。

未通过或没跑：test_copy110、test_result_gallery110 要读 E 盘的旧证据文件，本机没有；200 关通关文案改由 test_rules167 和 test_levels_scene167 检查。test_progress132 的装备数量断言早已过期，c39 也一样。

剩余：无真人试玩。第 81 关以后的难度只有脚本骑手的少量对局作依据，每关 3 到 5 场。手机版没有开始：画面固定 1440×810，很多文字在手机上太小，只有 Windows 导出配置。用 c40 存过档后不要再用 c39 或更早的包打开，旧包会丢掉第 81 关以后的进度和新信物。

## 2026-12-25　ROUTE-164 / RIVAL-165　远征改造与宿敌场次（Claude）

codex/v0.6，基线 e8b5067。提交 90208c3 → 5815a8b。新包 v0.6.0-c39。用户要求做阶段 3，并评估宿敌场次，建议第 5、10 关之后每 10 关一位。

远征（ROUTE-164）：

- 48 项增益里的 18 项“某项 +3%”换成规则增益，每项写明一个场上条件和结果，例如“盾碎之后，下一次命中的冲击 +45%”。规则在 core/knacks164.gd，对局里的接入点都标了 164。
- 分背水、守势、骑术、枪术四个流派，另有两项通用传奇。每次远征由种子开放两个流派。中间一张必为规则增益，直到发完。
- 战斗提示写出刚生效的牌，备战时列出已就绪的牌。行装页先列规则增益。
- 只作用于带牌的骑手。关卡、宿敌、自由对战不变：8 场同种子对局逐帧对照 c38，轨迹完全相同。

宿敌（RIVAL-165）：

- 第 5、10、20、30、40、50、60、70、80 关，共九位（原为十位）。关卡图用交叉长剑标出，未通过时写明“击败后成为宿敌”。
- 第 70 关新增信物「银桥快马」。离开名册的宿敌扣下的装备会还给玩家，已赢得的狐影盾、断喉的战马保留。
- 旧存档里的第 4、8、18、27、39 关结怨记录不再保留。

顺带修正：英文版命中说明压住生命损失；远征大厅骑枪小图上的小字压在枪身上。

验证：test_knacks164 查 18 条规则，并跑六套组合各 9 场与重击组 18 场，18 项都有单项检查。脚本骑手全程催马，所以「满力冲锋」在自动对局里从未触发；另测晚催马的骑法，命中时马力可到 60 以上。240 个种子里六种流派组合都出现，相邻两次远征前六胜的规则增益只有 27% 相同。test_quest_scene164 在独立桌面走完选牌、赶路、行装和一场对局，中英文截图已人工查看。test_lingo162 送入 26757 条文字，漏译 0。rival160（第 5、30 关）、rival_scene160、wager161、wager_scene161、expedition 的 rules／layout／ui／gate／exit、levels092、rules115、load133、save098、save_ui087、frontdoor110、catalog_ui082、tour162 中英文、body163（9 场）通过。均为后台规则模拟、引擎注入与渲染，未接管屏幕，未碰正式存档。

未通过：test_progress132 的装备数量断言早已过期，c38 代码的失败项相同。宿敌只复跑两位，其余七位的 AI 和规则未改。

Windows c39 用 Godot 4.5.1 官方引擎与模板导出，包源 5815a8b，完整性校验通过，Play-Latest.cmd 指向 c39，保留 c38。发布包在独立桌面跑完远征、押注和自带冒烟流程（9 张截图），均正常退出，采样私有内存峰值 693 MiB。

剩余：无真人试玩。规则增益的强弱只有自动对局依据，每组 9 场，看不出细微差别。用 c39 存过档后不要再用 c38 或更早的包打开，旧包不认识新增益和新信物。

## 2026-12-25　BODY-163　手臂与碰撞复查（Claude）

codex/v0.6，基线 24f4283。提交 525d328 → 668116b。新包 v0.6.0-c38。用户要求复查双手是否交叉、身体与各种碰撞是否合理。

查出并修正：

- 落马后双臂交叉：抽查 16 场、10 次落马，有 2 次发生。松弛手臂先被推回自己一侧，随后的重力下垂又把它推过中线。现在以胸骨为界，地面和盾牌都不能推过去。
- 手部瞬移：落马松枪时右手一帧跳 47 单位；断枪那一刻持枪手跳 14 到 27 单位。现在换侧有速度上限，断枪后用 0.25 秒移到断枪枪线。
- 躺在肩上时肩甲陷入地面约 8 单位，现在贴地。
- 头圈与胸圈之间空约 13 单位，枪尖可从脖子穿过不算命中。补一个颈部圈，按斜着打中胸口计算，准星提示同步。contact098 新旧逐行对照：原有 14 组命中的伤害与冲量不变，新增 12 组全在头心下方 30 单位这一条线上。

骑乘中没有发现双手交叉：最近时两臂中线仍隔 23 单位，左右手始终在各自一侧，枪杆不穿持盾臂。

代码：core/joust_match.gd、visual/rider_view.gd、visual/fallen_rider.gd、visual/combat_cues.gd，均以 163 标记。伤害公式和 AI 未改。

验证：新测试 test_body163 用真实规则与 AI 跑整场对局，对手方由脚本乱动。最终代码跑 22 场通过；加断枪缓动之前另跑 36 场也通过。落马过程在独立桌面渲染并逐帧查看。arms144、rules115、load133、guard101、simultaneous113、edge114、pose145、injury113、levels092、rival_scene160、wager_scene161 通过，其中 rules115、load133、guard101、edge114、pose145、injury113 跑在断枪缓动加入之前。均为后台规则模拟、引擎注入与渲染，未接管屏幕，未碰正式存档。

旧测试仍失败，c37 对照结果相同：fall_fuzz105（第 43 例四秒未静止）、physical_fuzz115（第 15 例同类）、cue_contacts_v045（同样 10 处）、contact098（破盾挡头线）、fracture105（断枪长度断言）。
head_contacts_v053 也失败，58 条报错与 c37 逐类相同，测试夹具已过期。scene104、self_contact123 因启动条件不符未运行。

Windows c38 用 Godot 4.5.1 官方引擎与模板导出，包源 668116b，完整性校验通过，Play-Latest.cmd 指向 c38，保留 c37。发布包在独立桌面跑完身体测量、押注流程和冒烟流程，均正常退出，采样私有内存峰值 688 MiB。

剩余：无真人试玩。手肘在落马中仍会短暂完全折起，渲染看是手臂朝向镜头的透视缩短，未改。

## 2026-12-25　UI-162　界面换形与英文版（Claude）

codex/v0.6，基线 07f0528。提交 d7a6601 → 32d4339。新包 v0.6.0-c37。

- 界面：主菜单改为挂旗和木牌，说明页用羊皮纸，关卡与宿敌用盾形卡片，设置和结算用包铁角的皮面。形状由 ui/style162.gd 绘制，没有新增贴图。
- 字体：中文标题志莽行书，小标题站酷小薇；英文标题 Pirata One，小标题 Almendra，正文 Alegreya；中文正文仍是 Noto Sans SC。五款新字体均为 SIL OFL 1.1，声明随包提供。站酷小薇的「回」字原文件内圈方向有误，会显示成实心方块，仓库里的副本已修正这一个字。
- 英文版：营地右上角或设置里切换，立即生效并写入 settings.language。译文只在显示层替换（core/lingo162.gd 与 data/lang/en.json），规则、存档和比较仍用中文原文，切换不影响进度。
- 新增文字时须同时补 en.json，并跑 test_lingo162。它会列出漏译和靠碎片拼出的句子。

验证：test_lingo162 送入 26555 条规则与页面文字，漏译 0、拼凑 0。test_tour162 在独立桌面走完中英文各页并截图人工查看，无溢出。layout110（80 关与全部装备）、levels092、rules115、save098、save_ui087、catalog_ui082、frontdoor110、wager161、rival_scene160、wager_scene161、expedition 三项均通过；其中赌注、远征、布局、教程、触屏、试配等页面另在英文下复跑并收集漏译。均为后台渲染或引擎注入，未接管屏幕，未碰正式存档。

未通过或未跑完：test_experience122_lesson_hud 报教程第 7 步文字与旧断言不同，教程文字本次未改，只在英文强制模式下跑过，未与旧版对照。test_result_gallery110 缺少参数未运行。test_rival160 全量跑超过 500 秒时限；抽第 4、80 关两位宿敌各 2 组跑完并通过，其余八位本次未复跑，规则与 AI 未改。发布包自带冒烟流程 112 秒正常退出，9 张截图齐全。

Windows c37 用 Godot 4.5.1 官方引擎与模板导出，包源 32d4339，完整性校验通过，Play-Latest.cmd 指向 c37，保留 c36。发布包在独立桌面跑完中英文巡览和押注流程，采样私有内存峰值约 700 MiB，比 c36 的 620 MiB 高，属同类但不同流程的采样，低于 1 GiB 上限。

剩余：英文未经母语者校对。无真人试玩。

## 2026-12-25　WAGER-161　战利品与赌注（Claude）

codex/v0.6，基线 1a42495。提交 8ed44d6 → 07deba8。新包 v0.6.0-c36。

- 信物：十位宿敌各一件，只赢不卖，一项更好，一项更差。数据在 core/spoils161.gd。
- 赌注：约信物标价四成。押银币，或押一件正在用的胸甲、头盔、盾牌、骑枪、坐骑。赢得信物，赌注归还。输银币不退；装备被扣，赢他一场归还，或付五成价钱赎回。平局归还。
- 保底：押银币后至少留 100，起始装备与信物不能押，被扣后自动换上剩余最好的一件。
- 开始冲锋后重开或回营地算认输，暂停页有提示。胜负已分时按真实结果结算。关闭游戏不记这一场，因此可借此躲掉输局，这是为避免崩溃误扣所做的取舍。
- 存档 rivals160 每条新增 held，旧档按空读入。用 c35 打开 c36 存档会丢掉信物和被扣装备的记录。

代码：rivals160.gd、game_state.gd、catalogue.gd、main.gd、battle.gd、rival_ui160.gd 的 161 标记处。伤害、命中、AI 未改。

验证：test_wager161 通过（取舍各一项、结算一次、保底、赎回写盘失败退回、坏档、连输后仍有整套装备）。四位宿敌 12 场对照，押与不押都赢 8 场，样本小。test_wager_scene161 在独立桌面走完选择、认输、赎回、输枪、夺回、赢信物和十件信物的军械库画面，其中胜负由测试直接给定，点击为引擎注入。test_rival160、test_rival_scene160、test_levels092、test_frontdoor110、test_rules115、test_catalog_ui082 通过。test_equip066 正常结束，但拼图时有 blit_rect 报错，未查是否旧有。

Windows c36 用 Godot 4.5.1 官方引擎与模板导出，包源 07deba8，完整性校验通过，Play-Latest.cmd 指向 c36，保留 c35。发布包经正式启动器在独立桌面跑完押注流程和冒烟流程，采样私有内存峰值 620.0 MiB。全程后台，未接管屏幕，未碰正式存档。

剩余：无真人试玩，玩家会不会犹豫要不要押未证实。信物外形沿用原装备，没有新美术。阶段 3、4 未开始。

## 2026-12-25　RIVAL-160　宿敌与复赛（Claude）

codex/v0.6，基线 1a2f399。新包 v0.6.0-c35，见本节末。

- 十位宿敌：第 4、8、10、18、20、27、39、50、60、80 关的对手，首次击败后进入营地的「宿敌名册」，用竞技场规则随时应战。
- 记忆：AI 用原有的延迟观察记下每轮接近时玩家的枪线和盾位，只存最近一场。过半数轮次相同才算习惯。首轮先护玩家常攻的部位，出枪避开玩家常护的部位。
- 复赛：结算可立即复赛、换装再战或回名册，并写明他记住了什么。每胜一次他换更好的装备，技巧与判断各加 0.12，两次封顶，第三胜折服。
- 存档新增 rivals160，旧档按空名册读入。伤害、接触、断枪规则未动，关卡、远征与自由对战不带记忆。

代码：core/rivals160.gd、ui/rival_ui160.gd，opponent_ai.gd、game_state.gd、main.gd、battle.gd 的 160 标记处。

验证：test_rival160 通过（解锁、旧档与脏档、奖励只发一次、存读往返、首轮护位与记忆一致）。抽 5 个关卡各 2 种打法，新旧 AI 的每步决策完全相同。十位宿敌各 18 场固定脚本模拟，初见胜 37/60，照旧打法再战胜 29/60，换枪线与盾位再战胜 35/60。样本小，只说明方向，不能证明单个宿敌的强弱。换打法那组同时改了枪线和盾位，没有分开测。test_rival_scene160 在独立桌面走完解锁、应战、复赛、存档和名册，枪线由脚本给出，点击为引擎注入。旧测试 test_levels092、test_frontdoor110、test_rules115 通过。test_copy110 依赖 E:/GALUMU 的旧归档，本机没有，未能运行。test_rules098 未复跑。

剩余：无真人试玩，好不好玩、记忆提示能否看懂都未证实。第 60 关宿敌在脚本下 18 场只输 3 场，偏强，需真人复核。阶段 2 至 4 未开始。

Windows c35 用 Godot 4.5.1 官方引擎与模板导出，包源 efc8dbb，完整性校验通过，Play-Latest.cmd 指向 c35，保留 c34。发布包经正式启动器在独立桌面跑完宿敌全流程和自带冒烟流程，采样私有内存峰值 592.5 MiB。全程后台，未接管屏幕，未碰正式存档。

## 2026-12-23　VIEW-159　撞击后等待、高刷新率与命中暗角（Claude）

codex/v0.6，基线 828508a。新包 v0.6.0-c34，见本节末。

- 回合结束：原规则要求双方都越过场地两端 ±850。快马与慢马在偏离中心处相遇时，快马会独自跑到 x≈2500。现改为双方拉开 1200 且无人失稳、前伏即收尾，原 1700 间距仍是上限。省去的路程按原规则所需时间折算马力与手臂恢复。单枪防守练习保持旧时长。
- 帧率：默认跟随屏幕刷新率，上限 120（即物理步频），60Hz 屏幕不变。设置新增「高刷新率」开关，旧档默认开启。
- 命中暗角：分段矩形改为覆盖整个场地的连续渐变，闪光同步铺满。

验证：第 1 关渲染实测首轮交错至回身由约 8.6 秒降至约 3.3 秒。新旧规则同种子模拟 18 场，回身时马力逐项相同，胜负 17 场一致，1 场改变。重甲渲染冲锋 60 → 约 82 FPS，P95 17.8 → 13.9 ms，无超过 33 ms 的帧，未达到 120。test_rules115、test_horse_condition065 通过。test_rules098 新旧失败项完全相同，为原有过期断言。最小化测试 17 项通过后因 50 秒时限中止，未跑完。以上用 Godot 4.6.2 在临时副本运行，独立桌面与 QA 档，未接管屏幕，无真人试玩。

Windows c34 已用 Godot 4.5.1 官方引擎与模板导出，包源 a853142，Play-Latest.cmd 指向 c34。发布包经正式启动器在独立桌面跑过第 1 关前两轮和两场完整重甲对局，结算与 QA 存档检查通过，冲锋约 91 FPS，最长帧 17.0 ms，采样私有内存峰值 646.5 MiB。本机没有 c33 包。4.5.1 下 test_rules115、test_horse_condition065 通过。无真人试玩。

## 2026-12-22　GEAR-158　F 阶段 c33 已交出

codex/v0.6　15ec2a9 → 658d53d → 3f310f2 → 7f28a81 → 23002c2。新增六套行装、十二件独立装备，声望未达可先试骑。修正靴子串色、接触网格和回正碎盾后的过量后翻。18 场关卡模拟，560 格分层，两组双向动作，16 组极端姿态。c33 正式包完成试骑和 11 场盾击练习。源码 QA 临时关闭系统余量拦截，发布保护不变。独立桌面，无接管或真人试玩。Play-Latest.cmd 指向 c33，保留 c32。释放本轮文件。建议增加第 15 关样本。[交接与证据](handoffs/2026-12-22-GEAR-158-Codex.md)

## 2026-12-22　PACE-157　E 阶段 c32 已交出

codex/v0.6　e2b720e → d2842dd → 6b23ae5 → 122dfe5 → 242197e。逐轮复盘显示接触先后、盾位与调枪，修正残枪和碎盾提示。宽鸢盾提前转角，头胸高差参与离鞍缓冲。28 场关卡模拟、192 组盾击、两种俯仰、464 格分层，正式 c32 后台验证通过。内存保护开启，无桌面接管或真人试玩。Play-Latest.cmd 指向 c32，保留 c31。建议下一轮真人复核第 15、24 关的换盾和选线。释放本轮文件。[交接与证据](handoffs/2026-12-22-PACE-157-Codex.md)

## 2026-12-22　PACE-156　D 阶段 c31 已交出

codex/v0.6　1a6bad6 → 9ecbdb7 → a5c93f3 → c9f62a1 → 862b951。步幅和马力共同限制冲速，骑手转盾侧头，后仰接盾与直接头击的离鞍后旋分开处理。20 场脚本对局、66 组三轮行程、192 组盾击和六套实机动作。c30 试包暴露高位来枪落地问题，改后由 c31 接替，Play-Latest.cmd 已切换。后台保护开启，无桌面接管或真人输入。后续优先真人复核第 15、24 关。释放本轮文件。[交接与证据](handoffs/2026-12-22-PACE-156-Codex.md)

## 2026-12-22　PACE-155　C 阶段 c29 已交出

da0c35e → 909eaa5 → 40d54e0 → d7ab3f1，codex/v0.6。新增三轮马力复盘，行进恢复基值 6，轮间 6.5。后仰盾击离鞍前 155 毫秒抑制过量后旋，举盾侧头并跟随可见盾沿。前后各 66 组三轮行程，192 组固定盾击，两轮六套动作，464 格分层，正式练习与复盘通过。保护开启，后台独立桌面，无真人操作。Play-Latest.cmd 已指向 c29，c28 保留。下一步用不同对手验证抢速收益。释放本轮文件。[交接与证据](handoffs/2026-12-22-PACE-155-Codex.md)

## SEAT-154　B 阶段验收（Codex 已交出）

基线 26d9ee1，保护器 3369bc1，打包源码 ec179d4。codex/v0.6。六套装备双向连续动作与两组实击已复核，回正六次留鞍，持续后仰六次落马。第 11 关新增 24 场无双落马、无平局，未改难度。复盘绘制实际盾面冲击方向。修正离鞍 HUD、专项眼缝遮挡与 QA 退出音频清理。全程独立桌面和隔离 QA 档，未接管，未做真人试玩。c28 正式启动器四次练习和六套连续动作均通过。Play-Latest.cmd 已指向 c28，旧包保留。

2026-12-22，codex/v0.6 @ 26d9ee1。认领 Start-MemoryBound.ps1、launcher/Test-Memory141.ps1、game/tests/test_{pose145,play153,balance134,field153}.gd、game/scripts/core/joust_match.gd（只补复盘方向）、game/scripts/{battle,main,visual/rider_view,core/shield_support153,ui/combat_status098,ui/contact_review120}.gd、本轮新增脚本对应 uid、Play-Latest.cmd、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md、handoffs/2026-12-22-SEAT-154-Codex.md、docs/development/SEAT153_REVIEW.md、logs/seat154-* 与 c28 独立包。后台有限 QA 显式预留 200 MiB，六套连续动作、盾击与第 11 关复验。

## SEAT-153　盾击与支撑（Codex 阶段交出）

02a2df1 → 142c5dc → 7eb68a1，codex/v0.6 已推送核对。A 完成固定盾心 192、临界步态 96、中路输入 24、左右及第 9–11 关同种子对照。B 新增练习场单枪防守、支撑 HUD 与延迟落马复盘。对照中继续后仰会在盾完整时离鞍，回正可守住。全程内存保护、隔离 QA 档，未接管桌面，无真人试玩。最终编译、界面归因、正常输入回零及高低防守已复验。内存预算不足，最终四次练习画面、六套装备连续动作复测和 c28 导出验包待办。Play-Latest.cmd 仍指向已验收的 c27。

2026-12-22 14:13，codex/v0.6 @ 02a2df1。认领 game/scripts/core/{joust_match,mounted_body115,rider_condition,practice_guide,shield_support153}.gd、game/scripts/ui/{combat_status098,contact_review120,combat_report}.gd、game/scripts/core/contact_feedback.gd、game/scripts/{battle,main}.gd、game/scripts/visual/{rider_view,rider_body114}.gd，game/tests/test_{seat153,brace153,field153,play153}.gd 及相应 uid，game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c28.txt、Play-Latest.cmd、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,PROJECT_STATE,WORK_LOG}.md、handoffs/2026-12-22-SEAT-153-Codex.md、docs/development/SEAT153_REVIEW.md、logs/seat153-* 及 c28 独立目录。A 重放镜像、步态与正常扫掠。B 盾臂与身体支撑、重试、结果反馈及动作复验。后台内存保护。

## LOAD-152　骑枪承力与开面盔（Codex 已交出）

7b1dd82，c27 发布包通过双向枪盾、六套装备、三场重甲对局。新增网格压力检查 6586cda 通过。Play-Latest.cmd 指向 c27。 见 handoffs/2026-12-21-LOAD-152-Codex.md，文件已释放。

2026-12-21 14:00，codex/v0.6 @ 021f7c9。认领 game/scripts/core/{joust_match,lance_load152,mounted_body115,rider_rig115}.gd、game/scripts/visual/{rider_body114,fallen_rider}.gd、game/scripts/visual/{rider_view,rider_arm_art,head_fit,face_art,common_gear139}.gd、game/data/equipment_fit_v052.json、game/tests/test_{lance152,pose145,experience123_aim_rules,experience123_aim_limits}.gd，新增脚本相应 uid，game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c27.txt、Play-Latest.cmd、DESIGN_DECISIONS.md、HANDOFF.md、docs/collaboration/{TASK_BOARD,PROJECT_STATE,WORK_LOG}.md、handoffs/2026-12-21-LOAD-152-Codex.md、logs/load152-* 和 builds c27。验收轻重枪双向、换向和冲量、带盔脸部及连续动作，保护全开、独立桌面。

## ARM-151　盾背握持、托枪和四肢轮廓（Codex 已交出）

87bf932，c26 正式包的分层、六套动作、四组盾击、四场重甲对局和 24 组落马通过，Play-Latest.cmd 已指向 c26。 见 handoffs/2026-12-21-ARM-151-Codex.md，文件已释放。

2026-12-21 11:28，codex/v0.6 @ 300006d。认领 game/scripts/core/rider_rig115.gd、game/scripts/visual/{rider_view,rider_arm_art,common_gear139,fallen_rider}.gd、game/tests/test_{arms144,rider140,pose145,fall_v057,rider_legs064}.gd、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c26.txt、Play-Latest.cmd、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md、handoffs/2026-12-21-ARM-151-Codex.md、logs/arm151-* 和 builds c26。保留内存保护、隔离桌面和 c25 持枪前后顺序。

## ARM-150　枪杆在右臂前方（Codex 已交出）

545d319，发布包后台验证通过。见 handoffs/2026-12-21-ARM-150-Codex.md，文件释放。

2026-12-21 11:06，codex/v0.6 @ 2c2e96a。认领 game/scripts/visual/{rider_view,lance_art,rider_arm_art}.gd、game/tests/test_pose145.gd、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c25.txt、Play-Latest.cmd、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md、handoffs/2026-12-21-ARM-150-Codex.md、logs/arm150-* 和 builds c25。枪在右臂前、手指绕枪，保留盾位与判定。

## ARM-149　胸前持盾与正握夹枪（Codex 已交出）

源码 0e7c13a，c24 正式包完成后台复验，记录见 handoffs/2026-12-21-ARM-149-Codex.md。文件已释放。

2026-12-21 10:11，codex/v0.6 @ 0cc1ae6。登记 game/scripts/visual/{rider_view,rider_arm_art,common_gear139,lance_art,fallen_rider,impact_fx,combat_cues}.gd、game/scripts/battle.gd、game/tests/test_{arms144,rider140,pose145,release105,fall_v057,fall_scene_v050,paced_play139}.gd、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c24.txt、Play-Latest.cmd、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md、handoffs/2026-12-21-ARM-149-Codex.md，logs/arm149-*，builds c24。验收盾前置、夹枪层次、双向连续动作及实战。

## ARM-148　双侧枪盾分离与受击连续动作（Codex 已交出）

2026-12-18 17:43 美东，codex/v0.6 4d2d006 → c5519d6。c23 已验证，[交接和实际改动](handoffs/2026-12-18-ARM-148-Codex.md)。原登记 game/scripts/visual/{rider_view,rider_arm_art,common_gear139,lance_art,fallen_rider,shield_art,impact_fx,combat_cues}.gd、game/scripts/core/{rider_rig115,joust_match,rider_condition}.gd、game/scripts/battle.gd、game/tests/test_{pose145,arms144,fall_scene_v050,fall_v057,release105,feel120_handoff,rider140,shield_visual113,paced_play139}.gd、game/project.godot、game/export_presets.cfg、Play-Latest.cmd、launcher/RELEASE-NOTES-v0.6.0-c23.txt、DESIGN_DECISIONS.md、HANDOFF.md、docs/collaboration/{PROJECT_STATE,WORK_LOG,TASK_BOARD}.md 与 handoffs/2026-12-18-ARM-148-Codex.md，logs/arm148-* 与 builds 下 c23 新包。验收第四格枪盾关系、双向连续受击与落马、正式包复验。

## ARM-147　重甲肩窝、夹枪与持盾遮挡（Codex 已交出）

2026-12-18 16:49 美东，codex/v0.6 6c70da2 → f9435ab。c22 已验证，[实际文件与验收](handoffs/2026-12-18-ARM-147-Codex.md)。原认领 game/scripts/visual/{rider_view,rider_arm_art,common_gear139,lance_art,fallen_rider}.gd、game/tests/test_{arms144,pose145,fall_v057,fall_scene_v050,rig147}.gd 与新增测试 UID、game/project.godot、game/export_presets.cfg、Play-Latest.cmd、launcher/RELEASE-NOTES-v0.6.0-c22.txt、logs/arm147-*、builds c22、E:/学习资料、DESIGN_DECISIONS.md、HANDOFF.md、协作记录与 2026-12-18-ARM-147-Codex.md。验收双向肩袖连续、整人遮挡、重甲大盾多枪与落马实拍。

## ARM-146　持枪双臂分区与腋下夹持（Codex 已交出）

2026-12-18　codex/v0.6 38f4369 → 6e07926，Windows c21 已验证。[实际修改与验证范围](handoffs/2026-12-18-ARM-146-Codex.md)。原认领 game/scripts/visual/{rider_view,common_gear139,fallen_rider,lance_art}.gd、game/scripts/core/rider_rig115.gd、game/tests/test_{arms144,pose145,rider140,release105,fall_v057,feel120_handoff,fall_scene_v050}.gd、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c21.txt、Play-Latest.cmd、logs/arm146-*、builds 下 c21、DESIGN_DECISIONS、HANDOFF、协作记录与 2026-12-18-ARM-146-Codex.md。

## ARM-145　夹枪、举盾、肘部与离鞍（Codex 已交出，文件释放）

2026-12-18　codex/v0.6 1f2446c。认领 game/scripts/visual/{rider_view,common_gear139,lance_art,fallen_rider,rider_arm_art,rider_body114}.gd、game/tests/test_{rider140,arms144,lance_polygons083,release105,fall_v057,fall_scene_v050,feel120_handoff,pose145}.gd 及新 UID、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c20.txt、Play-Latest.cmd、logs/arm145-*、builds 下 c20、DESIGN_DECISIONS、HANDOFF、协作记录与 2026-12-18-ARM-145-Codex.md。源码 df3d3b4，Windows c20 已切换，正式包 24 场景及试骑通过。

## ARM-144　骑手双臂交叉（已交出 c19，文件已释放）

2026-12-18　codex/v0.6 3a27a89。认领 game/scripts/main.gd、game/scripts/visual/{rider_view,lance_art}.gd、game/tests/test_rider140.gd、game/tests/test_arms144.gd 与 UID、game/tests/test_lance_polygons083.gd、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c19.txt、Play-Latest.cmd、builds 下 c19、logs/arm144-*、DESIGN_DECISIONS、HANDOFF、协作记录及 2026-12-18-ARM-144-Codex.md。

## POLISH-143　人物与入门装备、商业化第一轮（Codex 已交出，文件已释放）

2026-12-18　codex/v0.6 499ff9a。认领 game/scripts/visual/{common_gear139,rider_view,character_face}.gd、game/data/commons139.json、game/scripts/core/{catalogue,joust_match}.gd、game/scripts/main.gd、game/tests/test_{climb,route}139.gd、game/tests/test_*143.gd 及 UID、game/tests/test_shop130.gd（兼容导出 PCK）、game/scripts/ui/{equipment_icon,help_pages,outfitter143}.gd、launcher/PLAYER-GUIDE.txt、game/scripts/battle.gd、game/scripts/core/{game_state,outfit143}.gd 与 UID、game/project.godot、game/export_presets.cfg、launcher/RELEASE-NOTES-v0.6.0-c18.txt、Play-Latest.cmd、logs/p143-*、builds 的 c18、docs/development/POLISH143_READINESS.md、HANDOFF、DESIGN_DECISIONS、协作记录和 2026-12-18-POLISH-143-Codex.md。先分件和数值，再商业化差距、改进与后台验证。

已交出 c18 独立 Windows 候选包，源码图形与正式包无画面复验已做。保留默认入口 c17，待补正式包图形复验与低速积分收益检查。[交接](handoffs/2026-12-18-POLISH-143-Codex.md)。

## MEM-142　完整游戏内存与画面回归（已交出，释放文件）

[交接](handoffs/2026-12-17-MEM-142-Codex.md)　b8b7a20，c17 完成 13 场，含启动器的私有峰值合计最高 454.5 MiB，工作集峰值合计最高 493.1 MiB。11 个到期的旧 Battle 已回收，1 个在首批结束时未到检查点。延长复跑 5 次重开均回收。

2026-12-17　codex/v0.6　7cd48c3。目标 Windows 全流程 400–500 MiB，不降画质与动作质量。认领 game/{project.godot,export_presets.cfg,tests/test_memory142.gd 及 UID}、必要的渲染与资源优化（动手前追加具体文件）、logs/mem142-*、builds 的 c17、launcher/RELEASE-NOTES-v0.6.0-c17.txt、Play-Latest.cmd、DESIGN_DECISIONS、HANDOFF、协作记录、2026-12-17-MEM-142-Codex.md。独立桌面、内存限制和隔离档，验收多场与退出。

## MEM-141　低内存启动、运行保护与窗口回归（已交出，释放文件）

[交接](handoffs/2026-12-17-MEM-141-Codex.md)　源码 40505c5，发布包启动、内存、对局及进程回收复验通过。

2026-12-17 接手 codex/v0.6 69cb2bb。核实实际启动拒绝与运行峰值，降低不必要的启动预算和游戏占用，保护低内存机器，验证启动、最小化和退出。认领 Start-MemoryBound.ps1、launcher/{Launcher.cs,PLAYER-GUIDE.txt,Test-Memory141.ps1,RELEASE-NOTES-v0.6.0-c16.txt}、game/{project.godot,export_presets.cfg,scripts/main.gd,scripts/core/window_activity.gd,scripts/battle.gd,scripts/visual/{horse_skin,horse_art,rider_view,equipment_art}.gd,tests/test_memory141.gd 及 UID}、logs/mem141-*、Play-Latest.cmd、c16 包、DESIGN_DECISIONS、HANDOFF、协作记录、2026-12-17-MEM-141-Codex.md。

## RIDER-140　头颈、握枪与持盾、衣物动态（已交出，文件已释放）

源码 4e56086，独立桌面发布包复验及 ZIP 校验通过。[交接](handoffs/2026-12-17-RIDER-140-Codex.md)。

2026-12-17 接手 codex/v0.6 db4a8a7，保留其他工作区内容。认领 game/scripts/visual/{rider_view,character_face,head_fit,common_gear139,rider_arm_art,fallen_rider}.gd，必要时核对 core/rider_rig115.gd。game/tests/test_rider140.gd 和 UID、logs/rider140-*、c15 导出及 game/{project.godot,export_presets.cfg}、launcher/RELEASE-NOTES-v0.6.0-c15.txt、Play-Latest.cmd、HANDOFF、DESIGN_DECISIONS、协作记录与 2026-12-17-RIDER-140-Codex.md。

## EQUIP-139　无盾直击、连续移盾、坐骑体力与平民起步（完成，已释放）

2026-12-16 18:07 EST 接手 codex/v0.6 @ 381a0e5。保留 CLEAN-138 记录与已有本地变更。只在 GALUMU 内工作，后台隔离存档，本轮开发测试按用户指示关闭内存上限。认领如下。

- game/scripts/core/{joust_match,horse_condition,rider_condition,mounted_body115,catalogue,game_state,opponent_ai,campaign,expedition131,free_duel120}.gd，game/scripts/{main,battle}.gd，ui/{equipment_icon,equipment_comparison,combat_status098,combat_report,help_pages}.gd。
- game/scripts/visual/{common_gear139,horse_skin,rider_view,rider_arm_art,helmet_view,head_fit,equipment_art}.gd，game/data/commons139.json，game/tools/common_sprites139.gd，game/assets/art/commons139/，game/tests/test_*139.gd、test_arm068.gd、test_horse_condition065.gd（检查极远坐标误落马及恢复量）、test_load133.gd、test_shop130.gd、test_{guide087,save087,economy_fault109,frontdoor110,journey110,expedition_rules131,progress132}.gd（核对新手钱袋、重量及回滚）和相应 uid，logs/equip139-*。
- game/{project.godot,export_presets.cfg}，Play-Latest.cmd，launcher/RELEASE-NOTES-v0.6.0-c13.txt，builds/LanceAndLaurel-v0.6.0-c13，HANDOFF、DESIGN_DECISIONS、协作三表、交接 2026-12-16-EQUIP-139-Codex.md。

补充认领同一任务的马衣页修复。c13 隔离画面复现灰驴白块，追加 game/scripts/main.gd、test_looks139.gd 的像素回归、launcher/RELEASE-NOTES-v0.6.0-c14.txt 及 c14 版本元数据和构建目录，保留 c13 对照。

补充认领 game/scripts/core/practice_guide.gd、game/scripts/battle.gd、game/tests/test_guide087.gd 与 test_learning122.gd。c13 小窗测试存在一直催马却难以完成实击教学的问题，按新体力规则给出分段提示并复测。

补充复验 game/tests/test_experience122_broken_aim.gd。核对分屏资源在无场景时不会创建，并按既有双赛道投影独立计算断枪前后枪线的允许范围。

补充认领 game/tests/test_paced_play139.gd 和对应 UID。用相同实战装备和种子序列，对照固定追头与分段催马、观察盾位的引擎脚本。只加外部测试，不改发布包。

完成情况见 [EQUIP-139 交接](handoffs/2026-12-16-EQUIP-139-Codex.md)。默认启动 c14，包源 `487e2d4`。项目文件已释放，后续优先复核第 13 关与重甲实战。

## CLEAN-138　本地保留最近三版（完成，已释放）

已核验 c10、c11、c12。详见 [清理记录](handoffs/2026-12-16-CLEAN-138-Codex.md)。

2026-12-16 17:47 美东，Codex，基线 381a0e5。范围为 builds 旧包与验证副本、logs 和 docs/development/{logs,screenshots,video,motion_v044,audio} 中未跟踪的旧测试生成物、tmp 中旧版临时产物、logs/perf137-cleanup138 清单及 docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md 与 handoffs/2026-12-16-CLEAN-138-Codex.md。保留 c10、c11、c12 的相关记录和完整性，保护源码、存档及其他工作区修改。

## PERF-137　冲锋长帧、双落马辨识与首场实战（已交付，文件释放）

2026-12-16 Codex，codex/v0.6，包源 97a70eb，试玩入口 5859cda。见 [复核记录与未决项](handoffs/2026-12-16-PERF-137-Codex.md)。第 15 关、双落马标识和长帧修复已复测，仍有偶发慢帧及第 16 关初装难度风险，待下一轮复核。

原认领范围如下。

Codex，2026-12-16 09:21 美东，基线 codex/v0.6 cd51406。认领 game/scripts/battle.gd、main.gd、core/{campaign,opponent_ai,joust_match,mounted_body115}.gd、visual/{impact_fx,fallen_rider,rider_view,horse_skin}.gd、ui/battle_hud.gd、game/project.godot、game/export_presets.cfg、game/tests/test_ladder132.gd、game/tests/test_{trace,readability,paired,guard,backlog,fixture}137.gd 及对应 UID、logs/perf137-*（用户后续授权仅本轮后台诊断关闭内存限制，保留独立桌面和超时）、launcher/RELEASE-NOTES-v0.6.0-c10.txt、launcher/RELEASE-NOTES-v0.6.0-c11.txt、launcher/RELEASE-NOTES-v0.6.0-c12.txt、game/tests/test_surface137.gd 及 UID（复测绘制阶段尖峰与马衣网格等价）、Play-Latest.cmd、DESIGN_DECISIONS.md、HANDOFF.md、docs/collaboration/{WORK_LOG,PROJECT_STATE,TASK_BOARD}.md、handoffs/2026-12-16-PERF-137-Codex.md。先查意大利板甲冲锋长帧，保留原画质、动作和冲击，再辨识双落马玩家、对照 15 关与相邻关卡。复测、独立导出、核对远程。

## PERF-136　重装落马、关卡防守与长时复验（本轮交付，文件释放）

Codex 已交付 Windows c9，认领文件全部释放。核查单人及双方落马、关卡防守、马衣网格和长时间重开。下一轮可单独认领第 15 关双落马、偶发长帧与紧凑姿态。证据和范围见 [PERF-136](handoffs/2026-12-15-PERF-136-Codex.md)。

## AI-135　关卡防守与帧耗时（本轮交付，文件释放）

Codex 已完成第 9–14 关防守、实包对照、单人落马并行求解和 Windows c7 导出，未动旧包与无关工作区差异。证据、实际范围与待验项见 [AI-135](handoffs/2026-12-15-AI-135-Codex.md)。第 14 关固定高位收益低，需真人复核换线难度。落马帧率仍有波动。

## PHYS-134　左右换边与落马平衡（本轮交付，文件释放）

Codex 交付 Windows v0.6.0-c5，保留 c4。已完成左右等姿势对照、破盾临界、完整对局及后台画面验证。实际修改和遗留问题见 [PHYS-134](handoffs/2026-12-15-PHYS-134-Codex.md)。第 11 关的高位防守待扩大样本。
## FEEL-133　冲锋速度、正面受力与持盾覆盖（本轮交付，文件释放）

已交出 v0.6.0-c4。受控冲击、移动对冲与发布包渲染已复验，实机外放与真人手感待验。复验方法及遗留风险见 [交接](handoffs/2026-12-15-FEEL-133-Codex.md)。以下为原认领范围。

Codex 从 codex/v0.6 的 66509b5 接手，认领 game/scripts/battle.gd、core/{joust_match,horse_condition,mounted_body115,shield_geometry,contact_feedback}.gd、visual/{charge_split126,exchange_director,impact_fx,rider_view,rider_body114,sound_bank,horse_gait}.gd、game/tests/test_*133.gd 与对应 UID。按实测修改。另认领 game/project.godot、game/export_presets.cfg、Play-Latest.cmd、launcher/RELEASE-NOTES-v0.6.0-c4.txt、协作与设计记录。保留 c3、用户存档及已有工作区差异。仅后台、保护开启。

## CORE-132　Windows 第一阶段验收与打磨（本轮交付，文件释放）

2026-12-15，Windows c3 运行时 670345a，后续启动和复验 c36b146 已核对远端。本轮认领均释放。遗留性能、姿态和对照清单见[交接](handoffs/2026-12-14-CORE-132-Codex.md) · [复验及问题](../development/CORE132_VALIDATION.md)。

补充认领 docs/collaboration/handoffs/2026-12-14-CORE-132-Codex.json，记录本地复验批次和报告散列，不上传存档、截图和发布包。

补充认领 game/tests/test_bundle087.gd 与 game/tests/package_phys115.py。复用旧版包校验流程，保留旧版清单断言，新增 v0.6 发行资产与便携压缩包检查，解压副本留在本地测试日志目录。

补充认领 game/scripts/visual/horse_skin.gd，快速翻阅选关的预载与马衣图集驻留对照。test_setup132.gd 扫描 80 关，test_stride132.gd 校正截图时的步态坐标和手动更新。保留原图、采样和保护器。

补充认领 game/scripts/core/free_duel120.gd 与 game/tests/test_setup132.gd，明确自由对战各档出枪节奏和实际装备，检查全卡点击和不同视口。沿用四档设置与共享战斗规则。

补充认领 game/scripts/visual/shield_art.gd、game/tests/test_shields132.gd。盾面先比对投影、左右手、破损和反冲画面，再看性能收益。

补充认领 game/scripts/core/duel_touch132.gd、practice_guide.gd 和 game/tests/test_progress132.gd、test_touch132.gd。触屏只接引擎事件与 HUD，不修改 Windows 默认按键。

首轮远征和触屏已交 2aa47de、78ab271。动作性能诊断补充认领 game/scripts/visual/{rider_body114,fallen_rider,horse_gait,rider_view,exchange_director,impact_fx,sound_bank}.gd，game/scripts/core/{rider_rig115,mounted_body115}.gd，game/tests/test_posture132.gd、test_timeline132.gd、test_*132.gd 与同名 UID。预留 docs/development/CORE132_VALIDATION.md 和 docs/collaboration/handoffs/2026-12-14-CORE-132-Codex.md。保留现有物理步、约束采样、画质和原始证据，候选须先做对照。

Codex 2026-12-14 14:24 EST 从 codex/v0.6 cb90661 接手，至次日 02:24 EST 预留 12 小时。认领 game/scripts 下 main.gd、battle.gd、core/{expedition131,game_state,opponent_ai,joust_match,horse_condition}.gd、ui/{expedition_ui131,help_pages,combat_status098,ui_factory}.gd、动作和声音的具体脚本依诊断补记，game/tests 下 test_*132.gd、run_*132.ps1、test_expedition_ui131.gd，以及 project.godot、export_presets.cfg、Play-Latest.cmd、launcher 玩家说明、发布说明与协作文档。保留旧审查、旧结果、已有未跟踪文件和旧包。先核对远征界面和关闭，再修稳定性、马匹落马、声音与命中反馈、AI 和操作，按触屏兼容原则检查 Windows。无广告和内购。仅后台，保护开启，隔离存档及桌面。

## EXPEDITION-131　骑士远征与地区外观

Codex 从 08a885b 接手，认领 game_state、main、battle、catalogue、lance_art、shield_arms098、expedition131、expedition_ui131、test_*131、发布入口和交接文档。旧审查与旧测试结果保留。

已完成三小时低内存验证。批次摘要在本次交接的同名 JSON，补测第十三关的配对赛另列。等待最终画面复测和 Windows 包验证，Play-Latest 暂留 c14。

## SHOP-130　商品辨识

续办：Codex 认领 main.gd 商品文案、c14 后台导出、五栏复验及启动入口。

Codex 从 775c6c5 接手，认领 catalogue、main、装备图鉴与出战贴图、发布入口及验收。源码、正式包与军械库五栏复验完成。

## ECON-129　重复游玩、银币购买力与按钮视觉

Codex 接手 3b43bd1，认领 ui/ui_factory.gd、ui/tournament_button.gd、ui/equipment_comparison.gd、main.gd 与 battle.gd 中的选择按钮、专项测试、经济与玩法评审、版本入口及交接。已完成 30 分钟实际对战、六条交易路线、c13 菜单及军械库发布包复验，文件已交出。

## HORSE-128　命中复盘、催马与马衣动态

Codex 接手 f3b027b。认领 contact_review120、main、help_pages、battle、horse_condition、joust_match、equipment_expansion、equipment_comparison、horse_gait、horse_skin、rider_view、impact_fx、相关验收及版本入口。

## INPUT-127　控枪、伤害反馈及一小时平衡复验

Codex 从 322ae3d 接手，已修正跨窗控枪及生命反馈。c11 发布包完成 69 场一小时后台实景、90 组伤害和 12 组等速步态复验。见本轮 INPUT-127 交接。

## PERF-126　Codex，2026-12-09

基线 99987f3。完成 battle.gd、visual/charge_split126.gd、冲锋热点脚本、版本入口及交接。c10 发布包的分屏、合屏与引擎瞄准、第 9–11 关、盾心承压及 30 分钟渲染均已复验。测试另涉及 test_play087.gd、profile_result099.gd、test_split126.gd 与 test_trunk126.gd。[验收与剩余尖峰](handoffs/2026-12-09-PERF-126-Codex.md)

## GLOBAL-125，2026-12-08，已完成后台复验及 Windows 导出

验收增加 game/tests/test_guard125.gd，覆盖普通盾击的传力、终局提示、双朝向连续抬盾与最后姿态调整。
半小时复查发现军械库底部残留研发提示，补充 game/tests/test_armory125.gd 验证实际页签、卡面及发布包。c9-r2 独立打包。
同步 test_compare087.gd、test_icons085.gd 对装备详情的可见文案约定，保留加载、切换和购买状态的原有断言。

追加 game/scripts/battle.gd（详细 HUD 同步盾位）、launcher/Launcher.cs 与 launcher/RELEASE-NOTES-v0.5.0-c9.txt。c8 后保护器新增三个 QA 参数，发布外壳继续使用普通玩家配置。

基线 6288562。全局盾击、姿态、军械库、持盾手臂与 Windows c9。文件为 joust_match.gd、contact_feedback.gd、rider_rig115.gd、combat_report.gd、combat_status098.gd、equipment_comparison.gd、main.gd、project.godot、export_presets.cfg、Play-Latest.cmd、launcher/Build-Launcher.ps1 及本轮交接。原三份他人差异保留。

## 2026-12-07 FEEL-124：进场音乐与声音生命周期（已验证，释放占用）

有限进场乐、开冲淡出、接触避让及防串营地音乐完成。最终 39 项集成、原音效回归通过；声音 UI 的预期存档故障由人工审查确认。证据见 FEEL124_REVIEW 与 FEEL124_VALIDATION。全部后台、保护开启；无真人听音、无新导出。旧姿态／公平／60FPS任务保持未完成。本轮文件占用释放，以下为认领历史。

追加认领 `docs/development/FEEL124_VALIDATION.json`，保存可随 Git 交付的运行摘要与来源散列。原始失败与运行目录保留，不改通用错误扫描器。

基线 `69cdad5411dd0f5f7534366699eaea261aff5682`，`codex/v0.5`。保留两份 V051 审查文档及 rules_v045_results.json 的既有差异。独占本轮 `game/scripts/visual/sound_bank.gd`、`game/scripts/battle.gd`、`game/scripts/main.gd`、新增 `game/assets/audio/entrance_v124/`、`game/tests/test_entrance124.gd`／UID、`game/tests/generate_entrance124.py`、`docs/development/FEEL124_REVIEW.md` 及共享交接文档（HANDOFF、PROJECT_STATE、WORK_LOG、TASK_BOARD、新交接）。补齐有限进场乐，检查音乐切换、静音、暂停、命中避让和退出；保留现有材质撞击与镜头反馈，不修改物理、画质或保护。后台验证，不接管屏幕。

## 2026-12-04 限时续验最新状态

剩余26个攻防配置已补齐，R2共50配置/100角色行完整审计通过；实际侧0/侧1胜0/6，平43、未决1，不能称公平通过。当前Body增加保守大腿—胸甲粗筛，不减采样、步长或画质；128个完整case与旧生产精确相同，6000几何对照、正式接触合同及两轮12组逐步等值通过，计算耗时小幅减少约1.6%/2.1%。

昏迷坐姿、紧凑躺姿和稳定60FPS仍未解决。新版实际GPU约87秒因系统可用RAM降至410MiB被保护终止，游戏private约663MiB，隔离桌面已关闭；不称完整实景通过。普通游戏保护不变，本轮仅显式QA临时降低启动预留，运行中500MiB系统余量、进程硬上限、CPU/超时保留。未接管屏幕、未导出、未改正式档或旧c8。

完整交接：`docs/collaboration/handoffs/2026-12-04-EXPERIENCE-123-30MIN-Codex.md`；证据：`EXPERIENCE123_COUNTER_C14_FULL.json`、`EXPERIENCE123_CHECKPOINT_22.json`。当前无测试进程，释放本轮占用；三份他人差异保留。整体阶段仍未完成。


## 2026-12-04 19:51 UTC 限时续验认领

追加认领 `Start-MemoryBound.ps1` 与 `game/tests/run_phys115.ps1`：仅显式轻量QA开关降低启动预留到768MiB，运行中500MiB余量、512MiB进程硬上限和其它限制不变，普通游戏/GPU默认不变。依据用户本轮临时放宽授权。

root接手8dfefd0，最多30分钟，独占本轮共享交接、COUNTER_C14_FULL.json、新运行目录及必要的Body/性能诊断修复。先补26配置再处理姿态与性能；保留三份他人差异，不接管屏幕，不降低画质或步长。用户允许暂撤内存保护，但此次先沿用原保护执行，禁止重复无界启动。

## 当前占用状态（2026-12-04，C14部分复验保存）

EXPERIENCE-123仍进行中，动态验证因1268MiB启动预算暂停；前三批24/50配置已完成，剩余26配置未运行。root与本轮三个子代理的文件占用在此保存后释放，以下认领行作为历史记录保留，不表示仍有进程或编辑锁。三个子代理均已交出；无引擎、编译器或桌面操作正在运行。下一位接手先核对实际HEAD与未提交差异，按 `EXPERIENCE123_COUNTER_C14_REVIEW.md` 续跑，不覆盖第04批拒绝证据或三份他人差异。分组性能入口仅静态准备，未通过引擎解析／运行。

root追加认领 `EXPERIENCE123_COUNTER_C14_REVIEW.md` 与现有共享交接：汇总实际24配置、受保护启动暂停和静态审查。`test_body_groups_current123.gd`／UID已由c14_source_review交出；root已核对83项来源及36块计时插入和一处调用展开的原始字节逆变换，尚未实际解析或运行。当前资源不足，不降低任何保护，不把准备好的诊断称为性能改善。

c14_fairness_entry 追加独占 `game/tests/audit_counter_c14_123.py` 及 `logs/experience123-c14-counter-audit-dev/`，制作显式R2批次的有界审计；可用Python只读核查实际报告，不运行引擎。root认领 `EXPERIENCE123_COUNTER_C14_PARTIAL.json`：前三批24配置完成，第四批启动预算拒绝、未创建引擎，旧目录保留；剩余26待内存恢复，部分结果不称完整公平验收。

c14_source_review 追加独占 `logs/experience123-c14-profile/` 与新 `test_body_groups_current123.gd`／UID，仅准备当前C14计算分组观察。实际90秒重甲全场47.01FPS、落马24.68FPS，性能门未过；先保留同状态与观察开销证据，不改步长、采样或画质。root唯一引擎执行。c14_portable_contracts已交出三个新测试，root已追加盾面与原捕获/碰撞对齐断言并完成复验。

root发现并修复 legacy 落马盾面坐标转换遗漏，`fallen_rider.gd` 仅追加四行；原未修两次实际失败保留，质量/衔接复验通过。c14_fairness_entry 追加独占新 `test_counter_legacy123.gd`／UID、`EXPERIENCE123_COUNTER_C14_PLAN_R2.json`，新冻结本次来源，原C14计划/入口不改。root另认领 `EXPERIENCE123_C14_TRAJECTORY.json` 及其本地审计工具，明确128与后续十例GPU之间仅有legacy转换差异。

c14_fairness_entry 独占新增 `game/tests/test_counter_current123.gd`／UID 和 `docs/development/EXPERIENCE123_COUNTER_C14_PLAN.json`：为原 E1 同策略50种子新登记当前C14来源；原控制、角色身份检查、绝对侧汇总与旧C0证据保持。仅准备，root唯一执行引擎，尚未运行不得写通过。

root继续认领 C14 正式来源回归、CHECKPOINT_21 及 `EXPERIENCE123_C14_INTEGRATION.md`。c14_source_review 只读审查五个已登记生产差异；c14_portable_contracts 独占新增 `game/tests/test_body_registration123.gd`、`test_self_contact123.gd`、`support/body_contract123.gd` 及各自 UID，将已有质量登记/实体接触合同转为当前源码入口，不改原验收和旧证据。root为唯一引擎执行者；所有动态检查后台并保留保护。

root认领 C14 有限正确性接入（b3f27a8）：`game/scripts/visual/rider_body114.gd`、`game/scripts/core/mounted_body115.gd`、`game/scripts/core/joust_match.gd`、`game/scripts/core/rider_rig115.gd`、`game/scripts/visual/fallen_rider.gd`。实际C14原128及8例GPU已通过、完整轨迹一致；只接入已审物理/握点差异，保留当前MP2调度和失败锁。18昏迷坐姿及部分紧凑末姿仍未完成，非动作/发布放行。接入后另验默认生产、并行及画面。

root继续认领 `EXPERIENCE123_CHECKPOINT_20.json`、`EXPERIENCE123_NATIVE_GPU_ABBA.json` 与共享交接：记录实际肩消融、原生线程/128/真实GPU结果；C14完整128另跑，尚未完成前不填通过。

root追加认领 `tools/boot-kernel123/live-r4/`：在真实Main/Battle继承工厂中只安装候选足部计划，准备无hot trace的重甲90秒ABBA；必须实际128通过后冻结和运行。不改正式源码、画质、动作、生产入口或既有MP3证据。

root续认领（b3f27a8）：子代理已交付静态文件；新增 `tools/boot-kernel123/r4/test_natural_prepared123_r2.gd`、`fix_natural_entry_r2.py`、`validation/natural-r4-m1-r2/`，修复诊断自身函数定位，不改原128流程；另接收 SUPPORT_LOAD_REVIEW、ANATOMY_NEXT 并负责后续实际回执。原r1及两次失败保存，生产M1不变。

physics_review追加独占 `logs/experience123-shoulder-ablation18/` 与 `game/tests/test_shoulder_ablation123.gd`/UID：首次原静止之后原力/仅去肩后伸弹性两秒因果诊断，不作为生产修改。contact_review独占 `EXPERIENCE123_ANATOMY_NEXT.md`，核查颈合同来源及最小自由度方案，只读设计研究。root继续全部动态/共享文档职责。

physics_review追加独占 `logs/experience123-support-load18/`、`game/tests/test_support_load123.gd`/UID及对应载荷审查：C14-18四真实子步纯观察，原轨迹严格等值。root追加认领CHECKPOINT_19并汇总共享交接，继续唯一引擎执行。

追加独占：physics_review负责 `logs/experience123-tissue/C14/` 与 `game/tests/test_experience123_c14_fuzz.gd`/UID，仅C11+A1及撤M2对照，不调参数；contact_review负责 `logs/experience123-neck18/` 与 `game/tests/test_neck_pose123.gd`/UID和 `EXPERIENCE123_SEATED18_REVIEW.md`，只读定位颈限/绘制，当前不增加自由度或改范围。root认领CHECKPOINT_18并继续唯一后台引擎执行。

续认领（基线 bfc5c5c）：contact_review独占 `EXPERIENCE123_SUPPORT_V2_REVIEW.md`、`logs/experience123-seated18/`及新的18延续诊断入口，只读记录首次静止前后同一身体，不调材料、不改生产；physics_review独占 `logs/experience123-tissue/C13/`及对应新fuzz入口、A1独立自然来源清单和 `EXPERIENCE123_ARM_PROJECTION_REVIEW.md`，机械组合A1并保留旧门；support_trace独占 `tools/boot-kernel123/r4/`，只准备每足不可变原生计划新候选，旧r3和全部失败保留。root独占新增回执索引17及后续共享交接，且是唯一引擎/编译执行者。

root追加认领 `docs/development/EXPERIENCE123_NATIVE_REVIEW.md`、`EXPERIENCE123_CHECKPOINT_15.json`及`EXPERIENCE123_CHECKPOINT_16.json`，登记后续实际红绿、后台画面与未采用性能候选；不改变生产。

root追加认领 `game/tests/audit_experience123.py`：修正有限隔离渲染回执被误标为headless的展示字段，保留实际原回执和所有历史索引。

physics_review追加独占 `game/tests/test_spine_material123.gd`／UID及 `docs/development/logs/experience123-material-contract/M2/`：只验证脊柱限幅弹性与实际耗能切线，一项可逆候选基于正式M1；保留系数、支撑倍率、普通拖曳、弹性及端限，不改生产或原验收，不预称自然姿态修复。root唯一引擎执行。

contact_review追加独占 `game/tests/test_arm_tangent123.gd`／UID及 `docs/development/logs/experience123-arm-contract/`：先做真实身体手臂耗散对骨长速度切空间的有限局部取证，不改生产/冻结候选/四秒门，也不预称该离散误差为自然收势根因。root唯一引擎运行。

physics_review追加独占 `docs/development/EXPERIENCE123_SPINE_REVIEW.md`，复核真实M2材料红绿与后续自然回归，记录限定范围，不把局部断言当动作达标。

root认领 `DESIGN_DECISIONS.md`：记录用户明确批准清醒骑手有实际支撑的半跪姿；原历史失败不改标签，另审实际接触与稳定性验收，昏迷/死亡不使用该例外，四秒收势和无悬腿要求保留。

physics_review追加独占 `docs/development/logs/experience123-tissue/C12/` 与 `game/tests/test_experience123_c12_fuzz.gd`／UID：在冻结C11五工厂上仅叠M2两段脊柱切线修正，重新登记当前真实来源，保持旧控制/质量/接触和原128断言。先核对18是否仍昏迷坐姿及原4/108/123/113失败，不直接采用组合、不改旧证据、门或生产。root运行。

contact_review追加独占 `game/tests/support/conscious_support123.gd`／UID、`game/tests/test_experience123_supported_fuzz.gd`／UID及 `docs/development/logs/experience123-supported-v2/`：落实用户批准的清醒实支撑半跪验收，旧门/旧报告保持；新版本保留legacy_failures，只有实际满足清醒、真实肢体接触与连续稳定窗口时才对gap门分类，四秒/无悬腿/移交保持。要求昏迷/死亡/缺字段/旧标签/仅盾盔/越界COM/假静止等负例；不改生产、不运行引擎。

physics_review追加独占 `docs/development/logs/experience123-arm-contract/A1/` 与 `game/tests/test_arm_projection123.gd`／UID：以正式M1为基线，仅实验肩/肘速度耗散的双骨长度质量正交投影，rate/有效质量/回传一致，胸平动旋转参与；不改变弹性、材料/摩擦预算、地面约束、步数或生产。局部单算子测试区分整套_damp_joints其它耦合，不宣称一次投影修好全身。先静态核对和局部真实反作用，再原4/108自然例决定是否扩展。

### EXPERIENCE-123 续修认领（2026-12-04，a93aab7）

- root继续持有生产与共享交接文件；新增 `game/tests/test_fall_task_fault123.gd`／UID由contact_review制作，root执行。修复旧双落马等待失败后继续发布的问题，正常回归已通过，异常路径待验。
- physics_review独占新增 `game/tests/test_passive_material123.gd`／UID及 `docs/development/logs/experience123-material-contract/`，先验证实际被动材料曲面和深屈膝交叉梯度，禁止按第49例反解参数；不改生产、不运行引擎。
- support_trace独占新增 `docs/development/EXPERIENCE123_FALL_PERF_NEXT.md`，只读提出一个可逐轨迹证明等值的落马计算优化；root仍为唯一受保护引擎执行者。
- 继续后台隔离、资源保护与QA档；不导出、不改c8入口，不以候选局部通过宣布阶段完成。
- contact_review追加独占 `docs/development/logs/experience123-contact/F4/`、`game/tests/test_experience123_extension_f4.gd`／UID和`test_experience123_f4_fuzz.gd`／UID：仅在当前F3上验证剩余刚性头盔／盾面法向后接点刷新，不混C10或新参数。先核对既有失败证据，未执行过该组合才建立候选；root运行。
- root追加认领 `docs/development/EXPERIENCE122_ACCEPTANCE.md`，在保留历史证据的前提下更新阶段总状态，区分已实现、最终来源待验和必须真人参与的门槛。
- physics_review独占新增 `docs/development/EXPERIENCE123_MATERIAL_REVIEW.md`，记录实际材料红绿和M1范围；root正在受保护执行M1原128，来源冻结。
- contact_review独占新增 `docs/development/logs/experience123-tissue/C11/`、`game/tests/test_experience123_c11_fuzz.gd`／UID。组合已独立验证数学修正的C10、F4和M1；逐段反剥离证明，不改旧失败、参数、四秒或同体移交门槛。候选组合仍须实际回归，不能以局部通过放行。
- support_trace独占新增 `tools/boot-kernel123/`，准备可选Godot4.5.1原生靴几何批处理的最小接口，先审构建依赖和受保护编译方式；不安装系统软件、不改生产、不运行引擎。原GDScript回退、全部采样、浮点次序和严格等值门保留。此为实验，不代表已提速或已采用。
- physics_review独占新增 `docs/development/EXPERIENCE123_C11_INTEGRATION_REVIEW.md`，只读列出C11的函数级生产移入范围与MP2保留边界；root仍独占集成，组合完整自然与画面未通过前不放行。root单独管理`tools/boot-kernel123/toolchain/`官方编译器下载／散列验证，未安装到系统。

- root接续 M1 正式移入与后台画面，生产 Body SHA b1118db6e08c26500d2f9bddae8c88f9411052c378a5a15f2bf347ebe260ec84；仅六个已审片段，默认材料及八个变化案例通过。contact_review已释放 EXPERIENCE123_C11_FALL_REVIEW.md；113姿态选择待用户回复，四项组合失败不改门。physics_review仅继续只读分析其它限幅弹力的导数一致性；support_trace只读复核原生局部工具，root唯一编译与引擎执行。

## EXPERIENCE-123：异常落姿、攻防公平与帧率（2026-12-03，进行中）

- contact_review 追加独占 `logs/experience123-fairness/C4/` 与 `test_experience123_counter_c4.gd`／UID 与 `test_experience123_grip_controls.gd`／UID：只修 C2 正式基线的握点弧屏幕角误用，不带新身体；先做局部等值、真实构造与自然对冲，沿用 C3 有效输入协议作独立对照。
- support_trace 追加独占 `logs/experience123-perf/P4b/` 与 `test_experience123_perf_p4b.gd`／UID：P4 实际 part/foot 键错配未进入展开，保留失败原件；新候选仅修键并增加真实调用覆盖，原全状态及性能门不变。
- physics_review 追加独占 `logs/experience123-contact/build_split123.py`、`F1e/`、`F1s/`：从正式 Y 分别只取扩展点和靴面接触修正，保留 F1 原件，沿用原实际落马/接触回归，不改生产。
- physics_review 追加独占 `logs/experience123-contact/F2s/`、`logs/experience123-contact/build_F2s.py` 与 `test_experience123_contact_support.gd`／UID：Y+F1s 靴面修正，加真实头肩支撑和当前子步端点识别；不合并质量/材料/新骑姿，先验原19/55及原五例，再决定完整128。
- support_trace 追加独占 `test_experience123_mounted_parallel_tolerance.gd`／UID 与 `logs/experience123-mounted-parallel/MP2/`：单独预登记四场自然终局的数值传播界和严格语义门。MP1位相等失败不改写，MP2不等于生产放行；未分类字段严格、事件与控制决定不能被容差吞掉。
- contact_review 追加独占 `test_experience123_counter_c3_pose.gd`／UID、`test_experience123_counter_c4_pose.gd`／UID 与 `logs/experience123-fairness/C3_pose/`、`C4_pose/`：两已知种子的同频胸/骨盆/脊柱目标只读记录，原C3/C4协议不改，以定位未受击前倾，不直接合入未经验证的N/P。
- physics_review 追加独占 `logs/experience123-contact/F2s_observer/` 与 `test_experience123_contact_tail.gd`／UID：仅19末窗累计受力阶段标量和实际限速触发，目标输出小于1MB，先核对同帧哈希/原结果。保留可见轮廓休眠门，不强制定格。
- contact_review 追加独占 `logs/experience123-fairness/C5/`、`test_experience123_torso_feedback.gd`／UID 与 `test_experience123_counter_c5.gd`／UID：同源观察证明原C3已有约50度未受击前倾，胸/骨盆参照抵消了肌肉误差；仅C4+U世界反馈，保留原角度和力矩限制及BodyY，不引入N/P/质量/组织。
- physics_review 追加独占 `logs/experience123-contact/F3/` 与 `test_experience123_tissue_tangent.gd`／UID：只修已限幅跨关节组织弹性与临界阻尼仍用未限幅切线的不一致，保留其他参数；先数学红绿再原自然姿势。contact_review 的 C5 占用增加 `test_experience123_c5_fuzz.gd`／UID，复用原完整128协议。
- support_trace 追加独占 `test_experience123_mounted_parallel_perf.gd`／UID 与 `logs/experience123-mounted-parallel/MP2_perf/`：保留原13边界严格门；独立验证Trace串行回退；正常模式按已预登记MP2界及严格语义做三批实际总步骤计时，每批收益≥3%。四场传播通过不代替这些门。
- contact_review 追加独占 `logs/experience123-fairness/C6/`、`test_experience123_hip_reference.gd`／UID、`test_experience123_c6_fuzz.gd`／UID 及case35只读短观察入口：仅C5的髋目标加入实际已有desired_hip参考，身体/材料不改，原RNG和1.2秒冲击不变，先单变量验证受击前失鞍。
- physics_review 追加独占 `game/tests/test_tissue_tangent123.gd`／UID：自包含生产回归，实际弹性反作用差分与耗能/互易检查，不依赖历史日志；F3完整128通过前不据此合入。
- root 追加独占 `game/scripts/battle.gd`，与已认领的 `core/joust_match.gd` 集成 C2：双方初始枪角使用共同物理角，无有效鼠标高度时同步一次默认输入。C1规则和C2实际Main/Battle后台启动、暂停、重开已验证；集成后再跑正式源码回归。
- contact_review 独占 `test_experience123_initial_aim_regression.gd`／UID，提供不依赖日志副本的生产回归；已完成的 C2_live 候选与证据保持冻结。
- contact_review 追加 `test_experience123_counter_c2.gd`／UID、`audit_counter_c2_123.py` 及 `logs/experience123-fairness/C2_counter/`，原50种子协议与父驱动不变，按新C2来源另建准入和审计，不改旧C0证据。
- contact_review 另认领 `test_experience123_contact_refresh.gd`／UID：F1两处接触刷新应有独立生产回归，不与T5质量/骑姿组合绑定。root在当前C2加原Y身体上单独验证F1完整128与实际画面后再决定集成，不将T5局部通过当成F1生产放行。
- F1回归追加同负责人 `game/tests/support/contact_probe123.gd`／UID，仅观察真实扩展接触调用并转发原方法；默认正式Body，显式候选仅替换父路径并记录来源。C2反制旧协议发现未瞄准时仍发送旧屏幕角，暂保留两批为隔离对照，不冒称正式C2无输入验收；contact_review另准备 `test_experience123_counter_c3.gd`／UID及 `logs/experience123-fairness/C3_counter/` 协议证明，先审查唯一控制器初始角差异再运行。
- physics_review 追加独占 T6、精确支撑快照及新T7候选/专项测试：按实际接触区分自由悬摆和受地面约束的臂链，不改基础阻尼、摩擦或强制定格。完整矩阵通过前不集成身体。
- support_trace 独占 `logs/experience123-mounted-parallel/MP1/` 及 `test_experience123_mounted_parallel.gd`／UID：同一物理步独立双身体并行，主线程准备、及时等待、原序发布；逐步等值与实际收益通过前不集成。最终来源在C2集成后冻结。S1反序真实对照无稳定收益，暂不采用。
- MP1首个实际并行严格对照在tick634出现1.73e-18腕部补偿差异，未进入性能测试。support_trace追加独占新 `logs/experience123-mounted-parallel/MP1_math/`、`test_experience123_thread_math.gd`／UID，记录原方法实际输入与主/worker同输入运算，先定位差异，不修改旧MP1或放宽容差。
- support_trace另认领新 `logs/experience123-perf/P4/` 与 `test_experience123_perf_p4.gd`／UID：固定48项靴皮肤采样的生成式展开，权重位值、乘加顺序、全部采样不变，未知拓扑回退原循环；原值轨迹与实际计时通过前不集成。physics_review认领O_T7b和新 `test_experience123_arm_current*.gd`／UID，仅4/123末窗有界只读观察，观察和无观察必须全帧相等。

- contact_review 追加独占 `logs/experience123-fairness/C1/` 及 `test_experience123_initial_aim.gd`／UID，核对构造中性角与Battle无有效指针时默认角的坐标单位，候选区分仅构造修复和调用端同步；正式Brain/玩家输入保留原行为，不修改旧策略协议。
- support_trace 追加独占新P3等值计算候选及配套测试，限定同一姿态脊柱角/颈锚点复用、实际投影后立即重新计算；不改变采样、迭代、算式顺序或物理语义，原值逐步一致和预登记3%收益仍须实际检查。

- root 独占 `build_contact_combo123.py` 及 `logs/experience123-tissue/T5/`：冻结T4加局部F1，两函数反向替换精确还原T4；已运行15例，原五例通过，28/52/113/123仍失败，完整矩阵待验。禁止据局部改善放行。
- physics_review 独占新的T5只读受力观察器与配套诊断入口，重点113肘膝支撑、52盾尾及28手尾；观察不得改变求解，须与无观察完整案例等值。contact_review继续只读区分反制脚本主动高盾与真正侧偏差；不把所有盾击当漏头。
- support_trace 已交付 `logs/experience123-shield-cache/S1_live/`、`test_experience123_shield_live.gd`／UID，root实际GPU对照中。继承正式Main场景，仅诊断构造器切换挂载Rider；父子绘制总费用、缓存失效率及真实重开/关闭的弱引用释放均需检查。S2一像素不一致已拒绝，不改容差。

- contact_review 独占 `logs/experience123-contact/F1/` 及 `test_experience123_extension_friction.gd`／UID：以正式Body做独立局部红绿，仅刷新盾/头/足皮法向解算后的真实接点、足部三顶点杠杆和滑移。保留原点序、法向乘子、摩擦系数、反馈和滚阻，不改生产。root在专项通过后另建与T4组合的T5，完整回归前不集成。

- physics_review 独占 `logs/experience123-tissue/T4/` 与对应前侧组织标定测试：T3 基础仅将前侧松弛阈值由2.15对齐既有膝终端起点2.10，弹性/耗能同值；依据87全膝角势曲线的倒立峰和稳定根，不改变硬范围、刚度、力上限或收势门。root唯一运行，完整回归前不集成。
- support_trace 独占 `logs/experience123-shield-cache/S2/` 与 `test_experience123_shield_transform.gd`／UID：先验证固定盾背与内面平移/调制保留原逐像素输出，持续后坐力不得量化；差异不放宽容差。通过预检后才考虑实际对局适配。
- contact_review 独占 `game/tests/audit_counter123.py`，仅汇总七个指定C0批次及单个固定E1审计，核对50种子／100角色、同源和绝对侧统计。root维护 `game/tests/audit_experience123.py` 与只读回执索引，失败记录不覆写为通过。

- contact_review 独占新 `game/tests/test_experience123_counter.gd`／UID 与 FAIRNESS_ANALYSIS 增补：原 E1 协议不变，补正式 C0 的 50 个唯一物理配置／100 个角色记录，按最多 8 个种子串行分批，只增加来源核验和绝对侧统计。root 唯一运行。
- physics_review 独占新 `logs/experience123-tissue/T3/` 与配套局部几何测试（若证据成立才创建）：T2 基础检查实际保留的硬胸、硬骨盆互穿；不得将两者之间的软腹混合区刚化，不添加远侧二维投影碰撞，不以姿势目标或定时冻结代替接触。

- 用户要求继续修复五种异常落姿，再解决公平性与帧率；不能强制定格或降低画质/动作质量。仅后台隔离 QA，保留全部资源保护，不接管屏幕。
- 接手基线：`codex/v0.5`、`ea34effbeecbf7f374243df7906bbfa84508df2e`；正式源码含 Y 四行地面接点刷新。U/V/X 未合入。保留两份 V051 审查及 rules_v045_results.json 的既有他人差异，不覆盖未跟踪历史证据。
- root 负责引擎串行运行、共享交接与集成，认领 `game/scripts/visual/rider_body114.gd`、`game/scripts/core/mounted_body115.gd`、`game/scripts/core/joust_match.gd`、新 `game/tests/test_experience123_*` 及 UID、新 `docs/development/logs/experience123-*`/`phys115-experience123-*`、`HANDOFF.md`、`docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md`、本轮交接与 `EXPERIENCE123_REVIEW.md`。先诊断再修改，不应用已失败候选整文件。
- physics_review 仅独占新 `docs/development/EXPERIENCE123_FALL_ANALYSIS.md`，诊断五例实际支撑/被动组织；contact_review 仅独占新 `EXPERIENCE123_FAIRNESS_ANALYSIS.md`；support_trace 仅独占新 `EXPERIENCE123_PERF_ANALYSIS.md`。三者只读生产，不运行引擎/操作 Git；候选实施另行分配。
- 验收保留原完整 128 姿势、同身体连续移交、骨长/支撑/四秒收势门槛；再验实际 GPU 运动、有限枪盾、同装换边对照和真实帧时间。不以静态截图或局部断言代替全部完成；不改旧 c8 包或入口。
- support_trace 追加独占新 `game/tests/test_experience123_profile.gd`／UID 与 `docs/development/logs/experience123-profile/`：制作可反剥离成正式 Y 的有界分组计时观察器，原/计时全状态对照；仍由 root 串行受保护运行，不改生产。
- physics_review 追加独占新 `docs/development/logs/experience123-mass/`，先用数学夹具验证胸/胯拆分的重心、惯量、速度场与视觉注册，不应用生产修改；如需新的测试入口，限定 `game/tests/test_experience123_mass.gd`／UID。root继续候选五例与完整128受保护运行。`game/tests/build_candidate123.py`由root独占，所有新候选冻结后不再修改。
- contact_review 追加独占新 `game/tests/test_experience123_aim_limits.gd`／UID 与 `docs/development/logs/experience123-fairness/C0/`，为真实控制入口的跑道瞄准限幅制作独立红绿候选；保持原有限缓动与共同规则。root运行，生产 `joust_match.gd` 仍仅root集成。
- support_trace 另独占新 `game/tests/test_experience123_passive_rates.gd`／UID、`logs/experience123-rate-probe/`，检查被动速度投影的实际动能、动量与不改位置，root统一执行。
- physics_review 追加独占 `game/tests/test_experience123_mass_fuzz.gd`／UID：只在原完整128协议上选择已核验的质量修复 Fallen 工厂，保留同身体/骨长/支撑/四秒门；质量目录内可复制 Body/Rig/Mounted/Match/Fallen 做相同重心注册。此候选仅基于 B0/X，不混 A2/A3，不修改生产文件。
- support_trace 追加独占 `game/tests/test_experience123_perf.gd`／UID 与 `logs/experience123-perf-candidates/`：基于实际触地两靴接触耗时制作纯计算优化；保持全部采样、次序、精度与迭代，原/新同进程交替精确对照，稳定收益不足3%不集成。root只运行。
- root新增独占 `game/tests/build_mass_combo123.py`，按已冻结差异组合质量注册与被动限速修正，旧候选不覆盖；physics_review独占新 `test_experience123_combo_fuzz.gd`／UID扩展工厂验证，原128协议继续严格比对。
- contact_review追加独占 `test_experience123_aim_integrated.gd`／UID与新的独立集成证据目录，保持C0旧清单不变；root已只集成C0最小输入限幅补丁。physics_review继续只读诊断49/53约束平衡；support_trace独占新P2等值碰撞计算候选，生产仍只由root修改。
- 根据实际穿入胸轮廓与力矩平衡证据，physics_review独占新`logs/experience123-tissue/T1/`及`test_experience123_tissue.gd`／UID：以MR2为基，仅替换近腿胸腹角度代理为实际轮廓有限接触，先几何/动量专项再原矩阵；保留远腿排除、原门槛和旧失败。contact_review独占新`test_experience123_guide.gd`／UID，修测试鼠标在特写时指向HUD的问题，原教学要求不变。root仍唯一串行运行引擎。
- root独占新`game/tests/build_tissue_with_rates123.py`与`logs/experience123-tissue/T2/`：从冻结T1精确撤去未获整体接受的A2限速变更，仅留质量注册和真实胸腹接触，避免为了保留诊断改动继续堆参数。support_trace独占新`logs/experience123-shield-cache/S1/`、`test_experience123_shield_cache.gd`／UID，探索保持原图元/层次/材质的盾面命令缓存；仍不改生产。新实际渲染计时入口`test_experience123_render_profile.gd`／UID亦由support_trace维护。

## EXPERIENCE-122：体验闭环、攻防反制与完整成长（2026-12-02，进行中）

- 2026-12-03本轮后台复验交付：QA提交892d191、正式Y四行修复80d115e，128组及生产GPU八例通过，旧c8/入口不变。U/V/X骑姿与落马组合未采用，整个阶段未完成。本轮引擎全部退出，生产和QA实现已释放；root及support_trace仅完成明确交付文档/索引，文档提交后本轮共享记录占用同时释放。以下此前认领为过程记录，不构成下一轮文件锁；新任务须重新核对最新工作区并认领。

- 恢复验证续审：support_trace独占新`docs/development/EXPERIENCE122_RESUME_QA_REVIEW.md`，审计U原128与五例隔离GPU的真实结果恒等、图像数量及新QA依赖；只读运行证据，不执行引擎。physics_review仅在已认领U_INTEGRATION_REVIEW追加V范围与清单陈旧文字；root唯一运行V消融回归，生产仍不变。
- contact_review追加独占`logs/experience122-mirror-candidates/W/`及`game/tests/test_experience122_abdominal_contact.gd`／UID，先查明腹部接触仅近腿的历史理由；只有遗漏证据成立时制作U基础的最小远腿接触候选和0/1/2腿真实内力夹具。不调整力、角限或落马验收门，不运行引擎，root统一执行。
- 上述远腿候选未创建即撤销：PHYS116历史证据明确远腿为不同深度，不能补投影碰撞。physics_review转而独占`logs/experience122-fall-observer/W/`与`test_experience122_fall_force.gd`／UID，只加有界只读落地分项观测，剥除钩子须精确还原U。先复现53并核对原U完整case恒等，再读受力；root统一保护执行。
- root追加小型`docs/development/EXPERIENCE122_RESUME_CHECKPOINT.json`，按明确运行清单记录实际报告散列、结果、资源峰值和候选身份；不扫描混入旧版本或压缩失败。只读原始报告，不复制大图像/全轨迹进 Git。
- 上述RESUME_CHECKPOINT的初版整理转交support_trace独占，范围至已实际完成guard-u1；W/X保持待执行。释放后root仅追加后续真实证据，不预填通过。
- contact_review独占`logs/experience122-mirror-candidates/X/`及`test_experience122_floor_friction.gd`／UID：U基础仅修躯干/骨盆地面法向后仍用旧接点做摩擦的顺序错误，原接触范围、摩擦系数、法向预算和点序不改。以实际函数局部红绿及最终整体回归验证；不因局部错误成立就宣称53根因或合入。
- root独占`logs/experience122-mirror-candidates/Y/`：同一个已证地面摩擦修复单独施加到正式E基础，排除U新骑姿带来的落马初态变化。仅原四行接点刷新及诊断工厂路径；用现有完整身体128驱动检验，不增加新的参数或放宽门槛。
- root重新明确占用`game/scripts/visual/rider_body114.gd`，仅在Y完整回归通过后原地合入上述四行，并在实际生产路径复验；其余生产文件不在本轮新修改范围。未通过时不应用。
- Y完整128通过后，root按原地四行集成，正式Body与Y逐字节相同。contact_review独占已释放的RESUME_QA_REVIEW补独立生产diff／实际GPU八例审查；support_trace独占索引追加W/X/Y和集成证据，待root通知共享文档冻结后更新引用。引擎仍仅root执行。

- 2026-12-03恢复后台验证：用户明确允许恢复。基线`2d1d460124adb13d39caa8b2edf8ffbdc0d11d47`，生产仍为E/2ff0178；三份他人差异保持。root重新认领共享交接文档和唯一串行引擎执行；新增`game/tests/test_experience122_support_trace.gd`及UID由support_trace代理独占，补齐E/L初始化至首次接触的支撑、目标、疲劳记录，不改变控制和生产；physics_review代理只读审查身体支撑。生产文件暂不改动，诊断明确后再登记。全部后台／隔离QA，内存与其他保护开启，不接管屏幕。
- 静态发现髋关节目标使用世界向下轴、鞍座却要求倾斜骨盆，非零lean下参考系差`lean*.14`。physics_review追加独占新`logs/experience122-mirror-candidates/N/{mounted_N.gd,match_N.gd,manifest.json}`和`game/tests/test_experience122_hip_target.gd`／UID，仅验证这一目标参考差，候选基于L且不改任何力或保护限额；生产仍只读。root统一运行E/L/N，未复验不合入。
- support_trace独占小型离线回执`docs/development/logs/experience122-support-stream-audit.json`：逐行检查E3/L2轨迹散列、计数和旧模拟结果恒等，不运行引擎、不将完整JSONL载入内存。root独占新`docs/development/EXPERIENCE122_SUPPORT_REVIEW.md`记录实际失败与后续结果。
- N32目标检查通过但自然骑姿峰值恶化，不合入。physics_review独占新`logs/experience122-force-observer/O/`内body/mounted/model_E/model_L/manifest观察副本与`game/tests/test_experience122_force_trace.gd`／UID，只在6.90–7.60秒采集每次约束分段、鞍面修正和有限brace/muscle记录。必须核对完整自然事件与E/L等值；不改变力度或生产。root统一串行执行。
- root独占V独立消融副本：从U只撤除此前单独未获放行的N髋目标参考改动，保留L枪线与U躯干传感；用于区分新落马回归是否来自不必要捆绑，不改力量/阻尼/收势标准。U128失败完整保留。
- physics_review只读生产集成复核，独占docs/development/EXPERIENCE122_U_INTEGRATION_REVIEW.md；contact_review独立只读复核新lane_body链与原几何门，root不改其审查文档。
- root新增test_experience122_lane_body.gd/UID：原L-only实现路径断言阻止已登记的whole-body候选；改为清单+实际factory解析出的唯一Mounted/Body路径严格相等，原60几何/有限速度门不变。lane-u1/u2保留为身份断言失败（几何60对相等），不是通过；首次直接改原夹具触发u3来源SHA保护，已逐字节还原原夹具，仅在新入口扩展chain检查。
- root认领.gitattributes追加本轮已实测QA脚本精确字节保留，保存运行来源散列可复核；只提交明确QA文件，不暂存他人差异或大轨迹。
- R前倾举盾1项失败、参考骑手最坏误差31.91°，T自然最坏33.60°，均未放行。physics_review独占U副本/清单与test_experience122_torso_sensing.gd/UID：N基础仅补躯干世界倾角传感至有限内部脊柱目标，不混PD或S、不施加外部空中力；先共同转动红绿和自然验证。
- root独占新logs/experience122-mirror-candidates/T/：R有限关节控制与S接触点刷新两项组合，只有原自然矩阵/举盾/原落马收势及画面均通过才考虑合入；不放宽门槛。
- contact_review追加独占test_experience122_physical_fuzz.gd/UID，仅原128协议替换whole Model工厂并核对函数源码变换，不改变随机/受击/收势/断言；原fuzz文件不动。
- support_trace独占新game/tests/summarize_experience122_support.py及小型汇总回执；root独占新test_experience122_capture_candidate.gd/UID，复用实际自然capture时序用于不带force观察的候选画面，不额外积分或摆拍。
- contact_review独占新logs/experience122-mirror-candidates/S/及test_experience122_support_friction.gd/UID，仅法向后刷新切向摩擦使用的真实点/力臂；以L为基，不混Q/R、不改μ、接触资格/上限。root执行独立自然矩阵后决定。
- physics_review独占新logs/experience122-mirror-candidates/R/及必要test_experience122_joint_pd.gd/UID，评估共同当前角速率控制；仅Q基础的骑乘主动关节，保留互易反力、原上限与全部离鞍路径。局部检查不替代自然通过。
- root追加独立logs/experience122-mirror-candidates/Q/：仅组合N已证髋参考修正与P有限脊柱速率响应，不调力量；P单独4组对照有改善也有恶化，尚不采用。contact_review独立只读复核接触机制。
- 受力证据与8行等价审计已通过；root仅认领新logs/experience122-mirror-candidates/P/独立脊柱控制候选与必要专项驱动，先对现有有限肌肉增加当前相对角速率响应，不改接触资格、力量上限或生产。physics_review独占新test_experience122_spine_pd.gd/UID，以实际body核验零速等响应、当前相对速率阻尼、互易反作用、上限和离鞍旧路径；root串行运行。support_trace审计回执释放。
- root接回已释放的capture/render测试与UID，仅修Godot4序列化签名并执行后台画面复验；不改变捕获身体。
- 观察窗口追加2.70–3.10秒以捕捉首次接触分歧；总计1.1秒。support_trace仅新增`game/tests/test_experience122_capture_support.gd`／UID和`test_experience122_render_support.gd`／UID：有限采样实际fighter快照，另在隔离GPU以原渲染器读取，不改父驱动或生产。用于检查受力姿势，不能冒充连续动画或真人试玩。

- 静态阶段交出：QA保存点`7bd5a7f66ddeb8cec8cb9779f81479d84029ebfd`，生产仍为E。下列认领在交接文档提交后全部释放，不表示任务完成。下一次先接手实际HEAD，取得恢复动态验证的指示后再认领L自然姿态诊断；尚未完成的门槛见ACCEPTANCE。无前台操作，保护不变。

- 2026-12-03静态检查点：用户限制为仅静态审查；不启动引擎、GPU或编码器。此前子任务均已交回，root本轮仅占用下列交付文件：`.gitattributes`、`HANDOFF.md`、`docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md`、`docs/collaboration/handoffs/2026-12-03-EXPERIENCE-122-Codex.md`及本轮`EXPERIENCE122_*`审查／索引。已暂存QA工具和三个冻结协议按明确清单提交，不纳入L/M候选或三份他人差异。独立review agent只读复核，不能运行或修改文件。以下分工为本轮历史记录，不表示子任务仍占用文件。
- 静态交付复核补充：`test_experience122_counter_guard.gd`依赖本地未跟踪的`test_counterplay_trace122.gd`。root将父脚本与UID一并审查纳入QA提交，保持实际使用过的字节，不改记录器逻辑。默认测试不能因漏交父脚本在另一台机器解析失败；候选清单仍单列为本地前提。

- 2026-12-03当前分工：root接回E镜像的五个生产文件（rider_rig115、mounted_body115、head_fit、rider_view、fallen_rider）并唯一执行引擎；combat独占新game/tests/prepare_experience122_formal.py，准备独立e1计划，不改旧1000行证据；learning独占EXPERIENCE122_GROWTH_REVIEW.md整理最终新档复跑。其他历史分工已完成的文件由root保管，未获新分配不得更改冻结驱动。
- 本轮证据工具分工追加：combat独占summarize_experience122_throttle.py、summarize_experience122_counterplay.py，仅兼容明确的冻结计划并保留旧审计；media_review独占prepare_experience122_media.py、summarize_experience122_motion.py、summarize_experience122_longqa.py及EXPERIENCE122_MEDIA_REVIEW.md。新录像十段、新四档各1800秒记录由root统一运行，工具不修改生产、旧证据或保护限额。
- e1首16行仍显示高盾先受力风险；combat独占新test_experience122_brace_guard.gd、test_experience122_counter_guard.gd及UID、日志候选H/match_H.gd与manifest.json。前者只增加原门槛下共同前倾.66；H只试验高盾随实际缓动guard收向面前，不改中低盾、力或伤害。root先跑生产对照再跑候选，未验证前不合入，正式e1协议和驱动冻结。

- 后续独占分工：growth负责新core/campaign_honors122.gd及UID、main.gd仅章节荣誉UI、新test_experience122_honors.gd及UID；从现有通关记录推导，不改经济/解锁/存档结构。learning完成并释放课程文件，仅独占新test_experience122_video.gd及UID并只读复核长测保护器。growth已完成新test_experience122_audio.gd及UID。combat仅修改日志副本和test_experience122_boot_solver.gd及UID，不并行修改生产身体；root继续唯一执行引擎与共享文档。
- GPU对照后root追加game/scripts/visual/lance_art.gd，仅复用已计算的枪杆轮廓绘制上下描边；lance66/70逐像素相同，70的116测量帧绘制提交CPU约减7.88%，不是整局FPS收益。其余候选须单独验收，不能将拒绝的日志副本覆盖生产代码。
- 交叉审查追加：growth独占game/tests/test_experience122_broken_fatigue.gd及UID，复现断柄补偿分母和原枪长输入不一致；root在红测后仅修joust_match.gd共同输入参考。combat独占新game/tests/test_counterplay122.gd及UID，显式交叉目标/盾位、共同有限前倾、同装同延迟配对；原strategy122口径不动。当前自然旅程73保留为修复前中间证据，不得冒充补偿修复后的最终成长链。

- 负责人：Codex。基线codex/v0.5 / 692dbfbc58e8d4eab0ccbb825563411ba848261b，游戏c8。三份既有他人差异与旧未跟踪证据保留。
- 授权范围：MARKET121第06节优先问题、第07节可执行的技术验收，以及第08节1体验段、2攻防反制、3完整成长审查。暂不推进第08节4 Windows发布候选及5 iOS，不以自动测试声称已完成人类受试者验收。
- 运行负责人唯一为root：所有Godot经Start-MemoryBound，隔离GPU与QA档，一次一个引擎，保护设置不变，不接管桌面。
- 当前root文件占用：docs/development/EXPERIENCE122_*；docs/requirements/EXPERIENCE122_*；docs/collaboration/handoffs/2026-12-02-EXPERIENCE-122-Codex.md；HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md；新game/tests/test_experience122_*、game/tests/profile_experience122_*。生产文件待诊断后追加具体认领。
- 独立只读审查：experience122_learning审查学习流程；experience122_combat审查接触反馈与策略；experience122_growth审查成长与旧测试。不运行引擎、不修改Git或共享文件；实施前由root分配文件。
- 诊断后实施认领：learning唯一负责game/scripts/core/practice_guide.gd、game/scripts/core/game_state.gd、game/scripts/main.gd的课程修订/入口、game/tests/test_learning122.gd及UID、game/tests/test_feel120_rules.gd对应过时断言；不改battle。combat唯一负责game/scripts/visual/rider_view.gd实际盾心/缘标记、game/tests/test_contact122.gd及UID；不改核心枪线或身体求解。growth唯一负责game/tests/test_journey110.gd可覆盖钩子、新test_journey122.gd及UID、docs/development/EXPERIENCE122_GROWTH_REVIEW.md。三位实施期间不运行引擎、不提交；root统一验收。
- root生产范围：game/scripts/core/joust_match.gd、game/scripts/core/mounted_body115.gd、game/scripts/battle.gd（接触恢复与集成），以及game/tests/test_experience122_*、profile_experience122_*；性能修改在实际剖析后另列具体文件。未分配文件不得并行改写。
- combat补充独占game/scripts/visual/fallen_rider.gd，仅处理实际接触标记在离鞍时的连续传递与局部坐标；root暂不编辑此文件。
- combat完成标记实施后独占新增game/tests/test_strategy122.gd及UID，制作可分批的50种子配对策略筛查（同装、延迟、双方位置和步相交换）；仍由root唯一执行。
- learning补充独占game/tests/test_guide087.gd，仅把真实课程驱动验收扩展到support_verified与guided_combat_v122落盘、保留暂停/重开/鼠标路径，仍由root运行。
- 性能剖析后growth独占game/scripts/visual/rider_body114.gd，仅优化靴筒提前分流和骨端重复读取；新增game/tests/test_experience122_solver.gd及UID，严格逐步比较冻结参考，不减采样/迭代。learning独占docs/development/EXPERIENCE122_PLAYER_OBSERVATION.md，制作未填写的真人观察材料；其余生产文件改为只读复核。
- learning追加独占game/tests/test_experience122_contact_play.gd及UID，实际对局未断枪的接触后关键帧验证。combat继续独占标记文件，修复身体标记透盾的绘制层序，并扩展test_contact122；strategy122增加显式固定盾位及接触后保持姿态对照。root统一串行运行。
- 断枪后输入比例诊断：root追加game/scripts/core/opponent_ai.gd；共同高度转角由joust_match提供，battle和AI同时使用装备原枪长作输入比例，实体残枪仍保持66。learning独占新game/tests/test_experience122_broken_aim.gd及UID做不跳角/实体长度/玩家与AI接入回归；combat仅同步strategy122调用同一生产转换。
- 成长文案复核：main.gd课程入口实施完成后释放给root；root仅另修军械库把防护属性误写为减伤百分比的文案。combat新增test_experience122_guard.gd及UID，先复现从低盾初始化时的远盾绑带限位，不在复现前改变生产范围。
- guard32已复现低盾初始化的远侧高盾误差1.190rad，中盾初始化仅0.008rad。combat独占game/scripts/core/rider_rig115.gd与game/scripts/visual/rider_body114.gd及guard122夹具，最小修复盾带解剖参考零位；不得扩大角限、锁世界角或改力/伤害。旧捕获缺字段默认零，root统一复验。growth此前body微优化已完成并释放。
- learning独占game/tests/test_experience122_ui.gd与UID，检查真实军械库详情与旧教程完成档的两个复训入口；production只读复核。growth独占EXPERIENCE122_GROWTH_REVIEW.md更新成长审查，不运行引擎。
- root收回practice_guide.gd课程编号文案，修旧档三项补练仍显示6/8及battle完成提示误称八项；不改步骤与完成条件。
- 长跑验收：root认领Start-MemoryBound.ps1、game/tests/run_phys115.ps1及test_play087.gd，仅增加显式隔离QA长跑开关（最长35分钟、默认仍10分钟），用于第07节30分钟同进程记录；内存/CPU/余量/单实例及其他限制不改。普通执行不得使用扩展时限。
- 长QA审查发现全参数串标记可能误匹配，实施临时转交growth独占上述三个文件：用真实Windows参数分区及唯一引擎script核对，长跑要求明确1800s报告与回执，普通契约保持；root不并行改写。
- growth长QA实现完成释放；另独占新logs/experience122-damping-reference与-candidate、test_experience122_damping.gd/UID及test_experience122_solver.gd，为两次阻尼复用不变几何的逐tick等价候选，生产body不改。combat仅在logs/experience122-guard-candidates和guard122夹具诊断鞍座PD，不与生产文件并行改写。
- root接回生产rider_body114.gd：46/47确认隐式鞍座有限PD通过原失败和完整12组后局部集成。49/50/51确认阻尼几何复用22组逐tick等价，但CPU收益不足1%，暂不合入该额外复杂性。仍需新生产128组落马/画面/策略复验；84收势尾段继续诊断，不放宽4秒门。
- learning接回practice_guide.gd及battle.gd仅课程提示/教练状态文案与test_learning122.gd相关断言：第7步要求实际胸腹实击，不让盾击绕过；切入防守课需等自然新轮时写清，不能将acted清零伪造同轮第二击。其余battle改动冻结。
- 验收：保留c8基线，逐项复现→修复→后台画面/规则复验；完整成长必须在新源码上重新跑，旧80关成绩不代替；记录正常速度动作、声效触发与材质差异、轻重甲长帧及资源趋势；真人手感/听音/8至12人无提示观察保留为真实待验收项。

EXPERIENCE-122补充认领：growth只负责新game/tests/summarize_experience122_journey.py，离线严格核对本轮段落的源码指纹、真实1–80关链与存档连续，不启动引擎。生产文件由root冻结；新成长以journey79及experience122-journey-frozen/qa_journey为起点，旧73不能混入最终链。

续审：learning独占battle.gd教学HUD末端及test_learning122/新test_experience122_lesson_hud.gd（含UID），修详细HUD/关闭瞄准提示后课程文字被隐藏，普通战斗不加文字。combat独占新test_counterplay_trace122.gd及UID，纯观察近身枪盾120Hz时序，不改数值/生产；大盾合法覆盖头胸不直接判成bug。root统一保护运行。79已自然完成1–10/12场，教学修复后最终成长另起冻结新档，仍不混版。

lessonhud81完成后battle归还root并冻结。learning仅独占logs/experience122-tissue-candidates及test_experience122_solver的候选CLI适配，复用腿部组织约束内部无写入间隔的几何；必须逐tick完全等价且稳定CPU收益≥3%才考虑生产，不再扩展低收益微优化。combat待trace83执行后改counterplay测试的头/腹与轻重盾协议，旧默认兼容，生产不改。82新档成长已启动。

root追加game/tests/run_experience122_video.ps1：单段保护录制、无损/预览编码及帧时序和像素核对；只有核对通过才按已解析绝对清单删除本段临时BMP，不覆盖/清理旧证据。growth独占summarize_experience122_counterplay.py，严格核对修订协议600条完整矩阵和配对统计；learning新增test_experience122_tissue_solver.gd/UID为固定候选精确比较，生产不改。

反制续审：84/86/87未发现已接触却漏判或低瞄准限幅错误，但新盾击会让原有限腕部补偿暂停160ms，覆盖两次接触间约67–75ms。combat仅独占game/tests/test_counterplay_wrist122.gd/UID及logs/experience122-wrist-candidates/{mounted_wrist_active122.gd,match_wrist_active122.gd}做候选对照：保留原补偿范围/速度、枪轴6rad/s、真实力/骨架和收枪等待，只评估清醒未离鞍时是否应持续有限稳枪。未经实际效果和回归不集成，不把实验混入正式矩阵。生产仍a0ecda3；82→85→88已同档自然完成1–30，候选若影响规则会另注明链的适用版本。

## MARKET-121：产品阶段与 Apple 游戏市场对标（2026-12-02，交出，占用已释放）

- 负责人：Codex；基线：codex/v0.5，f2cba65b83b12712b51cab837ffbe22633115ec5；当前游戏包 v0.5.0-c8。
- 范围：只读当前实现与既有验证、检索公开市场资料、编写带来源的中文评估报告；不修改游戏代码、不启动游戏、不接管屏幕。
- 文件占用：docs/research/MARKET121_*；output/pdf/Lance_Market_Review_2026-12-02.pdf；docs/collaboration/handoffs/2026-12-02-MARKET-121-Codex.md；HANDOFF.md；docs/collaboration/{TASK_BOARD,WORK_LOG,PROJECT_STATE}.md。报告生成中间文件在 tmp/pdfs/market121/。
- 完成标准：明确榜单口径、数据日期和证据局限；区分现有功能、既有复验与真人体验缺口；提出可验收的优先级；PDF逐页检查；只提交本轮文档并核对远程。
- 已有三份他人已跟踪差异及旧未跟踪证据保留，不纳入本轮提交。
- 完成：11页PDF、可编辑正文、两份CSV及来源/审查记录；两项独立只读审查、PDF逐页检查和数据链接检查通过。游戏仍为c8，本轮没有运行游戏或修改其实现。报告建议待后续认领执行，不计作已解决的游戏缺陷。
- 文档封装补充范围：output/pdf/.gitattributes。PDF使用ASCII编码流，被现有text=auto误认成文本；为报告目录设置PDF二进制属性，防止换行转换和无意义的文本差异检查。随本轮交出释放。

## FEEL-120：自由对战命中、公平性与学习反馈（交出，占用已释放）

本轮于2026-12-02 03:21:33 UTC完成至少一小时发布QA并释放全部文件占用。下列认领为历史记录；实际验收、限制、源码和包散列见本轮交接及FEEL120_EVIDENCE。正式存档与三份他人差异保留。

02:53 UTC QA补充：test_feel120_review.gd示例选择同步真实下拉框，避免截图标题仍停留在最后一轮而内容显示指定接触。只修测试驱动，不改发布包规则。

02:43 UTC最终封装补充：launcher/RELEASE-NOTES-v0.5.0-c8.txt。c7为首轮验证包，QA查出复盘长句断行后只精简展示文案；最终独立导出c8，保留c7。

02:26 UTC QA补充认领：game/tests/test_play087.gd。连续对局驱动增加独立--free-tier及报告字段，避免旧--difficulty被误读为新的自由四档；不改游戏运行代码。

补充测试记录范围：game/tests/test_games114.gd，仅允许派生测试提供真实输入方式说明，避免新鼠标事件驱动沿用旧autoplay报告说明。

01:15 UTC补充诊断范围：game/scripts/visual/rider_body114.gd；mouse57实际对局暴露头击落马后近腿悬空，先在日志内显式求解器副本诊断，复验原收势门，不强制摆姿或放宽断言。生产修改前保存原基线。

交付文案补充认领：launcher/PLAYER-GUIDE.txt、launcher/RELEASE-NOTES-v0.5.0-c7.txt；保持既有包不覆盖。

验收补充认领：game/tests/test_guide087.gd（实际教程已从7项扩为8项，保留原真实输入/暂停/重开检查并增加实击）；新test_feel120_support.gd、test_feel120_input.gd。不沿用旧“鼠标不动则角度绝对不动”作为新控制契约；新契约为鼠标选定世界高度、镜头不改变目标，持枪仍有限速。当前仅诊断盾击脉冲宽度，尚未修改mounted_body115力学参数。

后续mounted_body115只新增有限手腕持枪补偿，不改冲量、脉冲宽度、鞍座或离鞍阈值；战斗判定与近满血离鞍仍按共同物理。game/scripts/ui/help_pages.gd补充实际判定及复盘入口说明；交付时Play-Latest.cmd和Play-Physics-Preview.cmd一起指向独立验收包，旧包保留。

具体文件补充认领：game/scripts/core/free_duel120.gd、practice_guide.gd、contact_feedback.gd；game/scripts/ui/combat_report.gd、combat_status098.gd、contact_review120.gd；game/scripts/visual/combat_cues.gd及新文件UID。教程沿用既有引导；复盘只读实际接触记录。free_duel120隔离自由对战档位，保留关卡AI三列与旧存档difficulty字段。

投影修复补充：game/scripts/visual/rider_view.gd、fallen_rider.gd、impact_fx.gd，仅使同一枪尖投影、扫掠、断枪和离手显示保持一致；game/tests/test_feel120_geometry.gd与后续projection诊断。geometry10同装无盾且同瞄头时，近侧两档均未出有效枪，远侧先中；此前力轴已去跑道深度，横向射程尚未去除。

Codex于2026-12-01 23:20:54 UTC接手，基线codex/v0.5 / 63a1c248fe735aa9e3f91b73314946938e975332。三小时诊断开发，随后一小时专项测试修复；中断不计工作。保留V051两份审查、rules_v045_results.json及既有未跟踪材料。当前仅根代理实施；子代理审查被自动审批拒绝，不重试。

| 负责人 | 当前文件占用 |
| --- | --- |
| Codex | game/scripts/core/joust_match.gd、opponent_ai.gd、game_state.gd、mounted_body115.gd；game/scripts/main.gd、battle.gd；game/scripts/ui/内与命中说明及教程相关文件（修改前补确切文件）；game/tests/test_feel120*.gd及UID；docs/development/FEEL120_*；HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/TASK_BOARD.md、WORK_LOG.md、PROJECT_STATE.md及本轮handoff；交付时game/project.godot、export_presets.cfg、Play-Latest.cmd、Play-Physics-Preview.cmd |

先比较当前c6与用户刚恢复的v0.4.60-c5：自然扫掠中为何擦过、近满血落马触发、AI与玩家装备损坏是否对称。以真实接触事件解释失败；自由对战提供可学习的难度，保留有限枪盾运动和双方公共物理规则，不暗保玩家获胜。新增教程／复盘须能说明实际命中、盾挡、擦边、伤情与失去支撑的区别。完成源代码和独立Windows包保护复验，更新交接、提交推送并核对远程SHA。用户允许必要接管但默认隔离后台；不关闭既有资源保护，不碰正式档。

## PHYS-117：冲量、地面接触与马匹疲劳平衡（2026-12-01交出，占用已释放）

实际工作累计8小时31秒，c6预览已导出复验；运行源码c4c5f61、诊断5ba9589、验包c967d87已推送。全程后台保护；稳定60和策略收益见R1/R2，不能视为商业验收。全部本轮文件占用于2026-12-01 22:08 UTC释放，以下认领文字为历史范围。

基线：codex/v0.5，88c5aa7fa97c812c8770c4c0dc31bb3f1f7d7bc9；c4运行源码a2fb816。用户新增8小时优化窗口，2026-11-26 01:51–09:51 UTC；执行中断另记，不把空档算连续工作。保留V051两份审查、rules_v045_results.json及原未跟踪材料，不reset/stash/pull。

| 负责人 | 本轮文件范围（已释放） |
| --- | --- |
| Codex | game/scripts/visual/rider_body114.gd、fallen_rider.gd；game/scripts/core/mounted_body115.gd、joust_match.gd、horse_condition.gd、catalogue.gd；game/scripts/visual/horse_gait.gd；必要的game/scripts/battle.gd及既有ui装备说明（先补登记具体文件再修改）；game/data/equipment_expansion.json；game/tests/test_impact117.gd、test_ground117.gd、test_horse117.gd、test_live117.gd及相应UID、test_parse065.gd；docs/development/PHYS117_*、本阶段handoff；DESIGN_DECISIONS、HANDOFF、TASK_BOARD、WORK_LOG、PROJECT_STATE；交付时project.godot、export_presets.cfg和Play-Physics-Preview.cmd |

完成标准：相同姿势下不同真实冲速/命中部位产生可解释的平移与转动，离鞍连续；地面接触有有限摩擦和翻滚耗能，不能凭时间定格或凭空加向上速度。疲劳适度缓和，十种马的速度、稳定性、耐力有可见取舍，装备进阶不产生全能马；轻重负载、持续/分段催马、双方同规则验证。保留画质/动作/120Hz及全部内存保护，后台隔离QA和实际包验证。保持原六收势修复，发现回归继续修。最后独立导出、交接、推送并核对SHA。

PHYS-117补充认领：game/scripts/main.gd与game/scripts/ui/equipment_comparison.gd，仅用于坐骑三项特性和实际负载下耐力比较，沿用现有详情/比较布局；不增加战斗HUD数字。game/tests/test_mirror117.gd及UID用于调查左右物理支撑差异。

12月1日恢复后补充：game/tests/run_phys115.ps1接入保护器已有256MiB轻量诊断档；只用于已知峰值低于其224MiB预警线的无画面规则/几何检查，不改保护器或降低系统余量，不冒充完整游戏及GPU验收。

诊断工具补充认领：game/tests/test_solver_pair115.gd。ground10零速度也出现大位移，初步指向诊断副本共享PackedArray污染源样本；先直接复现隔离错误，再修工具，不将其误判为游戏摩擦错误。

持盾复验补充认领：game/tests/test_guard115.gd，仅增加显式旧求解器对照和几何诊断字段，不改原角度/连续性门槛。用于区分原有远侧低挡偏转与肘部候选回归。

坐骑画面验证补充：game/tests/test_horse_ui117.gd，在隔离QA档打开实际军械库、遍历十马并记录卡片/详情，不修改正式收藏，不宣称真实鼠标操作。

PHYS-117补充：game/tests/test_dissipation117.gd及UID，检查后弯与髋末端局部耗能的动量/能量；test_horse117.gd增加小批量切片，保持原接近和连续性检查，避免长矩阵超时。

PHYS-117补充诊断认领：game/tests/test_physical_fuzz115.gd，仅补盾/脚踝/逐帧静止测量数据，不改64例输入或验收门。用于定位52号真实身体新回归。

PHYS-117候选复验补充认领：game/tests/test_fall_fuzz105.gd，增加显式--solver副本参数，原128输入、1024MiB保护要求及四秒/支撑门不变；避免为测试候选反复覆盖生产文件。

PHYS-117缓存复验补充认领：game/tests/test_cache117.gd及UID，验证接地缓存建立后盾牌破碎会更新轮廓、惯量和接触响应，防止优化保留完整盾的假碰撞。

PHYS-117续查补充：game/scripts/battle.gd 的疲劳趋势显示跟随实际催马耗力；game/tests/test_horse117.gd 增加有界耗力检查。继续对现有足部接触热点做等轨迹优化，不删采样或降低频率。

PHYS-117遮挡时钟复查：game/scripts/battle.gd 的落马遮挡淡出目前在物理与绘制回调重复积分，且读取缩放后的绘制时间；新增game/tests/test_occlusion117.gd记录基线，再固定为一次真实绘制时间推进。只调透明度时钟，不改人物可见性、层级或物理位置。

PHYS-117落地轮廓复查：game/tests/test_replay_body115.gd 增加可选轮廓叠加，核对真实第21例的盾面、胸甲下摆与地面接触，先区分具体部件，不依据截图猜测穿模来源。

轮廓确认后补充认领：game/scripts/visual/rider_view.gd、fallen_rider.gd、game/tests/test_cloth117.gd及UID。只处理落马衣摆接地变形，不改人体位置、材质或骨骼求解。另认领game/tests/test_cinema099.gd：原夹具禁用了实际Battle物理回调，却未推进终局骑乘身体，造成无落马及空数组访问；恢复与实际终局相同的推进路径，保留镜头/暂停/时间门。

复现资料补充：game/tests/fixtures/phys117/ 保存四个实际落姿及相对路径清单（约120KB），供另一工作区独立复现衣摆穿地；完整37姿态仍在本地日志及PHYS117_CLOTH_AUDIT.json。Battle镜头同时修复双落马时当前倍率超出新包络的短暂裁切。

内存续查认领：game/tests/test_hidden117.gd及UID、必要时game/scripts/core/window_activity.gd。311混合生命周期检查虽通过，但暂停对局最小化约75秒内私有内存持续上升，恢复后下降；先对照引擎静态内存、渲染资源与视口停用，不将其直接断言为历史40GB根因。不改保护预算。

2026-12-01 内存定位补充认领：game/scripts/visual/helmet_view.gd。闭面头盔视野层继承 Battle 的 ALWAYS 处理，隐藏时缺少与其他画布相同的暂停绘制检查；重甲隐藏已复现持续增长。先以同场景停用该层处理做 A/B/A，再修补并检查恢复后的视野不变，不改头盔限制或画质。

PHYS-117 接地反馈补充认领（2026-12-01）：game/scripts/visual/rider_body114.gd、fallen_rider.gd、impact_fx.gd、必要时sound_bank.gd，game/tests/test_ground_feedback117.gd及编译登记。静态审查发现：首次任意部位碰地便用求解后的整人速度播放一次落地声；横向滑动会被当成重砸，手先触地后的胸部重落又无独立反馈。先用受控平移/下落复现，再从真实接触法向速度及有效质量生成有界反馈；保持求解轨迹、落马判定和原landed事件语义，严禁为了音效给物理加力。

PHYS-117 性能可行性补充认领：game/tests/test_workers117.gd及UID，仅测两个完全独立RefCounted身体的顺序/工作线程求解，所有节点、资源加载、画面和读取比较留在主线程。任务逐个等待释放，不改生产调度，不调低动作频率或保护预算；只有测得明确收益且真实场景生命周期可安全集成才考虑采用。

PHYS-117 双身体调度候选认领：game/scripts/visual/fallen_rider.gd与impact_fx.gd；新增game/tests/test_parallel117.gd及UID。基于356纯身体任务耗时约减少四成的证据，拆分单步准备/求解/完成，仅两个独立落马身体同时求解，所有节点、Rig表现、声音、信号和读回留主线程，每个任务在本帧内等待回收。c5与360源码保留；须验证原单体路径、动作/时间/声音等值及暂停/重开/退出，未验收不替换预览入口。

PHYS-117 接地混音复验认领：game/tests/test_landing_mix117.gd及UID。用已有AudioEffectRecord在Master静音前录制盾/头/甲、断枪、步态和双人多次接地的混合边界，检查实际PCM削波、音频池与退出；保持硬件输出静音，不以波形测试冒充真人听音。

## PHYS-116：原六例修复并交出c4，稳定60FPS未达（2026-11-25，占用已释放）

基线：codex/v0.5，bb0369741efb5d3c4bc22658a41463516d813b7f / c3；远程追踪同SHA，实际远程另核对。未见新的Claude源码，旧三份差异及所有旧包/证据保留。

| 负责人 | 本轮文件范围（已释放） |
| --- | --- |
| Codex | game/scripts/visual/rider_body114.gd、fallen_rider.gd、rider_view.gd（同像素胸甲合批）、core/rider_rig115.gd、mounted_body115.gd；game/tests/test_tail116.gd、test_perf116.gd、test_contact116.gd、test_bootperf116.gd、test_bounds116.gd、test_dissipation116.gd、test_parse065.gd、test_damping115.gd及对应UID；必要时现有115诊断；docs/development/PHYS116_REVIEW.md、PHYS116_*证据；HANDOFF、TASK_BOARD/WORK_LOG/PROJECT_STATE、本阶段交接；版本/导出配置与Play-Physics-Preview.cmd仅在封包时修改 |

完成标准：原六个失败姿势四秒门通过且不引入悬空/接缝回归，改善躺姿可读性；保持有限枪盾运动、120Hz、原素材/采样点，不强制定格；完整相关矩阵与实际隔离GPU、实际Windows包验证，测量重甲60FPS目标。所有保护开启，无屏幕接管。先保留c3参考实现，进行局部力/接触诊断及有证据的等价优化，不能只调全局阻尼。


交出：运行源码a2fb8162da5924e22aeb99157a9ec9b7bb87eec5；原六项、完整128/64/72及真实c4外层四场通过，未降低四秒/支撑/骨长门。图像/120Hz/保护保持。未修改mounted_body115.gd。稳定60FPS子目标未达：重甲52–54FPS、落马38–41，接续优先定位落马求解/追帧；不得减画质、动作或改睡眠门掩盖。二维半卧/遮叠真人评价仍待。证据见PHYS116_*；三份历史差异保持不暂存。

## PHYS-115 续验215–234：c3 开发预览交出（2026-11-25，占用已释放）

上一轮为实质进度：ca6ae4cee1d0ad18287b2c04fb88144b8fcf1c60已推送，c2独立预览封存，仍有七项四秒门、远侧悬浮观感和落马收尾长帧。当前实际HEAD同SHA；无新Claude源码差异，三份历史差异保留。

本轮已修改并释放 game/scripts/battle.gd、visual/rider_body114.gd、visual/fallen_rider.gd、core/rider_rig115.gd；新增/更新game/tests/test_bodyperf115.gd、test_floor115.gd、test_solver_pair115.gd及相关115必要诊断；PHYS115_REVIEW/ARCHITECTURE/ACCEPTANCE、HANDOFF、TASK_BOARD/WORK_LOG/PROJECT_STATE与本阶段交接。先保留c2参照源码，以相同轨迹性能比较和实际隔离GPU画面验证；不修改旧包/稳定入口/美术素材/120Hz精度/验收门/保护器。未经实际证据不纳入候选，不覆盖旧日志。

PHYS-115 交付补充范围（已释放）：Codex 修改 game/project.godot、game/export_presets.cfg、Play-Physics-Preview.cmd；docs/development/PHYS115_C3_RELEASE_NOTES.txt、PHYS115_C3_AUDIT.json、PHYS115_C3_DELIVERY.json、PHYS115_C3_EDGE_FIXTURES.json、PHYS115_C3_CAPTURES/ 与 PHYS115_C3_REVIEW.md。独立 c3 开发预览保留 c2/c1/c5；默认稳定入口不变。完整矩阵和实际 c3 复验已结束，六项四秒门失败保留；当前候选不等于完整发布验收。

后续未完成：大盾与旧人工姿势共六项四秒门、紧凑倒地/双人投影叠层、重甲落马阶段稳定 60FPS、真人自然度与声音评价。按 C3_REVIEW/DELIVERY 和原始失败输入接手，不修改门槛。

## PHYS-115 续验：c2 开发预览交出（2026-11-25）

当前状态：本轮认领全部释放，以下“独占/补充认领”为历史过程，不构成文件占用。c2运行源码2894eb1；7de8741为人体修复。源34/72/18/6、实际包流程和六场／八次落马检查通过；真实64与人工128仍有七个四秒收势失败，不是完整动作验收通过。

| 优先级 | 后续待认领问题 | 复现／边界 |
| --- | --- | --- |
| P1 | 重甲落马收尾长帧 | pack212-profile平均54.232FPS、最长100.603ms；ended阶段平均35.959FPS。保持画质和120Hz精度。 |
| P2 | 七个四秒收势门 | 真实13；人工29/40/60/75/90/120。见C2_EDGE_FIXTURES和RETEST_GUIDE，不改原门。 |
| P2 | 远侧落马地面联系、紧凑盾臂叠层 | 原始C2_CAPTURES/dual_rest.png；不能用几何支撑通过代替画面自然。 |
| 体验待验 | 真人动作／冲击重量／声音 | 本轮仅后台渲染、引擎注入、规则模拟，禁止宣称真人通过。 |

预览入口已改独立c2保护外层，稳定c5不变。十项启动保护、ZIP中文路径、外层实际两场及最后两份正式档核对通过；新证据C2_AUDIT/DELIVERY/VISUAL。旧候选及三份历史差异均保留。

交付证据补充认领：docs/development/PHYS115_C2_EDGE_FIXTURES.json（六项最新人工失败的原始输入与真实13号复现参数）；不覆盖旧c1失败清单。

按持续目标继续，以上一轮已提交0f502e73025de0ffa8bd8de106eb1cfcd7e053ef为实际基线。上一轮是有实质进度的候选交付，尚未达全部目标；不将c1候选改称最终完成。原三份历史差异保留。

续验交付准备补充认领：game/tests/test_bundle115.gd 的显式候选版本参数、game/project.godot、game/export_presets.cfg、Play-Physics-Preview.cmd。仅在复验后导出新c2目录；不覆盖c1或c5，默认稳定入口不变。

当前Codex独占：game/scripts/visual/{rider_body114,fallen_rider,rider_view}.gd；game/scripts/core/rider_rig115.gd；game/tests/test_extreme115.gd、test_skinfloor115.gd、test_parse065.gd、test_physical_fuzz115.gd（腰部诊断字段）及新增本阶段115诊断；PHYS115_REVIEW/ARCHITECTURE/ACCEPTANCE、TASK_BOARD/WORK_LOG/PROJECT_STATE/HANDOFF与本阶段交接。先诊断睡眠是否漏检盾牌/足部自由度、物理碰撞与实际蒙皮差异；不放宽四秒/14px/.03px门、不强制姿态、不恢复已否决候选。扩大范围另登记。所有保护开启，后台隔离，不接管屏幕；c1及稳定c5保持不变。


## PHYS-115：统一骑乘与落马身体、物理支撑决定离鞍（2026-11-24，Codex，核心完成，候选交出，尚未全部达标）


最终状态（2026-11-25）：本轮所有生产/测试/工具/文档/入口认领释放。独立c1及保护预览入口已备，默认c5不变；无c2。以下开发认领与「进行中」为历史记录，不构成文件占用。最终证据见PHYS115_FINAL_AUDIT/PORTABLE_AUDIT、最终交接。

后续待认领：
- P1：保持精度优化双身体重甲帧耗（c1平均51.52FPS，最长90.381ms）。
- P2：旧128姿势10/75四秒收势、105/110躯干支撑；原四秒/14px门不改。
- P2：靴缘真实三角网格最大1.619px穿地。165–172方案新增严重回归，不可直接恢复；从c1出发同时验证34/72/128/64，而非只测靴底。
- 体验待确认：双跑道倒地的地面联系、空中/落地自然度与真人手感。没有全三维自碰撞，不以断言代替玩家认可。

2026-11-25 16:50 UTC 收尾认领：新增根目录 Play-Physics-Preview.cmd，仅指向独立0.5.0-c1保护入口；默认Play-Latest继续c5。新增最终审查/便携摘要。否决165–172靴部接触试验，四个本轮生产文件按bdcc2f4精确恢复；不重置仓库，不覆盖Claude基线。待实际包流程/便携复核后交付测试候选并释放。

2026-11-25 踝部诊断：同一已认领Body/Rig/Rider/Fallen范围内试验有限足部角惯量、踝限位与靴面连续变形，检查刚性整段靴子造成的屈膝支撑。试验前四份源文件保存在phys115-ankle151-before，不重置工作区。只有支撑、动作衔接和性能复验通过才纳入发布；不是另加游戏功能。

2026-11-25 14:43 UTC 补充：执行恢复后核对仍为 a49e4be 与本轮未提交改动；空档不计持续开发。认领 game/data/head_contacts_v115.json、game/tests/build_head_contacts115.gd 和 test_fall_v057.gd 的头部轮廓点数适配。诊断头盔透明矩形造成的假接触，使用现有素材的实际 alpha 凸包；不改美术、不放宽收势或支撑门槛。

2026-11-25 03:30 UTC 补充：认领 game/tests/test_campaign_probe107.gd 的默认空终局/单步观察扩展点；新增test_campaign115.gd推进真实延迟身体结果，避免以首次KO事件提前统计胜负。不改AI或关卡配置；旧探针默认语义保持。

2026-11-25 02:23 UTC 补充：认领 core/frame_trace099.gd 和 tests/profile_result099.gd 的显式 QA 计数诊断，核对每帧落地子步和绘图次数；不改默认游戏追踪开关或保护器。

补充认领（2026-11-25 01:25 UTC）：game/tests/test_games114.gd 的测试退出流程和可复现种子扩展点；condition113/incapacity113/injury113/simultaneous113/shield113 仅在旧断言直接依赖被替换的座位弹簧或即时离鞍时同步夹具。保留旧失败证据，新增物理状态／实际支撑验收，不关闭 physics115 来制造通过。生产 main.gd 尚不认领；先区分测试强制退出与游戏自身泄漏。

盾面自由度复验补充：test_shield105.gd 原“盾面严格等于前臂转角”断言不再适用独立盾牌惯量，改检查绘图与物理盾一致、有限绑带角度；原握点 0.002px、单步 0.15rad 门槛保留。

2026-11-25 01:50 UTC 补充：认领 test_motion105.gd 的 `render_study` 快照坐标适配（同一物理骨架存世界坐标，不能只把 fighter.x 清零）。不改其历史控制或疲劳门槛。旧极端落地入口也使用同一接地求解器，原 fall098/fall_fuzz105 失败证据继续保留。

- 用户明确决定：阶段一悬空屈膝不可接受，必须修复；第二阶段落马由物理受力／支撑决定，八小时完成并持续有依据地优化动作。开始 UTC 2026-11-24 23:32:20，工作窗口至2026-11-25 07:32:20（纽约18:32至次日02:32）。
- 实际基线：codex/v0.4 / ea89b4af2f08caf2ed9393a598885996672ecec2，远程同SHA，暂存区空；无新Claude源码差异。三份历史差异、旧QA及未追踪build_queue.gd.uid保留。结构性改变身体状态与落马判定归属，创建codex/v0.5；当前试玩包仍v0.4.60-c5。
- 当前负责人／文件占用：Codex独占 game/scripts/visual/{rider_body114,fallen_rider,rider_view,impact_fx}.gd；core/{joust_match,rider_condition,horse_surface}.gd；新增core/{rider_rig115,mounted_body115}.gd及必要同任务115模块；game/scripts/battle.gd；ui/{combat_report,combat_status098}.gd仅在现有状态文案必须同步时修改；game/tests/*115*、test_body114、test_trace114、test_edge114、test_parse065及直接失效的reaction105/continuity105/mounted_contact105/slump113/seat113/terminal113旧夹具；相关PHYS115证据、审查、交接与根目录共享文档；最终project.godot、export_presets.cfg、Play-Latest.cmd和发布说明。保护器／旧包／正式存档不改。扩大范围先补登记。
- 里程碑：A修支撑收势与盾臂限位；B同一身体持续模拟骑乘／命中／失去接触／离鞍、马上昏厥滑落；C规则与画面一致、整局/重开/镜头/暂停、双向轻重甲性能；D独立Windows候选包复验、提交推送和交接。按证据调整各段时间，不空转耗时。
- 验收：修PHYS114四例翘腿、一例六秒静止、fall098/fuzz105各三例四秒静止和shield105单步转角；头／胸／盾受力经同骨架，离鞍无重建姿态／速度跳变；不按低血量直接抛人；支撑与有效冲量可在有生命时导致落马。正常上下马步响应可控、有限枪盾移动；竞技非致死、实战防护有效、前期难度和成长可通关。新增必要的确定性、时间步、守恒/接触、连续性与性能回归，不以降低画质/动作精度换通过。
- 验证方式：全部后台、Start-MemoryBound、GPU隔离桌面、--test-profile；内存/CPU/单实例/系统余量保护保持。无OS输入/屏幕接管授权；自动证据不写成真人认可。八小时到期仍有问题则如实交接，不能把未过门称作已完成发布。

## PHYS-114：全身物理落马与头部重做，阶段一（2026-11-24，已接收为源码检查点，未发布）

2026-11-24 Codex 复核完成并释放本轮文件占用：实现提交4751065／b830d30。修正测试支撑部位分组，12项受保护后台检查与图集复核已完成，详见接收记录；没有接管屏幕或新导出。后续未认领事项：P1盾臂转角突变（18/18），P2四例翘腿／一例六秒未静止及旧夹具四秒收势失败。保留原门槛，阶段二不提前开始。以下为两轮开发与接手历史，不构成当前文件占用。

2026-11-24 Codex 接手复核：实际分支 codex/v0.4、HEAD 595399263de1c18bee7e9d126f790e7330e6e31b，暂存区为空；保留 Claude 两轮全部改动及三份历史差异。Codex 认领本交接列出的生产/测试文件的复核、必要小修与指定协作文档、phys114-* 复验记录；只暂存清单内文件及明确挑选的紧凑证据。不降低现有断言、不替换 Play-Latest、不开展阶段二。本轮使用受保护后台 QA，最终区分开发检查点与可发布验收。

状态：阶段一实现与后台验证已完成，改动全部在本地未提交；未导出新包，Play-Latest 仍为 v0.4.60-c5。阶段二（骑乘中受击改用同一骨架）未开始。边缘组合与旧 4 秒静止门的剩余失败见交接"回归结果"。

2026-11-24 用户指示"交给 GPT 复核提交"：Claude 的文件认领释放，转交 Codex 复核、提交、推送。

2026-11-24 随后用户指示"先修剩余边缘情况，然后检测有无 bug，自己跑 10 局游戏，再说二阶段要做什么"：Claude 重新认领下列 PHYS-114 文件（Codex 尚未开始复核前），完成后再移交。

2026-11-24 第二轮完成：代码审查 4 项缺陷与 3 项疑点已修，跪姿收势改为后倒，26 局实战与最终回归见交接"第二轮"。Claude 再次释放全部 PHYS-114 认领，转交 Codex 复核、提交、推送。

- 用户要求：头部不要再是"短方块"、头盔要真正戴在头上；落马不要四肢朝天、手臂保持骑姿、肢体像石头；要有完整人体的物理模型（骨架、质量、碰撞、关节限位），骨架驱动绘制，受冲击时整体给出物理反馈。用户选择先做阶段一：头部重做 + 从被击中那一刻开始的全身物理落马；骑乘中受击改用同一骨架为阶段二，尚未开始。
- 诊断（只读审核，证据 docs/development/logs/aud114-helmets01/）：开脸盔里的脸是把 32×40 脸格拉伸进宽高比约 1 的方框，再用直角矩形裁切；铁帽下没有头颅与锁子头巾。落马是单个根刚体，四肢只在骑姿上做小角度弹簧（上臂 ±1.0rad、髋 ±.85、脊柱 ±.42），弹簧目标也贴近骑姿，所以躺倒后大腿竖起、盾臂仍举在胸前。
- 基线：codex/v0.4 / 595399263de1c18bee7e9d126f790e7330e6e31b（本地与 origin 引用一致；本机无 git 可执行文件，未能复查工作区差异，按 DEV-113 交接只有三份历史差异）。
- 当前文件占用（Claude）：game/scripts/visual/{fallen_rider,character_face,head_fit}.gd；新建 game/scripts/visual/rider_body114.gd；rider_view.gd 中头部绘制与落马姿态读取相关函数；game/data/equipment_fit_v052.json；game/tests/*114*、test_parse065.gd 及因落马内部结构改变而直接受影响的旧夹具；docs/development/PHYS114_*；本任务共享交接记录。battle.gd、main.gd、joust_match.gd 不改；如需改动先补登记。
- 不变：伤害、计分、AI、命中判定、马匹、美术贴图、镜头导演、正式存档与旧发布包。全部引擎经 Start-MemoryBound，GPU 用 -IsolatedDesktop，QA 存档。Claude 只改本地，提交与推送由 Codex 复核后进行。

## DEV-113：受创、离鞍动作与极简战斗界面（2026-11-23–24，Codex，已完成）

最终交出准备完成于 2026-11-24 06:46:19 UTC：独立 v0.4.60-c5、28 项最终门、完整 80 关与八配置持续检查通过，正式档不变；默认入口已切换。全部 DEV-113 生产、测试、工具、文档与入口认领释放；原三份历史差异保留。详情见 DEV113_FINAL_AUDIT、DEV113_SUMMARY 和本轮交接。

下列认领及“进行中”描述为开发过程，已由上述最终状态覆盖，不再构成文件占用。

收尾审查追加已修复：48组实际c4同帧正反枚举对照出现105条失败；快照本批接触前力量后，源码和实际c5均为0差异。c4第六配置正常结束后主动安全停批，旧记录保留。c5源码4da1e075已推送，基础包复验通过，完整80关及八配置继续；不覆盖c4，仍保持文件认领。

c4收尾补记：审查发现底部KO提示仍把未离鞍昏厥统一称为“伤重退赛”，与顶部状态及实战语境不一致。仅在已认领battle.gd共享终局短提示，伤害/骨架/素材不改；c3包保持不动，当前完整成长仍用c3。c4将另导出并复验提示、实际对局和保护入口，最终交接区分两包证据。

第四阶段文案审查补充认领：game/scripts/ui/result_prewarm099.gd，仅随main结果标题变更同步字形预热。实际自行失衡画面发现结算建议误写“受击时”，在已认领combat_report.gd修正并增加terminal113回归。

第四阶段：14a03e78ecbb9ffb3ebb3d551abe38f58e55eb88已推送并核对。组合流程/性能/实际包验收继续；补充认领README.md、launcher/PLAYER-GUIDE.txt的现行控制与伤情说明，以及DEV113发布说明、证据和验包脚本。保护器及启动器安全参数不改。

第三阶段开始：第二阶段0ccf664bdb8b8f5645fe9e9a886a44e78159f15a已推送并ls-remote核对。继续既有认领内的默认极简HUD、设置/暂停详细信息开关与轻盾取舍；新增catalogue.gd及shield_art.gd仅限盾牌耐久/受损显示所需改动。原发布入口尚未更换。

昏厥支撑修复补充认领：game/scripts/core/horse_surface.gd（无纹理的马颈共享几何）、game/scripts/visual/horse_skin.gd（调用共享变换，保留原网格精度）。用于防止前伏头部穿入马颈；不修改马匹贴图。

状态表情补充认领：game/scripts/visual/character_face.gd，失去意识时显示闭眼；只传入临时绘制状态，不修改自建脸数据或存档。

第二阶段补充认领：game/scripts/core/rider_condition.gd（伤情、意识与有限鞍座支撑的独立规则模块），game/scripts/visual/combat_cues.gd（状态术语）。沿用现有 JoustMatch、RiderView 和输入电机，不重写整个对冲模型。第一阶段提交 0e37adc 已推送并 ls-remote 核对，仍未导出新包。

- 用户已批准 REQ-112 全部实施，优先修复落马整体僵硬，并要求默认极简 HUD、设置中主动开启详细信息。正式计时 2026-11-23 23:39:22 UTC，8 小时截止 2026-11-24 07:39:22 UTC；提前完成则进行有效的组合、边界与实际包复验。
- 基线 codex/v0.4 / 1aa4a2c1661a381f2d54e146341ccb4845cecd39；未见新增 Claude 游戏改动。三份历史差异及旧 QA 保留，不 reset/stash/pull。
- 当前文件占用（Codex 独占）：game/scripts/visual/{fallen_rider,rider_view,impact_fx,exchange_director}.gd；core/{joust_match,horse_condition,contact_feedback,game_state,opponent_ai}.gd；game/scripts/{battle,main}.gd；ui/{combat_status098,combat_report,help_pages}.gd；装备数据中经对照确需调整的盾牌字段；game/tests/*113*、test_parse065.gd 与直接受影响的旧回归夹具；tools/dev113-*；本任务需求、设计、审查、证据及共享交接；最终版本入口、导出设置、launcher 文案。扩大范围须先补充登记。
- 顺序：现状基线 → 分部位离鞍与接地 → 伤情/意识/支撑分离及可恢复失衡 → 轻重盾与默认极简 HUD → 组合审查、修复、独立 Windows 导出与验包。
- 全部引擎经 Start-MemoryBound；GPU 隔离桌面，QA 存档，内存/CPU/系统预留/单实例保护保持。不接管屏幕，不把自动断言当作真人自然度或听感验收。旧发布包不覆盖；最终推送并核对远程 SHA。

## REQ-112 文案、受创与离鞍需求整理（2026-11-23，Codex）

需求整理与技能安装已完成，本轮文件认领释放。游戏实施未开始，具体数值和状态提案待用户确认；未运行引擎或接管屏幕。后续按 REQ112_INJURY_SEAT_SHIELD_LANGUAGE.md 的复现顺序重新认领。

用户限定十分钟内整理需求，不修改游戏代码。基线 codex/v0.4 / 8184237001099219393a198de91da810fc56f570；三份既有历史差异保持。仅认领 docs/requirements/REQ112_INJURY_SEAT_SHIELD_LANGUAGE.md、skills/tech-doc-style-chinese/、skills/writing-clearly-and-concisely/、docs/development/REQ112_SKILL_SOURCES.json，以及本次 HANDOFF/PROJECT_STATE/WORK_LOG/TASK_BOARD/交接追加。安装两套固定来源的写作技能并静态核对当前实现，不启动游戏，不改生产代码、参数、存档或发布包。具体伤害目标和昏厥规则以需求草案标注，未进入实现。

## DELIVERY-107–111 已完成并释放（2026-11-20 13:38 UTC）

第5–9项各自≥90分钟、独立综合期64分37秒完成；八配置实测3600.128秒／86场、实际80关成长／92场、全部保护和正式档核对通过。Play-Latest切至.59-c1，全部本轮生产、QA、README/共享交接/发布入口认领释放，无运行中的引擎。最终证据QA111_EVIDENCE.json，交接2026-11-20-QA-111-Codex.md。原三份历史差异不动，Claude下一轮可按实际工作区接手。

后续建议（尚未认领）：真人动作/听感/中后期难度；重甲33–41ms接触长帧及旧94ms复现采样；结算背景未落马骑手贴边；另一台Windows和真实输入/DPI。未把本轮后台通过标成商业验收。下列是按时间保留的认领过程，已由本段释放。

QA-111综合期补充认领：README.md（Codex，实际HEAD fb159132611f5cf1038a2132e98217f8cb47ebb1）。首页仍写v0.4.42-r2并链接旧验收；只同步最终.59-c1入口/当前功能与证据，完成额外小时后才写交付完成。生产包不改，历史报告不改写。

QA-111第9项于2026-11-20 12:32:08 UTC结束，102分35秒。五阶段各自≥90分钟已完成；仍保留QA111测试/文档/发布入口认领用于额外综合期八种配置≥60分钟及最终交付，生产PCK无新变更。原三份历史差异不动。综合期完成后释放，不能把此记录当最后一小时已经完成。

QA-111第9项自2026-11-20 10:49:33 UTC开始，至少90分钟，最早12:19:33 UTC结束；此前UX最终a112cb3202712ab153aa67d834db2430b3e09ee3已推送并ls-remote核对。实际工作区仅原三份历史差异，无新Claude功能更改。Codex认领game/project.godot、game/export_presets.cfg、Play-Latest.cmd、launcher/发布说明与经证据需要的验包工具；game/tests/*111*、test_journey110仅隔离档路径扩展、test_parse065及直接相关实际包夹具；tools/qa111-*、docs/development/QA111_*、计划/设计/共享交接。生产战斗/动作/美术先只读，发现真实问题再追加对应文件认领并修复，不降质量/保护。GPU仍IsolatedDesktop，QA存档、1024/900MiB、500MiB系统预留、25%CPU/单实例/时限保持。新包候选v0.4.59-c1放独立目录，旧包不覆盖；全部五项后另60分钟，不能计入本项90分钟。

UX-110第8项于2026-11-20 10:48:37 UTC完成，历时106分44秒。47次受保护运行均结束；两个早期夹具失败已修复并保留，正常复验通过。实际按钮成长80关/89场/21购买，余额34445、声望96，81场竞技场每击分数与总分一致，五个正式档状态/散列不变。最终parse08、filters03、text02三窗口、gallery06十类结果和copy03通过。源码阶段完成，正式包仍v0.4.58-c1；QA111及五项后另60分钟尚未开始。 UX110专属认领释放；以下认领为过程记录，QA111开始前另登记。

UX-110追加复核：小窗口设置与结果字形疑似缺笔，认领game/scripts/ui/ui_factory.gd仅经A/B证据需要的文字过滤处理，game/tests/test_text110.gd及相关渲染夹具。先分辨缩放/过滤与真实文字缺失，不改世界纹理、马匹或骨架质量。

UX-110补充认领：launcher/PLAYER-GUIDE.txt，只同步已实现的关卡/结算按键与练习入口文字；不改启动器或保护设置。游戏内help/settings/history文字将在连续测试结束后与已登记说明补丁一起复验。

UX-110（第8项）于2026-11-20 09:01:53 UTC开始，至少90分钟，最早10:31:53结束。实际基线HEAD/origin均6e2e518c8f4c11cf072e5c1be8940f9347afdd10，工作区仅原三份历史差异，无新Claude功能改动。Codex认领game/scripts/main.gd、battle.gd仅界面/结果键盘路由、ui/{combat_report,combat_status098,equipment_comparison,help_pages,build_queue}.gd经证据需要的说明/构建接口、core/{practice_guide,campaign}.gd仅实践教学/提示接口；game/tests/*110*、test_parse065及直接受影响GUI/教学/结果/存档夹具，tools/ux110-*、docs/development/UX110_*、设计/需求/共享交接。先复现结果Esc、纹章筛选和说明延迟，再修；不改AI/伤害/奖励/画质/动作/保护。新包留QA111。

ECON-109第7项于2026-11-20 08:58:53 UTC完成90分09秒源码/后台复核。29运行结束、80真实成长/89场、173商品门槛、重装/低余额恢复/真实重玩和正式档核对通过，详见交接；释放109专属文件与ART108夹具补充认领。以下过程认领保留作历史，下一步UX-110另登记后开始。

ECON-109补充认领：game/tests/test_art_fall108.gd与ART108交接的夹具更正说明。旧档复核发现测试中曾使用不存在的crest_lion；实际回退为默认bend，将该测试输入显式改为既有crest_bend，并用目录解析等价检查证明几何/配装未变。生产收藏和素材不改。

ECON-109（第7项）自2026-11-20 07:28:44 UTC开始，至少90分钟：Codex认领game/scripts/core/{game_state,catalogue,campaign}.gd经证据需要的经济/存档接口，game/tests/*109*、相关存档/实际流程夹具及test_parse065.gd，docs/development/ECON109_*、tools/econ109-*、设计/计划/共享交接。先跑原基线、真实交易及合法失败恢复；不擅改已验证的战斗、AI或奖励曲线，main.gd仍只读到UX-110。ART-108专属文件释放，旧三份差异与QA保留。

## DELIVERY-107–111 进行中：Windows计划第5–9项（2026-11-20 UTC，Codex）

- 用户授权：按原成品计划继续5关卡AI、6装备美术历史、7奖励成长、8UI教学、9Windows验收；每项至少90分钟实际开发/审查/有效验证，全部完成后额外60分钟综合复验。计划原文已从本对话2026-11-19成品任务表恢复，不扩展到iOS/广告/付费/上架。
- 实际基线：codex/v0.4，HEAD/origin均为0f523cb9db7da3191c217cbc98b8cd920423ef3c，发布v0.4.58-c1。无新Claude功能差异；三份历史跟踪修改及既有未跟踪QA/UID继续保留，不reset/stash/pull。
- LEVEL-107（第5项）起点2026-11-20 04:06:37 UTC，最早05:36:37 UTC转入下一项；其余阶段逐项记实际起止，总体最早完成12:36:37 UTC（不含阻塞等待和必要延长）。不以空等、重复已过测试或压低标准凑时长。
- LEVEL-107于2026-11-20 05:40 UTC完成，功能26f1b0f；释放opponent_ai及107专属文件，保留共享交接/入口认领。
- ART-108自2026-11-20 05:40 UTC开始，最早07:10 UTC结束：Codex认领game/scripts/core/{campaign,character_appearance}.gd、game/scripts/battle.gd、game/scripts/visual/{rider_view,character_face,head_fit,equipment_art,lance_art,shield_art}.gd中经诊断需要的纯表现接口，game/data装备与历史元数据、game/tests/*108*及直接相关穿戴/资产夹具（含test_scene103真实身份传递与落马一致性）、game/tests/test_parse065.gd；docs/development/ART108_*与历史/素材出处、设计/交接文档。改位图前使用指定图像工具；不默认重绘全部已有素材。game/scripts/main.gd继续只读到UX阶段。
- ART-108补充认领：tools/art108-*证据整理；game/tools/battle_sprites_v090.gd仅纠正旧注释中的盾纹共用规则及fr_armor_2皮革断言，不更改烘焙或素材。48件来源复核覆盖42件；6件原藏页当前不可读取须保留限制。
- ART-108来源记录补充认领：game/art_sources/v051/eng_armor_2_source01.md仅追加本轮核对的出处更正，保留原始生成提示词及历史记录，不重写旧制作过程。
- ART-108衣饰说明补充认领：game/data/caparisons_v066.json及game/tools/caparison_v066.gd的说明／注释；旧文案仍说衣上贴盾形纹章，与FEEL-094已实现的整幅织纹、REQ-098独立盾纹矛盾。只纠正文案，不改资产、奖励或负重。
- 原第5项认领（已释放专属）：game/scripts/core/{campaign,opponent_ai}.gd；game/tests/*107*及直接相关关卡/AI夹具；docs/requirements/WINDOWS_PRODUCT_PLAN.md、docs/development/LEVEL107_*、本任务的设计/交接/状态/任务板/日志；候选版本入口game/project.godot、game/export_presets.cfg、Play-Latest.cmd。main.gd只读到第8项，如发现必须修的当前功能接口先追加认领。其他阶段的生产文件在其开工前认领。
- 默认隔离后台，原内存/CPU/系统预留/单实例和QA存档保持；本任务没有新的真实桌面授权。另一台机器、真人听感与真实输入不可伪称通过，必要时先解释范围再向用户申请。
- 阶段顺序、完成门槛与计时见docs/requirements/WINDOWS_PRODUCT_PLAN.md。每阶段保存/审查/commit，需发布时独立导出目录，最终综合复验后推送当前分支核对远程SHA；旧发布包不覆盖。

## CORE-106 已交付（2026-11-19/20，Codex）

最终：独立v0.4.58-c1/运行源码d0490e1已完成实际包验证，Play-Latest切换；完整图像、重甲性能、24次结果循环、前三关、音量/隐藏恢复、启动保护/迁移及正式档隔离通过。所有本轮文件占用释放。下列认领与等待为历史记录，最终以CORE106交接/审查为准；未将真实鼠标键盘或硬件听感记为通过。原94ms归因与接触段锁60仍列后续，不因样本较好消除记录。

- 恢复复验：2026-11-19 22:34 America/New_York（次日03:34 UTC），用户要求继续检查，并允许必要时接管屏幕。实际HEAD 5dfb0ef，仍保留原三份历史差异；可用内存2397MiB。优先隔离后台GPU，原保护保持。原五小时窗口经历等待后已过，按本次继续指令完成未完成的验证/修复/发布，不另开新功能；没有预先使用真实键鼠。

- 用户批准 Windows 成品计划第1–4项：稳定性/性能、骑乘动作、对冲受力与声音、战斗取舍。五小时从2026-11-19 21:49:16 UTC至2026-11-20 02:49:16 UTC；优先修复有证据的问题，保留导出和实际包复验时间。
- 实际基线 codex/v0.4，d6d46cc567b606664e8faccd3ddbf0741ec86f80，ls-remote一致；现发布v0.4.57-c3，运行源码ba0f558。无新增Claude功能；V051_EXPERIENCE_REVIEW、V051_HISTORY_REVIEW、rules_v045_results及历史未跟踪UID原样保留。
- 当前文件占用：Codex独占 game/scripts/{main,battle}.gd、core/{joust_match,horse_condition,opponent_ai,frame_trace099,contact_feedback}.gd、visual/{horse_gait,horse_skin,rider_view,fallen_rider,impact_fx,exchange_director,sound_bank}.gd；仅限诊断后的必要改动。core/campaign.gd及ui/combat_status098.gd只在战斗取舍/反馈复验发现问题后修改，不扩展关卡内容。game/tests/*106*、直接受影响旧测试与test_parse065；本轮审查/证据/设计/交接、项目版本/导出与Play-Latest。
- 起始时间及负责人：2026-11-19 21:49:16 UTC，Codex。认领直到最终交接释放。计划先基线性能与资源生命周期，再动作/接触声音，随后同种子策略对照，最后独立Windows包验证。
- 验收：保留美术/骨架/120Hz物理、枪盾有限移动、初关简单；所有引擎串行经Start-MemoryBound，GPU用-IsolatedDesktop，QA存档隔离，内存/CPU/单实例保护开启。无真实鼠标键盘或屏幕接管；区分规则、引擎注入、后台渲染和未完成真人手感/硬件听感。
- 不在本轮做iOS/广告/近战/新付费；不以平均FPS、断言数或时间耗满宣称商业发布质量。
- 声音阶段追加认领：game/tools/build_movement_audio106.py、game/assets/audio/movement_v106/及资源来源记录；为现有SoundBank生成短小原创甲片/锁子甲骑乘声，按实际马背压缩回弹触发，保持命中声优先与有界声部。
- 动作/诊断追加认领：visual/lance_art.gd、tests/profile_result099.gd及launcher/ASSET-NOTICES.txt。修复旗饰使用墙上时间导致暂停/慢动作不同步，并将性能采样改为完整的显示间隔，避免物理帧重置遗漏绘制耗时。

## ANIM-105 已交付（2026-11-17/18，Codex）

ANIM-105四小时交付收尾：2026-11-18 03:42:17 UTC，自23:41:56 UTC起用时240.4分钟。c3实际30FPS重甲实战最后复验：180.030秒、5次正常结算，平均30.001FPS、最大44.972ms；19984个手臂采样，骨长误差最大0.000248、握点误差最大0.000492，无非有限关节值。原120Hz物理/美术保持；这是后台引擎注入，不是真人手感。 运行源码ba0f558/PCK未改，主体交付2e2f375已推送核对，最后文档回执随后提交推送并再次核对。本轮全部文件认领释放；旧三份差异及旧未跟踪QA保持。

- 用户要求：下载并应用动作/游戏设计、游戏测试、开发skills，持续4小时复核并完善动作流畅性、人体合理性与流程/文字缺漏。截止2026-11-18 03:41:56 UTC，按新问题迭代，不空耗重复测试。
- 实际基线：codex/v0.4，077ad0ea152fe1079b5e5421f9c03b216c6ba215；origin一致。当前未见新增Claude功能；三份历史差异与旧QA/UID保留。
- 认领：skills/external/及本轮来源清单、必要的项目动作技能补充；game/scripts/visual/{rider_view,fallen_rider,horse_gait,horse_skin,exchange_director}.gd、core/joust_match.gd和battle.gd动作/镜头接口；必要的main.gd、ui/文字/结算流程仅限已复现问题；game/tests/*105*与直接受影响回归、test_parse065.gd；版本/导出/入口及设计/审查/交接/证据文件。
- 第一阶段先从正常速度、减速和逐帧真实渲染建立基线；重点看双向重心、肩肘握点、头颈连接、骑乘支撑、落马/触地/收势，保留枪盾运动时间。外部skills只作经审查的参考，不覆盖项目规则、不执行未知下载脚本、不升级引擎。
- 第二阶段明确追加：tests/test_flow082.gd的过时确认/分帧就绪夹具；main.gd军械库重建时选中高亮的短暂缺失，先按真实流程复现。tests/test_release105.gd检查脱手动量，沿用fallen_rider现有架构。
- UI复核追加：battle.gd与ui/combat_status098.gd恢复正常HUD缺失的断枪/破盾/失衡等简短行动提示，避免只更新隐藏调试标签；沿用现有底栏，不增加数字或新面板。
- 第三阶段画面追加：battle.gd给实际落马体补地面接触阴影，按真实离地高度收敛，区别支撑正确与地面联系可读性；不改变骨架或用阴影掩盖穿地。沿用scene104同场景对照和保护下实际渲染。
- 流程/内存复验追加：tests/test_gui082.gd、test_hidden_result087.gd按现有分帧准备等待实际控件，GUI练习路径包含已存在的自由/教学选择页；保留视口命中测试及隔离桌面最小化计数，不接管系统输入。
- 动量审查追加：visual/impact_fx.gd断枪碎片固定抛速的慢/快及转枪对照，core/joust_match.gd只补表现所需接触运动快照，不改伤害/RNG；tests/test_fracture105.gd。另复核reaction075旧远臂长度假设，按实际透视约定修夹具而不恢复错误肘位。
- 马匹不均匀帧率复验追加：test_motion_cadence061.gd及其test_horse_anatomy_v050.gd基类。基类尚把ART-063已拆成系部/蹄囊的两根骨骼当一根，且用规则躯干而非ANIM-091实际绘制躯干作根基；先修度量对象，保留原几何/滑蹄/速度/角度上限。
- 实际30FPS呈现复验：tests/profile_motion105.gd仅在QA树增加低帧率限速器，生产规则仍120Hz，画质/动作/保护不改；记录真实连续对局中肩肘握点和渲染间隔，补充手动步进以外的证据。
- 接地/受伤表现复核追加：impact_fx.gd旧血迹固定在y≈0而不随双方跑道；tests/test_ground105.gd复现，旧test_fall_scene_v050.gd补分帧等待及新QA路径，验证正式暂停菜单关闭血腥时旧地面痕迹即时清除、伤害结果保持。
- test_cinema099.gd的配对双KO表现夹具同步各自枪体/速度/跑道快照，避免把第一把断枪的位置复制为第二把；仍明确这是表现夹具，不冒称同帧双扫掠。
- 测试维护复核后，撤销本轮对历史test_horse_anatomy_v050.gd的全部修改，保留其历史用途；改由现有test_horse_anatomy063.gd提供六节点检查并补当前visual_pose/逐帧系部速度度量。test_motion_cadence061.gd与test_motion_lowrate061.gd迁移到该基类，避免复制新骨架测试。
- 后台画面发现顶部生命/平衡/得分文字叠在明亮天空上，对比不足；ui/combat_status098.gd补两侧紧凑底色，保持中央视野，复用test_notice105实际渲染核对两尺寸与文字覆盖。
- 实包审查追加：test_bundle087.gd的旧186物品假设未包含FEEL-093已存在8纹章；按实际数据独立核对194和各槽数量/ID唯一性。test_hidden_result087.gd增加正常HUD计数模式，复验新背景缓存与隐藏窗口。
- 发布动作覆盖追加：test_motion105.gd允许指定四马皮与动作子集，复验加减速/俯仰过程中不同alpha边缘的接缝。仅换马皮、不替换骨架或马匹数值，保留默认旧QA调用行为。
- 实包边界流程追加：test_compare087.gd按REQ098现有盾速规则核对实际控制行程，避免旧重甲必降盾速假设；test_save_ui087.gd/test_help087.gd/test_exit087.gd维护仅在实际复验发现过时夹具时进行，保存失败证据。
- 叠加动作复核：tests/test_mounted_contact105.gd复用motion105图集，组合疾驰、受击与失衡恢复；这是明确的非KO合成接触，不冒称自然胜负。检查两朝向/轻重甲/四部位及受击后枪盾锚点。
- 小窗口实际图发现制作说明两处标点孤行，认领ui/help_pages.gd精简分句排版，保持全部功能/许可事实；不改公共字体换行规则。制作独立.57-c2候选，保留.57-c1及其完整证据。
- 发布声音选项回归：test_audio_ui087.gd在分帧入场后才检查风声节点（静态可证旧夹具提前访问尚未创建的wind）；只修有限等待。GPU路由/音量保存/材质试听信号测试保持Master静音，不冒称耳听。
- 窗口中断专项：test_interruption105.gd在真实准备/冲锋/接触阶段最小化隔离窗口，核对姿态、受击时钟、按住输入清除、恢复后明确继续和再次重开；不用真实桌面输入。
- 最后一轮动作覆盖：test_motion105.gd追加自然消耗/恢复的疲劳动作序列，沿用真实有限枪盾控制，不回填体力、不改规则；观察累马、臂力不足与不稳叠加的颈部/肘腕连续性。
- 最终包流程覆盖：test_beginner_ui100.gd增加显式连续前五关参数，保留默认1/3关旧夹具；新参数必须靠真实胜利解锁、奖励和QA保存推进，不预填通关。不以脚本代理胜率保证真人能赢。
- 全屏长测定位收尾绘制负担：horse_skin.gd仅对完全相同的形变输入复用已上传网格；新增等价/真实接触缓存命中探针，保持所有顶点、贴图、骨骼与更新频率。若无收益则撤销本轮该实验，不以降质过关。
- 串行后台-IsolatedDesktop和QA存档，内存/CPU/单实例等保护保持，不接管屏幕。最后留出导出和实包检查时间，记录未解决项，不用通过数或专业称谓代替实际验收。

## FIX-104 已交出（2026-11-17，Codex）

- 补充认领 `game/scripts/visual/mounted_pixel.gdshader`：核验淡出与素材 alpha 裁切的交互，保持原有抗白边处理。

- 用户要求：第二关对手持枪手不应落在肚子前；缩短败北特写，修复特写中玩家消失后闪现。后台、内存保护保持，不接管屏幕。
- 基线：codex/v0.4，ea6506fcc45698302bcd74356f753356babb00dc，ls-remote一致。未见新增Claude功能，三份既知历史差异与build_queue.gd.uid保留，不reset/stash/pull。
- 认领：game/scripts/visual/{rider_view,fallen_rider,exchange_director}.gd、game/scripts/battle.gd；必要的core/joust_match.gd仅限共享握点/呈现挂点；game/tests/*104.gd与受影响时序/镜头测试、test_parse065.gd；版本/导出/入口、设计、交接与本轮证据。
- 先复现第2关真实装备和双向姿态、完整终局逐帧可见性。修复沿用现有骨架/受击/镜头，不改难度或隐藏肢体消穿模；缩短真实时间预算并确保落马者与另一骑手连续显示。源码与实际新包隔离GPU/控制时序复验后交出。

- 完成：远侧枪臂投影、源alpha裁切、马独立淡化、短KO特写。源/实际.56-c1包复验、正常第二关三轮及结算保存通过；详见FIX104交接/审查/证据。未改核心命中/数值，认领全部释放。

## BALANCE-103 已交出（2026-11-17，Codex）

- 用户授权：调顺第24关与前后关卡难度，保留高低枪博弈与简单入门；后台、保护保持、复验后独立导出和推送。
- 实际基线codex/v0.4，c7028aa08a7ccf03627aec5baabda6bde411844b，与origin一致；未发现新增Claude功能，历史三份差异及build_queue.gd.uid保留。
- 认领：game/scripts/core/campaign.gd、必要的opponent_ai.gd；game/tests/*103.gd及test_parse065.gd；版本/导出/最新入口、DESIGN_DECISIONS、本轮审查/证据/交接与共享记录。
- 先测第18–28关的真实装备、枪线与双方命中，不按一组追头代理直接削全局伤害。检查质量跳档/实战/冠军与AI叠加，保持前五关和无关后期数据，枪盾仍走原有限控制。验收包括同种子前后比较、失败可读性、新手与变线回归、实际包后台渲染和正常结算/保存。
- 根据复测扩展缓冲区到第39关：避免24修缓后在25/27或34关骤然恢复全速；第40关起保持原配置。新增tests/test_scene103.gd，仍只修改关卡配置与原AI的有限催马/枪线决策，不改公共物理/伤害/马匹美术。
- GPU复核追加认领：tests/test_result_text103.gd；必要的main.gd、ui/combat_status098.gd/UIFactory，仅诊断连续结算小字显示缺失。先区分捕获时机与字体绘制缓存，不在未复现前盲目重画所有UI。

- 完成：运行源码1a5d046，独立v0.4.55-c1；最终84场、固定盾对照16场、54次接近、12场新手回归通过，实际包23/24/25和1/3关、奖励/保存/退出及9文件校验通过。原始像素45帧核对澄清预览缺字误判；保留结算文字清晰度改进。Play-Latest更新，所有本轮文件认领释放。后段成长平衡、真人手感及旧94ms问题保留，详情见BALANCE103_REVIEW/EVIDENCE与新交接。

## FEEL-102 / BALANCE-102 已交出（2026-11-17，Codex）

- 用户批准BALANCE-101方案：先强化盾心/擦边/承压反馈，再给中期对手清晰高低枪；前五关保持简单、有限枪盾运动。后台验证、原保护保持、导出独立新包并推送。
- 实际基线8f0e9a0f1077bd248f380e3613d56f109c196229，与origin核对一致；无新Claude功能，保留历史三份差异与无关QA/UID。
- 认领：game/scripts/core/{joust_match,campaign,opponent_ai,contact_feedback}.gd；visual/{combat_cues,impact_fx,sound_bank,exchange_director}.gd；ui/combat_status098.gd、battle.gd；tests/*102.gd及UID、test_parse065.gd；版本/导出/入口、设计/本轮审查/交接与共享记录。
- 先测现有反馈，再沿用已有传力/弹簧/音色/AI延迟与定线机制改善；不改盾碰撞尺寸、不加入隐藏伤害增益或即时AI反制。执行规则、初期回归、双向隔离GPU与实际发布包验证，证据分清模拟/引擎输入/真实渲染，无OS/真人验收冒称。
- 已完成：运行源码c5dc1e9，独立.54-c1；规则/42次课目/双向GPU通过，新旧策略对照完成。实际包压力、6组接触、中期12/21关、入门1/3关奖励保存、180秒3场重甲结算重开通过，平均60.003FPS、单帧最高35.148ms，不宣称锁60。最终证据FEEL102_EVIDENCE，详见新交接。
- Play-Latest已指向.54-c1受保护入口；旧包/正式档/历史差异保留。本轮认领全部释放。第24关慢代理新旧AI都较难、真人手感/硬件听感待确认，PERF-099原94ms归因仍未完成。

## BALANCE-101 诊断已交出：护胸的覆盖与取舍（2026-11-16，Codex）

- 用户反馈固定护胸收益过高，要求平衡防守决策；先区分入门对手单一攻击与实际盾面覆盖，不直接提高刚降低的前期难度。
- 实际基线 codex/v0.4 0143711c9467602954e827c5bfed9d81630b092f，ls-remote一致。保留历史三份差异和旧QA/UID，无新的Claude功能差异。
- 本轮文件：game/tests/test_guard101.gd、docs/development/BALANCE101_REVIEW.md与EVIDENCE、本轮交接与共享进度文档。未认领或修改生产代码。
- 验收：实际扫掠比较护头/护胸/护腹、轻重盾、双方向与俯仰；指出可以利用的空当及仍未验证部分。保护保持，后台执行，不接管屏幕，不碰正式档。
- 已完成972姿态扫掠、36实际运动接近；大盾护胸确实同时覆盖胸腹，但高枪可打头。正中盾有明显承压规则，建议优先改善可读性和中期教习，不反向提高前五关难度。只有诊断与建议，未改数值/AI/包，不宣称已完成平衡修复。
- 文件占用全部释放。后续BALANCE-101实现待按方案认领，不把建议当已验收功能。

## LEVEL-100 已交出：前期难度放缓（2026-11-16，Codex）

- 用户反馈前几关持续落败，授权明显降低入门难度。基线codex/v0.4 f3db4660328083599f335bc62a7c99d25532a758，与远程一致；无新Claude功能差异，历史三份差异/无关QA保留。
- 认领：core/campaign.gd、core/opponent_ai.gd；必要main.gd关卡说明；tests/test_beginner100.gd、test_beginner_rules100.gd、test_beginner_ui100.gd及UID/parse065；DESIGN_DECISIONS、版本/导出/最新入口、本次审查/交接与共享进度记录。
- 先测真实新手装备、较慢调整/固定护胸输入的前期关卡基线，再减轻新手对手压力。保留双方相同命中/伤害规则，不改玩家正式存档、不伪造真人胜率。保护保持，后台GPU加隔离桌面，不接管屏幕。

- 完成：运行源码fd68435，独立.53-c1；同条件初始装备1/2/3关各8胜，第5关8/8、第10关6/8。源码规则/旧AI等价/编译与实际包1/3关胜利、奖励、存档重读及规则通过；详见LEVEL100_REVIEW/EVIDENCE。基线批次超时与初次QA数组比较失败保留并解释。
- 本轮全部文件占用释放，保护/后台/旧包/正式档保持。后续按玩家体验反馈调6–14关，不能把代理胜率当真人保证；PERF-099未定位尖峰仍保留。

## PERF-099 / FEEL-099 本轮已交出，罕见长帧继续追踪（2026-11-16，Codex）

- 用户授权：定位修复结算/重开偶发93.553ms长帧；增强实际落马特写和更慢的子弹时间，不降低画质与动作质量。后台隔离渲染，原保护保持，不接管屏幕。
- 基线：codex/v0.4 c27ce93668802be46f548e719f5c73ed9142657c；保留三份历史差异与build_queue.gd.uid，未见新的Claude功能改动。随后已用ls-remote核对基线与远程相同，不pull/reset/stash。
- Codex认领：game/scripts/main.gd、battle.gd、core/game_state.gd、visual/exchange_director.gd；必要的ui/combat_report.gd、ui/combat_status098.gd、ui/build_queue.gd；game/tests/*099.gd及相关定时/性能测试；DESIGN_DECISIONS、版本/导出/入口和本次交接/审查文档。
- 验收：有分阶段计时证据和对应修复，结算奖励/保存/重开无回归；双向落马镜头连续且不裁掉身体，暂停/设置/退出恢复时间，实际新包后台复验。未能复现的旧长帧不冒称精确根因。
- 补充认领：game/scripts/ui/ui_factory.gd，检查文字控件是否在最终字号/换行设置前重复排版；game/scripts/visual/fallen_rider.gd仅限已查明的姿态几何复用，不降低120Hz积分。
- 诊断补充：visual/rider_view.gd仅加入显式QA开关下的绘制计时；core/frame_trace099.gd有界记录，正常运行不采样。
- 首次结果页补充认领ui/result_prewarm099.gd：在现有整装遮罩后预先绘制一次大字号结果标题，保留原字体/字号，不把首次字形上传留到结算。

- 收尾：实际.52-c1包480秒14场、24次结算/保存/重开及四种落马特写/时间恢复通过；原93.553ms未复现，仍不能宣布唯一根因已定位。新包结算最高23.256ms，重开夹具最高28.287ms；冲锋另有一帧38.041ms。PERF099_REVIEW/EVIDENCE与新交接记录真实限制。
- 本轮所有文件占用释放，未降低美术/120Hz动作与资源保护。后续优先任务PERF-099追踪：捕获原约94ms以及绘制区间剩余尖峰；若重新修改battle/rider_view须重新登记认领。FEEL-099自动呈现验收通过，真人手感待反馈。

## REQ-098 已完成：独立盾纹与45分钟排错（2026-11-16，Codex）

- 用户已明确同意：盾纹独立，家族纹章管罩袍、马衣和枪旗；旧收藏、购买记录与装备选择保留。
- 接手基线：codex/v0.4，ee7fe7bab50eaf97465d413c9787053db6003723；远程相同。无新增Claude功能改动，历史三份差异和build_queue.gd.uid不动。
- 文件认领：core/catalogue.gd、visual/{shield_art,heraldry,lance_art,rider_view}.gd、main.gd、data/equipment_expansion.json、相关盾纹数据/QA；test_*098.gd、test_parse065.gd、必要的timing/reaction回归与其涉及的有限输入/表现实现；版本、入口、交接/审查/设计文档。
- 背景GPU验证使用-IsolatedDesktop，全部引擎经Start-MemoryBound和--test-profile；保护不改，不接管屏幕。旧发布包不覆盖。
- 本阶段开始18:34:49 UTC。功能完成并首次通过后另记45分钟起止，此前时长不计入。新发现问题逐项记录并修复。
- 具体新增认领：visual/shield_arms098.gd；data/equipment.json和crests_v093.json（只改原家族纹章说明，不动ID/价格）；tests/test_heraldry098.gd及其UID、test_shields098.gd。
- 补充ui/home_camp.gd：营地身份旗沿用家族纹章，不能被独立盾纹覆盖。
- 首轮通过后，额外45分钟已于18:44:38 UTC开始，最早19:29:38结束；证据与逐项发现写入docs/development/REQ098_DEBUG45.md。排错中，认领尚未释放。
- 排错补充认领：ui/combat_status098.gd（偏位/盾缘标记分开）；tests/test_controls098.gd、test_symbols098.gd与UID；test_timing_v057.gd/test_reaction075.gd，v049仅注释历史契约。
- 继续补充ui/combat_report.gd和test_ui098.gd：双方同时落马/阵亡不能只报告事件队列里第一人的结果。
- 结束：19:29:42 UTC，额外45分04秒完成；功能/规则/后台GPU/实际c2包复验通过，见REQ098_COMPLETION_EVIDENCE。已释放本轮全部文件占用。历史三份差异和旧QA不提交；旧timing049契约、真人手感和源码实战偶发长帧的限制均明确交接。最终交接/入口提交后推送核对。

## REQ-098 部分交出，待纹章方案确认（2026-11-16，Codex）

- 用户授权：实现 docs/requirements/REQ098_DAMAGE_SHIELD_HUD_COPY.md 五部分，并在功能完成后追加 45 分钟排错；本需求与已完成的 SYNC-098 不同。
- 实际基线：codex/v0.4 a2bf5f367a679f803c17d0bfcc4a3e2dcfb9c2d1；新增需求属于 Claude，其他历史三份差异不动。先测盾击擦过比例和 40 场同级 AI 落马率，再改规则。
- 文件认领：game/scripts/core/{joust_match,shield_geometry,catalogue,game_state,opponent_ai,campaign}.gd；game/scripts/visual/{shield_art,heraldry,rider_view,fallen_rider}.gd；game/scripts/{battle,main}.gd；game/scripts/ui/{combat_report,combat_cues,hit_zone_overlay}.gd（实际路径以文件为准）；装备 JSON 与新增盾牌数据；game/tests/*098* 与相关回归；中文技能及许可；project.godot/export_presets.cfg、发布入口、设计/交接/审查文档。
- 补充文件认领：game/scripts/ui/combat_status098.gd、ui/equipment_comparison.gd、tests/test_ui098.gd、test_parse065.gd、test_level_diag094.gd；修复新仪表布局及完整调试数据，检查关卡盾线。
- 纹章方案待用户明确确认；此前仅推进独立基线、伤害、盾几何与界面，不实施纹章规则变更。
- 验证只经 Start-MemoryBound；后台画面加 IsolatedDesktop、隔离 QA，保护全部保留。不接管屏幕，不覆盖旧包。
- 排错计时：功能完成并通过首轮验收后才开始，尚未开始，不能将此前实施/普通复验/等待时间计入。
- 已保存45d5080、ddec4c6，独立候选.51-c1后台实包复验通过。发现并修复小/大盾极端落马的受限肘膝求解问题，新test_fall098覆盖72种组合；完整交接见2026-11-16-REQ-098-Codex.md。
- 本轮文件占用释放。任务保持“部分完成”，待用户明确纹章用途后重新认领盾纹/纹章槽/兼容与额外45分钟；旧timing049/057和reaction075失败另列在审查，不标为通过。
- 开工 UTC：2026-11-16T17:14:44.013515+00:00

## SYNC-098 已交出（2026-11-14，Codex）

- 用户授权：把目前本地进度同步到 GitHub。
- 实际基线：codex/v0.4 `62f277c9d0894048d650a394b73c6bd23a0db51a`，加 Claude 已交出的 ART-090 至 FEEL-097 八批未提交工作；开工时远程 SHA 相同。
- 本轮占用：HANDOFF.md、PROJECT_STATE.md、TASK_BOARD.md、WORK_LOG.md、八份 Claude 交接的接收栏、新 SYNC-098 交接与静态检查记录；Play-Claude-Candidate.cmd 仅纠正过期注释。
- 同步范围：八批代码、数据、美术、工具、测试、设计记录、候选版本配置。保留同一 codex/v0.4 分支，按类别提交。
- 本轮不改变玩法、不启动游戏、不接管屏幕、不改资源保护、不覆盖发布包。历史三份差异及无关未跟踪 QA/资源不纳入本轮。
- 状态：源码/资源/测试/文档四类提交已推送，完整检查点 ef84ba4 已用 ls-remote 核对；本回执再提交推送。本轮占用全部释放。独立引擎复验、画面与真人验收仍待后续，不能因同步即标记已达发布标准。
- 小修：DESIGN_DECISIONS.md 仅清理一个末尾多余空行；Play-Claude-Candidate.cmd 仅纠正过期注释，玩法实现原样保留。

FEEL-097 / Claude / 2026-11-14：用户要求：被不同部位冲击、击落下马要有明显的动作反馈；冲击力度也要有反馈和好的物理效果（部位 × 力度的组合）；撞击瞬间的子弹时间再长一点、更有视觉效果，配震动；震动要跟双方冲力走，一快一慢时按现实表现。基线：62f277c（本地 = 远程，Codex 无新改动），加上未提交的 ART-090 至 LEVEL-096（均为 Claude）。认领：visual/{exchange_director,rider_view,fallen_rider,horse_gait,impact_fx}.gd；battle.gd（命中、镜头震动、慢动作接线）；core/joust_match.gd（只加表现用的反应弹簧和事件里的双方速度字段，不改伤害、冲量、落马判定）；新 tests/*097*；test_parse065；版本、导出、候选入口和文档。默认后台运行，开内存保护，用隔离 QA 存档；改动不提交，交 Codex 审核。

FEEL-097 交出（2026-11-14）：
- 骑乘受击按部位 × 力度：头后甩、小腿甩出马镫、马被撞得后坐（慢马更大），重击明显、轻击几乎不动。
- 落马按双方动量：等速被截停后向后飞，防守快攻方慢则人落在接触点、马跑远，防守慢攻方快则被带飞；失衡落马随马滑落。
- 子弹时间随强度变长：轻擦约 0.9 秒、重击约 1.3 秒、击落约 1.7 秒（原一律约 0.68 秒），加暗角和顿帧闪白；震动朝更快的一方，等速时以上下顿挫为主；手柄震动。
- 伤害、冲量、落马判定、计分不变：同种子 8 局逐击一致。
- 候选包 v0.4.50-c1（PCK 7639865E…），旧包保留，Play-Latest 未改。认领全部释放，改动未提交。见 handoffs/2026-11-14-FEEL-097-Claude.md。

LEVEL-096 / Claude / 2026-11-13：用户要求 FEEL-095 之后再花 1 小时优化。我理解的范围是：在 FEEL-093/094/095 连续改动之后，用大样本复核关卡难度曲线，并把明显的难度尖峰抹平。基线：62f277c，加上未提交的 ART-090 至 FEEL-095（均为 Claude）。认领：core/campaign.gd、core/opponent_ai.gd（如需要）、tests/test_level_diag094.gd，以及版本、导出、候选入口和文档。默认后台运行，开内存保护，用隔离 QA 存档；改动不提交，交 Codex 审核。

LEVEL-096 交出（2026-11-13）：
- 曲线复核：17 关 × 12 局。
- 修改：第 5 关尖峰来自第一章快马线的品质 1 马，品质 0 关卡改用新手马；第 5 关 8 → 11/12。
- 候选包 v0.4.49-c1（PCK 445ACC24…），旧包保留。
- 认领全部释放，改动未提交。详见 handoffs/2026-11-13-LEVEL-096-Claude.md。

LEVEL-096 追加（2026-11-14，用户同意放缓终章）：
- 认领并已释放 core/campaign.gd 以及版本、导出、候选入口。
- 修改：技巧和意识在 1.5 以上增长放缓；长枪手技巧加成 0.15 → 0.05。
- 效果：终章合计胜率 62%（原 42%）。
- 候选包 v0.4.49-c2（PCK 9075092E…），c1 保留；改动未提交。

FEEL-095 / Claude / 2026-11-13：用户同意让老练 AI 平滑瞄准，不再自己晃得重心不稳（FEEL-094 中老练 AI 命中瞬间不稳 p90 0.32）。基线：62f277c，加上未提交的 ART-090、ANIM-091、LEVEL-092、FEEL-093、FEEL-094（含追加），均为 Claude 的改动。认领：core/opponent_ai.gd；新 tests/test_ai_steady095.gd；test_parse065；版本、导出、候选入口和文档。默认后台运行，开内存保护，用隔离 QA 存档；改动不提交，交 Codex 审核。

FEEL-095 交出（2026-11-13）：
- 改动：
  - 高技巧 AI 的枪尖改为平滑跟踪。
  - 换盾增加余量，后仰在一回合内保持。
  - 普通 AI 不变。
- 效果：老练 AI 命中瞬间的不稳 p90 从 0.19 降到 0.076，重甲对重甲落马率从 40% 降到 15%，得分基本不变。
- 候选包 v0.4.48-c1（PCK 0C6B1DF8…），旧包保留。
- 认领全部释放，改动未提交。详见 handoffs/2026-11-13-FEEL-095-Claude.md。

FEEL-094 / Claude / 2026-11-13：用户反馈马衣上照搬了盾牌图案，而且画成了盾形；要求乱动（频繁改姿态、甩枪、换盾、拉缰踢马）更容易重心不稳和落马，并在动作上表现出来；改完后用新数值重新测试（测试时限 30 分钟）。基线 62f277c + 未提交 ART-090、ANIM-091、LEVEL-092、FEEL-093（同为 Claude）。认领：tools/caparison_v066.gd 与重新烘焙的 caparison066 资源；core/joust_match.gd（重心不稳）；visual/rider_view.gd、visual/horse_gait.gd；battle.gd 与 ui/combat_report.gd（提示）；新 tests/*094*；版本、导出、候选入口与文档。默认后台、内存保护、隔离 QA；改动不提交，交 Codex 审核。

FEEL-094交出（2026-11-13）：马衣改为整块布纹（不再贴盾形纹章，45 张重新烘焙），乱动累积重心不稳（降低落马门槛、增加平衡损失，躯干晃动、颠鞍、甩腿、马甩头，HUD 与战报提示）。候选包 v0.4.47-c1（PCK 213123CC…），用 Play-Claude-Candidate.cmd 启动；旧候选包保留，Play-Latest 未改。全部认领释放，改动未提交。见 handoffs/2026-11-13-FEEL-094-Claude.md。

FEEL-094 追加（2026-11-13，用户同意追查）：查明第 1、10 关变难的原因，并做针对性修正。认领：core/campaign.gd、core/joust_match.gd（新增 QA 用的 `unsteady_scale`）、新 tests/test_level_diag094.gd、test_parse065、版本、导出与候选入口（0.4.47-c2）、文档。
- 结论：与重心不稳无关。原因是 FEEL-093 的数值下，第一章的强韧枪一击正中胸腹，刚好越过新手套装的落马门槛。
- 修改：第一章对手改用长杆枪。
- 交出：候选包 v0.4.47-c2（PCK 0662812A…），c1 保留；认领全部释放，改动未提交。详情见 FEEL-094 交接文档的“追加”一节。

FEEL-093 / Claude / 2026-11-13：用户反馈盾牌花纹太少；伤害偏低，几乎见不到击落下马，全被格挡或盔甲挡住，要求改数值；马腿摆动不自然（快—在后方停一下—再快到前方）。基线 62f277c + 未提交 ART-090、ANIM-091、LEVEL-092（同为 Claude）。认领：visual/{heraldry,shield_art,horse_gait,rider_view}.gd；core/joust_match.gd（伤害、冲击、平衡数值）；core/catalogue.gd（新纹章数据加载）；新 data/crests_v093.json；tools/{battle_sprites_v090,caparison_v066}.gd 与重新烘焙的 battle090/caparison066 资源；新 tests/*093*；版本、导出、候选入口与文档。默认后台、内存保护、隔离 QA；改动不提交，交 Codex 审核。

FEEL-093交出（2026-11-13）：12 种纹章（新增 8 种）与盾面暗纹、击落下马数值（TUNING 表，旧值 TUNING_V092 保留）、马腿摆动时序。候选包 v0.4.46-c1（PCK 139A2FAE…），用 Play-Claude-Candidate.cmd 启动；旧候选包保留，Play-Latest 未改。全部认领释放，改动未提交。见 handoffs/2026-11-13-FEEL-093-Claude.md。

LEVEL-092 / Claude / 2026-11-12：用户要求加 80 个关卡，过关得银币；敌人装甲组合、难度与意识各不相同；现在的“正规骑士”AI 太难。基线 62f277c + 未提交 ART-090、ANIM-091（同为 Claude）。认领：新 core/campaign.gd；core/opponent_ai.gd（连续难度参数、正规档放缓）；core/game_state.gd（关卡进度、奖励、存档字段）；battle.gd（关卡对手与 AI 配置）；main.gd（关卡页、结算）；新 tests/*092*；版本、导出、候选入口与文档。默认后台、内存保护、隔离 QA；改动不提交，交 Codex 审核。

LEVEL-092交出（2026-11-12）：80 关卡挑战（关卡页、解锁、过关银币）、7 种对手原型装备组合、AI 连续难度参数、“正规骑士”放缓。候选包 v0.4.45-c1（PCK 3DD2A5CA…），用 Play-Claude-Candidate.cmd 启动；.43-c1、.44-c1 保留，Play-Latest 未改。全部认领释放，改动未提交。见 handoffs/2026-11-12-LEVEL-092-Claude.md。

ANIM-091 / Claude / 2026-11-12：用户反馈马匹动作僵硬像平移、马腿与马身匹配别扭；加速减速只有腿快慢，马和人都没反馈；要求更精细的人马动作和更真实有趣的反馈。基线 62f277c + 未提交 ART-090（同为 Claude）。认领：visual/{horse_gait,rider_view,impact_fx}.gd；core/joust_match.gd（仅新增骑手座位惯性弹簧，不改伤害与计分）；battle.gd（仅蹄尘调用）；新 tests/*091*；版本、导出、候选入口与文档。默认后台、内存保护、隔离 QA；改动不提交，交 Codex 审核。

ANIM-091交出（2026-11-12）：马匹画面层动作（绕马鞍点起伏、加速后坐、减速坐下、头颈尾、站立小动作）、骑手座位惯性（规则共享，头部最多偏移约 9.6 单位）、马刺后踢、扬尘与缰绳。候选包 v0.4.44-c1（PCK 61806C3B…），用 Play-Claude-Candidate.cmd 启动；.43-c1 保留，Play-Latest 未改。全部认领释放，改动未提交。见 handoffs/2026-11-12-ANIM-091-Claude.md。

ART-090 / Claude / 2026-11-12：用户反馈比赛中盔甲花纹、罩袍纹章看不清；铁桶盔仍太宽；要求不同头盔影响视线；骑枪彼此看不出区别、希望画质更好（参考 Bloody Bastards：同为像素风但武器图案可辨）。基线 62f277c（读 .git 引用；Codex PERF-088 已推送，工作区仅其三份历史差异）。认领：新 tools/battle_sprites_v090.gd 与 assets/art/battle090/；visual/{equipment_art,rider_view,head_fit,lance_art,heraldry}.gd；core/{catalogue,opponent_ai}.gd（头盔视野数据、AI 反应）；battle.gd（视野遮罩）；main.gd（详情文字、版本）；新 data/helmet_vision_v090.json；新 tests/*090*；版本、导出、入口与文档。默认后台、内存保护、隔离 QA；改动不提交，交 Codex 审核。

ART-090交出（2026-11-12）：比赛用精灵（24 盔甲 + 40 罩袍纹章变体 + 24 头盔）、大盔收窄、头盔视野（玩家视缝、AI 延迟、设置开关）、骑枪新画法。候选包 v0.4.43-c1（PCK A06B99D2…），用 Play-Claude-Candidate.cmd 启动；Play-Latest 未改。全部认领释放，改动未提交；正式打包需提交后由 Codex 执行。见 handoffs/2026-11-12-ART-090-Claude.md 与 ART090_REVIEW.md。

PERF-088 交付（2026-11-12，纽约）：当前v0.4.42-r2，运行源码c1e5f0acd7914cf30ca6b76e6a8e9daa75016b65，基线3b6b04d。同机首次入场最长62.172→25.458ms、后续最高41.316→19.124ms，完整准备约0.1秒；准备取消/最小化/暂停及12次重开通过。四马皮双向加减速、头胸/双向盾心反馈、声音预算、实际包重甲比赛、中文空格路径解压与七步练习已后台复验。重甲180秒平均59.711FPS，另120秒带诊断58.028FPS；仍有43–48ms少量长帧，不是锁60。最终画面QA峰值734.3MiB，所有原保护不变；无OS接管/真人试玩/硬件听感结论。根Play-Latest已指向.42-r2，旧包保留；独立ZIP已生成，GitHub只推源码/文档。详见PERF-088交接与PERF088_REVIEW/EVIDENCE。交付42dfdc365be007903f142929aa61c25589849a08已推送origin codex/v0.4并以ls-remote核对；本回执单独提交，接手仍以实际HEAD为准，以下旧交付按原日期保留。

最新交出：COMM-087 / 2026-11-11 07:14:13 UTC / v0.4.41-r6。运行eb6074c，最后交接/入口提交随后同步；本轮全部文件占用已释放，下方COMM-087认领是历史记录。独立ZIP与分发/可靠性工程门槛完成，售前真人体验及跨机未验收。下一步优先新玩家具体体验、第二台机器、首次对局约70ms尖峰；历史23FPS/旧偶发绘图问题不再当作当前未修状态。详细状态以HANDOFF与COMM087最终交接为准。


最新交出 **PERF-083 / v0.4.37**：运行2307329/effe298，生产代码与临时诊断编辑已释放；模型等价、实际包菜单、连续比赛及最小化/恢复有证据。常规装备约59.85FPS、后期重装约52.42FPS，未减画质/动作或放松保护。下一轮优先捕获实战偶发多边形告警的实际GPU顶点，再量重装/马衣和切场景尖峰；不能宣称全装备稳定60。详见PERF083_REVIEW与本轮交接。以下旧“最新”和队列为历史。

最新交出 **QA-082 / v0.4.36-r4**：本轮UI、计算优化、测试与版本文件全部释放。基线b5d610b；性能73afced、界面6183afc、最后轮提示0837c9e、诊断cea1179、发布入口4643d5a。后台最终包菜单/焦点/保存/结算/两场比赛通过；切页退出警告已定位并修正旧QA关闭方式，原节奏复验无警告。完整范围见QA082_REVIEW与QA-082交接。下方旧“最新”和认领记录为历史，不代表仍占用。

后续优先队列（未认领）：受保护条件下实际渲染性能（目前约23fps）；FEEL-075偶发多边形告警的有界可回放定位；带变招防守的速度/装备策略比较；按用户反馈再确认自然步态和材质撞击听感。保留500MiB系统余量及所有其他保护，默认后台。没有把真人或历史40GB问题记为已清零。

RULE-076交出（2026-11-09）：规则确认与实现完成，c9f5f0c / v0.4.31，后台实际包复验通过，全部认领释放。实战规则不再待选择；真人平衡、FEEL-075单次绘图告警及流畅度仍待继续。最新入口以RULE-076为准，以下认领与FEEL-075状态保留历史。

RULE-076 / Codex / 2026-11-09：用户已确认实战有效重击可一击结束、擦碰或头盔抵挡仍可存活；基线93476cde04426d2997c2554c8b949b62a1802cd4，远程相同。认领core/joust_match.gd、必要visual/combat_cues.gd与battle.gd、tests/*076*、版本/导出/启动器、DESIGN_DECISIONS及本轮审查/交接/状态记录。竞技场旧计分/非致死保持；后台保护验证，旧包/正式档/既有rules_v045差异保留。

最新交付（2026-11-09）：FEEL-075 / v0.4.30-r2，运行1013429，文件已释放。优先待办：定位单次多边形三角剖分告警（package-match01），然后确认用户对自然步态/材质音的实际体验；实战致命规则尚未确认。最新交接与审查为FEEL-075，以下旧抬头和认领均保留历史。

最后整理：2026-11-05（Claude DOC-062）。当前交付为FEEL-061/v0.4.21，Codex文件已全部释放；当前占用只有DOC-062的文档，见本页末条。本页认领段按时间顺序追加，以末尾最新条目为准。以下为2026-11-02原抬头，保留为历史：DEV-057接触传力与落马返工已完成，额外找错21:46:11–22:17:42 UTC；独立v0.4.17-r3，运行4ef9bd8。实际包末帧/ZIP/QA验证完成，生产/测试全部释放，root仅收尾提交推送。本轮桌面接口Transport closed，不能沿用QA-054B的OS证据充当本轮试玩。第四阶段运动甲声仍未启动。

当前版本分支为 `codex/v0.4`。同版本的修复、同一／相近功能继续在该分支提交 commit；大的结构性改动形成新版本时再创建新的版本分支。不按每个小任务新建分支。

## 当前文件占用

2026-12-03 EXPERIENCE-122：以页首本轮交付状态为准。当前分支为codex/v0.5；下方DEV-113及更早的“仍持有”文字是历史过程，不能当作当前锁。该阶段后续受力修复未认领；本轮文档提交后无本轮活动占用。

DEV-113 / Codex：仍持有页首列明的生产、测试、文案和发布文件，正在验证实际 v0.4.60-c4 包；19 项基础/流程门及前三种持续配置已通过，剩余配置和最终正式档核对继续。最终交出后才释放，下方旧任务的释放记录不适用于本轮。

DELIVERY-107–111 / Codex：全部阶段与额外一小时已完成，本轮文件全部释放；无运行中的引擎。下面均是历史占用记录，不能作为仍被占用的依据。

ANIM-105 / Codex：四小时开发与实包检查完成，页首本轮文件认领全部释放；以下BALANCE-103及更早段落均为历史认领，已由各自交出记录释放，不应当作仍在开发的文件锁。

BALANCE-103 / 2026-11-17 / Codex：基线c7028aa，独占campaign.gd/opponent_ai.gd、tests/*103.gd、test_parse065.gd、必要课目测试test_lesson_scene102.gd、版本/导出/入口与本轮交接记录；详见页首。其余下列记录保留历史状态。

INC-059：Windows 两次系统卡死。11月3日纽约时间 09:44 与 14:56 的 Resource-Exhaustion-Detector 2004 指向 LanceAndLaurel.exe，分别约 40.8 GB 与 40.3 GB 虚拟内存，随后均有异常重启。上午 desktop04 隔离试玩日志停在主菜单。Codex 已停用 Play-Latest.cmd；暂缓游戏、引擎导入、导出及 DEV-058 发布。逐帧马匹网格更新是调查线索，尚未证实。恢复前先建立有系统级内存上限及超时的隔离运行，再定位分配来源并验证主菜单与实战内存稳定。【2026-11-05状态：保护器已建立，INC-059E修复不可呈现窗口持续绘制暴涨，Play-Latest已恢复并经Start-MemoryBound启动，现指v0.4.21；历史40GB全部原因仍未宣布根治。见本页INC-059E交出段。】

DEV-058验证扩展：motion056只持有新tests/test_feedback_v058.gd/.uid，继承原真实扫掠夹具，增加实际缩放差、逻辑像素震动/开关/暂停/双击稳定性和HUD/挂点观察；root继续独占引擎。其他代理不改生产。

DEV-058 / 2026-11-02 23:15:46 UTC：用户试玩.17后要求对冲瞬间更明显减速、镜头放大、撞击和震动。基线c3517a0，沿用codex/v0.4，拟独立v0.4.18。root认领battle.gd、visual/exchange_director.gd、必要impact_fx.gd及版本/导出/启动器/设计交接文档；timing056仅只读并写V058_INDEPENDENT_REVIEW，sound056仅只读并写V058_FEEL_REVIEW。root串行引擎/QA与桌面，保留正式档/旧包及Claude五项既有差异。目标强化实际命中后的时序与镜头，不加伤害，不瞬移枪盾，不重写已修落马。没有本轮额外时间额度要求。

DEV-057交出：motion056/sound056/timing056生产全部释放，以下认领段为历史。root完成最终文档/启动器/提交后释放本轮全部文件。具体修改、验证类型和下一步见DEV-057交接。

DEV-057后置极限检查补充：r2实际包24组姿态有3组低盾右向落地被长盾撑胸；motion056认领原fallen_rider/test_fall修复上肢地面可达候选，不放宽关节/骨长/支撑阈值。源码stress02及fall05通过后冻结，最终独立导出.17-r3，首包/r2保留。root继续独占最终包验证、启动器和交接。

DEV-057后置审查修复：motion056重新持有fallen_rider及其test，删除未参与靴贴片绘制的独立脚踝角，使foot地面包络跟随实际shin/靴朝向；不新造分件。首导出.17保留为候选，最终另导.17-r2。root负责导出路径更新与复验。

DEV-057后置专项从21:46:11 UTC至至少22:16:11 UTC：生产c51af0f已冻结待实际包复验；sound056仅新增tests/test_extreme_pose_v057.gd/.uid及自己的review，用真实渲染复核极限俯仰受击后柄和detached颈桥。motion056/timing056仅独立只读代码/图像审查。root持有最后导出、必要修复及文档，所有引擎串行。

DEV-057验证扩展：sound056另持有新tests/test_timing_v057.gd/.uid，保留旧v049测试，按contact先加载再冻结的新合约复用暂停/重开/30/60/120Hz限速及扫掠落空验证；root继续独占引擎。motion056优先修实际截图发现的单靴撑高躯干落地问题；不能以旧最下点不穿地断言当自然平躺通过。

DEV-057 / 2026-11-02 20:16:52 UTC：用户试玩.16后仍认为对冲软、死亡僵硬，要求按实际命中部位传递冲力及关节动作，完成后另计30分钟审查修复；主实现未另设截止。基线7fe878f，既有Claude/历史五项差异继续保留。root持有battle.gd、core/joust_match.gd（仅必要事件/受击状态）、visual/exchange_director.gd、impact_fx.gd、必要版本/导出/启动器及DEV-057设计/协作记录。motion056持有visual/fallen_rider.gd、新tests/test_fall_v057.gd/.uid和V057_FALL_REVIEW.md；sound056持有visual/rider_view.gd、必要lance_art.gd及新tests/test_reaction_v057.gd/.uid与V057_REACTION_REVIEW.md；timing056只读诊断碰撞/演出并持有新tests/test_impact_v057.gd/.uid和V057_INDEPENDENT_REVIEW.md。所有引擎/QA存档/桌面由root独占串行；不改正式档、旧包，不重写玩法或添加肢解。目标独立v0.4.17，同codex/v0.4；功能完成后单独记录后置30分钟开始/结束。

DEV-056完成：root、motion056、timing056、sound056所有生产、QA和审查文件已释放；root仅处理交付提交/推送。v0.4.16及ZIP实际包通过，正式档/旧包保留。后续优先补实际OS长按与人耳听感；不把自动运行当作玩家认可。以下DEV-056认领段保留为历史，不代表仍占用。

DEV-056 / 2026-11-02 11:32:16 EST：用户启动两小时冲锋手感阶段（首轮至13:32:16 EST，关键问题可延长，提前完成继续有依据试玩/审查/修复）。基线11b9b1c，现有Claude文档与rules_v045改动归属沿用并保留。root认领core/joust_match.gd、visual/horse_gait.gd、rider_view.gd、battle.gd、exchange_director.gd、impact_fx.gd及必要main版本入口、project/export/Play-Latest、设计与交接文档；不重写已验头颈与枪层。子代理sound056只持有visual/sound_bank.gd、新assets/audio/impact_v056/、相关生成工具/test_impact_audio_v056.gd/.uid和V056_AUDIO_REVIEW；motion056只读动作诊断及新test_charge_motion_v056.gd/.uid、V056_MOTION_REVIEW；timing056只读时间/镜头/输入审查及新test_exchange_v056.gd/.uid、V056_TIMING_REVIEW。引擎/桌面由root独占串行，隔离QA档。目标独立v0.4.16，同codex/v0.4分支，保护正式档与.15-r2。

DEV-056审查扩展 / 12:12 EST：motion056新增持有tests/test_terminal_pose_v056.gd/.uid，检查结果页冻结时骑手/马体步态标志不一致；root只在battle.gd作最小修复。sound056新增持有tests/test_contact_mix_v056.gd/.uid，录制隔离进程实际混音做峰值与材质预览。原桌面接口Transport closed，重试与重置失败，尚无本轮OS输入证据；不以自动渲染代替手动试玩。

DEV-056落马图像复核 / 12:12 EST：timing056新增tests/test_fall_layers_v056.gd/.uid，检查本轮实际接触图中近腿突然被马腹遮挡的同z绘制顺序；root仍只修改battle.gd场景排序，不扩大物理或死亡规则。

DEV-056整段对冲观察：timing056新增tests/test_full_charge_v056.gd/.uid，由真实Battle正常process/physics从倒计时到接触/交错运行，引擎派发一次按住/松开/再按住及盾位输入，补1900→1200镜头转场和连续帧证据；root串行引擎与最终包复验。

QA-054B完成：root、manual_pose055及fit_audit055文件全部释放，仅收尾提交/推送。最终.15-r2包含7e7686a与a6accff，源码/实际包四张枪层图一致，头部接触/落马、解压双模式及9图、实际OS暂停关闭干净。正式档和.14旧包保持原SHA。以下QA-054B段为认领历史，不代表仍占用；未声明全部外观或实战持续按键极限俯仰已验。

QA-054B / 2026-10-30 23:00 EDT：用户要求实际桌面手动换盔/左右/俯仰检查，完成后另做至少10分钟找错，发现问题继续修复不因10分钟结束而遗留。基线be84a03，实际包v0.4.14。root认领本轮桌面观察脚本/日志、必要character_face/head_fit/rider_view/fit数据修复、版本导出及交接文档；manual_pose055只写test_head_manual_v055.gd/.uid与V055_POSE_TOOL.md，fit_audit055只读审查并写V055_INDEPENDENT_REVIEW.md。实际比赛OS操作与交互QA姿态查看器分开报告；root独占引擎和桌面，不注入按键冒充手动。正式档/旧包/既有Claude改动保留。十分钟起点在首轮手动验证完成后记录，不用准备时间抵扣。

QA-054B具体观察文件：root仅新增game/tests/test_desktop_v055.gd/.uid（复用旧v051初始化和只读输入记录，补本轮外观/方向/俯仰状态与F8截图），docs/development/logs/v055/、screenshots/v055/和V055_DESKTOP_PLAY.md；不改生产desktop_input_audit。

QA-054B修复扩展（23:15 EDT）：OS交互姿态发现最大后仰、枪角+.12时后柄双向穿脸。root新增认领game/scripts/visual/lance_art.gd，与rider_view.gd就地调整后柄/前段遮挡，不改物理枪位或动作限速。manual_pose055仅新增test_lance_layer_v055.gd/.uid及V055_LAYER_QA.md，不跑引擎。拟独立v0.4.15修复包；.14保留。

QA-054B退出警告排查（23:28 EDT）：十分钟专项结束时发现比赛后退出泄漏，verbose证实AudioStreamWAV/PlaybackWAV，非脸部/模型。root新增认领tests/test_audio_exit_v055.gd/.uid及必要sound_bank.gd/battle.gd生命周期修复；先最小复现与定位，原有stop_all保留，不盲目删除资源。独立审查仍只读。

DEV-054完成：root与两位独立审查者全部文件释放，root仅收尾提交推送。新版.14实际包10张头像/选项图与源码SHA完全相同；最小化GPU自动QA，不代表OS输入或用户满意。既有Claude改动、正式档及.13旧包保留。下面为认领历史。

DEV-054 / 2026-10-30 22:40 EDT：用户否定自建像素脸五官与表情，基线aa753bc。root认领game/scripts/visual/character_face.gd、必要head_fit.gd适配、版本/导出/启动器与本任务设计/交接记录；face_art054只读美术并写V054_ART_REVIEW.md，face_qa054仅写test_face_design_v054.gd/.uid及V054_QA_REVIEW.md。现有脸型/肤色/眉毛/胡须/瞳色索引保持，改五官簇、三分之四比例和颌面层次，以实际自建UI、无须骑手双向戴盔和正常显示尺寸审图。root独占引擎串行隔离QA；旧包/正式档/既有Claude改动保留。此轮不开展后续加速或声音。

DEV-054补充：root认领main.gd的CharacterFaceCanvas调用，独立draw_portrait只在自建头像补短颈与胸肩，骑乘/旧备用头部不接入。QA脚本已由face_qa054交回，root改其sheet直接复用生产CharacterFaceCanvas，避免复制绘制调用或遗漏头像衣领。

DEV-053完成：所有生产/QA/审查文件已交回并释放，root仅作最终提交推送。独立v0.4.13源码dfde0ec；两反馈组合无须前后对照、全套/高领/深肤色、实际包头部命中与落马、ZIP双模式已验。旧.12与正式档保留；玩家对新版满意度未验收。下次加速/音效两小时没有启动。下方为认领历史。

DEV-053 / 2026-10-30 22:06:54–22:51:54 EDT：用户否定v0.4.12头颈佩戴观感，45分钟专项返工。基线25a2a04。root认领head_fit.gd、character_face.gd、rider_view.gd、equipment_fit_v052.json、必要装备佩戴元数据/素材、版本导出启动器、设计与交接文档；head_art_review053只读审查并写V053_ART_REVIEW.md；head_qa053仅写test_head_wear_v053.gd及.uid、V053_QA_NOTES.md。引擎由root串行。以用户两图实际尺寸/特写比例与自然接缝为验收，alpha连通不作为美术通过。保护既有Claude文档/正式档/旧包；拟独立v0.4.13，同分支。加速/音效不在本轮。

DEV-053范围补充：root同步fallen_rider.gd的视觉头框到领口水平偏移，并修受击时领口覆绘顶点；head_qa053新增独立V053_CODE_REVIEW.md、无须深肤色高领夹具，现脚本及审查已交回root。生产与引擎仍只有root操作。

DEV-053动态补验：head_qa053仅认领新test_head_contacts_v053.gd及.uid，复用旧生产接触夹具检查英/法/德0号头盔双向真实头部命中与落马；root独占实际EXE运行。针对本轮缩盔和头部小幅对中风险，不扩大玩法。

DEV-052完成：生产与QA修改已完成，所有文件释放。运行3a0487f、QA08e7f5b、日志ac1ab98已push且远程SHA核对；24头盔及脸/颈/领口注册、落马头框同步，最终源码与实际PCK渲染一致，ZIP解压双模式三轮及9张截图完成。正式档与.11旧包不变；本轮无OS输入或真人听音。下次两小时必须等用户启动，不因今晚提前完成而自动用掉。以下认领段保留为责任历史。

DEV-052 / 2026-10-30 21:10:40 EDT至22:40:40 EDT：Codex负责今晚90分钟头盔/头颈/胸甲适配。基线b8adf017；认领game/scripts/visual/{rider_view,equipment_art,character_face}.gd、必要新head_fit.gd及data/equipment_fit_v052.json、tests/*v052*、版本/导出/启动器和DEV-052设计/验证/交接文档。先定位固定头框与实际素材挂点差异，在原渲染链改进；仅在确有需要时扩展位图资源。保留Claude既有未提交文档与旧QA结果。加速颠簸/撞击声音和镜头留待下次用户启动两小时，本轮不改。所有引擎验证由Codex串行，隔离QA，拟独立v0.4.12，同分支codex/v0.4。

DEV-052范围补充：fallen_rider.gd仅同步视觉落地轮廓到新头盔佩戴尺寸，避免继续用固定旧头框；不改KO/死亡或玩法碰撞。代码与测试仍由Codex单独持有。

QA-051B补验已交出：desktop03–06完成购装/读档/三种模式结算/暂停继续重开/设置重启与保存退出，观察日志及QA独立复核，游戏已关闭。没有确认新生产阻断；持续OS长按/听感/真人保留未验。发布包未改，所有本任务文件释放。以下是认领与中断历史，不代表仍占用。

QA-051B最终补验（2026-10-30 EDT，基线8f4c068）：用户在物理Esc中断后重新明确“继续验证”“你继续进行测试”。root继续占用desktop03/04/05/06证据、V051_DESKTOP_PLAY、QA-051B交接及PROJECT_STATE/WORK_LOG的本任务条目；desktop_audit仅只读核对日志。仅补桌面操作和文档，不修改游戏代码/美术/正式存档，不重导旧包。

QA-051B续测：用户明确回复“可以，继续并恢复窗口”。root接续原QA档，认领本次desktop03/04日志、V051_DESKTOP_PLAY及QA-051B交接/现状/记录；仅原生桌面验证，生产代码/素材不改。旧窗口已自然退出，使用--resume-qa重新打开同一QA档。

QA-051B / 2026-10-30 21:02 UTC：已完成原生鼠标购盔/装备/历史滚动/槽1保存，窗口被最小化且连续用户输入后停止前台操作，等待桌面可用回复。基线05bb448，修改仅test_desktop_v051.gd的隔离QA初始化/重载与验证文档/日志；生产功能未改。desktop_audit独立只读核对QA档与槽1一致。文件释放，后续继续同次QA档，不把未完成对冲记通过。

DEV-051完成：全部文件已释放。运行22c8104与QA/交接4b37a61已推送核对，独立.11实际包/解压双模式/26例真实接触已验。OS仅菜单观察，物理Esc后停止；真人与完整OS流程未验。下面认领段落保留为本轮责任历史。

DEV-051 / 第三阶段（2026-10-29 EDT，03:19:37 UTC开始）：基线7c727b2；root负责catalogue/equipment数据、equipment_art/rider_view/character_face及必要UI/存档挂点、版本/导出/启动器、专项测试和协作文档。motion_review仅负责新增docs/research/V051_EN_FR.md；motion_qa仅负责新增docs/research/V051_DE_IT.md；appearance048负责新pixel_v051/art_sources/v051素材与来源元数据（先诊断/等考据简报），不得改共享渲染器。引擎仅root串行QA。保留既有Claude脏文件；同版本codex/v0.4，拟独立v0.4.11。阶段四运动甲片声不在本轮。

DEV-051范围细分补充：motion_review可写新game/data/history_v051_en_fr.json，motion_qa可写history_v051_de_it.json（仅考据/命名/材质/图ID，不改旧数值）；root额外认领新visual/lance_art.gd及lance_shard、impact_fx和Battle仅武器碎片外观传递，保持碰撞/伤害不变。

DEV-051批量素材归属（首组已引擎验证）：appearance048负责pixel_v051/eng_*及fr_helmet_3的PNG/JSON，motion_review负责fr_*其余11件，motion_qa负责de_*12件，root负责it_*12件；各自同时持有art_sources/v051同ID的源图、提示与来源记录。总equipment_art_v051.json及game/tools/build_equipment_manifest_v051.py仅root合并，Godot仅root运行。EN/FR及DE/IT研究文档、24条覆盖JSON均已交回root。工具悬挂不算开发验证时长。

DEV-051审查归属：全部48件首稿交回root。motion_qa已交回V051_CODE_REVIEW；motion_review持有V051_HISTORY_REVIEW并仅修de_helmet_3独立护颏素材/JSON/source02；appearance048仅写V051_EXPERIENCE_REVIEW。root修复代码审查问题、开放脸孔注册与动态验收，不覆盖审查者仍持有的文件。

DEV-051验收补充：motion_qa仅持有新tests/test_equipment_battle_v051.gd；poses专项已交回root运行。appearance048只读新姿态图并更新体验审查。历史审查及de_helmet_3新稿已交回root；root负责最终导出、实际包专项与OS桌面验证。

DEV-051最终接手：motion_qa状态pending_init后已中断，root接手其已保存的test_equipment_battle_v051.gd作静态审查、运行和必要夹具修复。48件实际包加载/购装/读档已通过；OS工具收到物理Esc，本轮不再桌面操作，未做的OS验证如实留空。

DEV-050实施归属记录：root负责fallen_rider、生产镜头/血腥同步与导出；motion_review交回sound_bank、39 WAV/import、audio及camera测试；appearance048交回整马素材、fall-scene与血腥切换测试；motion_qa交回horse_gait、anatomy/catalogue、V050_HORSE_REVIEW及V050_VALIDATION。所有子任务已释放；root只做最终交接/提交收尾，不继续功能扩张。所有引擎由root串行运行，正式玩家档不使用。

| 负责人 | 任务 | 占用文件 | 状态 |
| --- | --- | --- | --- |
| 已释放 | PERF-083：定位帧率瓶颈，先30再60，改善主菜单 | main.gd、ui/home_camp.gd、tests/*083*、版本/导出/入口；其余曾认领美术/动作文件未作生产修改 | 基线02e3de3，.37交付，常规约59.85/重装约52.42FPS；规则/界面/连续比赛/最小化验证见审查。全部保护与原rules_v045保留 |
| 已释放 | PERF-083诊断后扩展 | core/game_state.gd、core/joust_match.gd | 显示同步开关和同tick锚点复用已提交；22067步完全等价，120Hz/形状/枪盾移动保持 |
| 已释放 | PERF-083绘图告警复现追查 | visual/{head_fit,lance_art,shield_art,rider_arm_art,impact_fx,hit_zone_overlay,rider_view}.gd、ui/home_camp.gd；临时visual/probe_dispatch083.gd/.uid | 告警未定位；8个临时插桩文件已按快照逐字节恢复，临时helper及UID删除。独立probe包4场未复现；正式.37包不含探针。保留原失败，不跳绘掩盖 |
| Codex | QA-082：排错、UI与同输出优化 | main.gd、battle.gd、ui/{ui_factory,combat_report}.gd、visual/{horse_gait,rider_view,horse_skin}.gd、tests/*082*、test_memory_windows_inc059.gd、版本/启动器/QA082与交接文档 | 已完成并释放；实际发布v0.4.36-r4，验证范围和剩余项见本页顶部及交接 |
| Codex | DEV-050：两阶段已完成，生产文件已释放；仅交接收尾 | battle、visual/{rider_view,impact_fx,horse_skin,horse_art,horse_gait,exchange_director,fallen_rider,sound_bank}、39音效及新整马素材、版本/导出/启动器、tests/*v050*及设计/协作/验证文档 | a4398d5→75153c4运行代码已推送；独立v0.4.10、30局、实际包/解压包/OS验证见交接。后置QA 02:43:17–03:13:17 UTC，结果单独记。旧包/正式档/Claude改动保留；第三四阶段未实施。 |
| Codex | REQ-050：需求整理完成，文件释放；实施待用户启动 | docs/requirements/IMPACT_FALL_HORSE_TWO_PHASES.md；DESIGN_DECISIONS.md；docs/collaboration/{TASK_BOARD,PROJECT_STATE,WORK_LOG}.md；handoffs/2026-10-29-REQ-050-Codex.md | 基线80ee402，2026-10-29；仅文档与静态核对，没有开发时长授权。不改代码/素材，不导出、不运行游戏。两阶段分别是撞击/完整落马、整马形体/步态；详见REQ-050交接。 |
| Codex | DEV-049：开发/试玩观察/审查完成，全部文件释放 | visual/{rider_view,horse_skin,exchange_director,impact_fx,sound_bank}.gd、mounted_pixel.gdshader、battle、main版本、core/desktop_input_audit、project/export/Play-Latest、pixel_v049/art_sources及来源、tests/*v049*、设计与协作文档 | 基线c2078b6→8c91088运行代码，ce06849与8c91088已推送核对；4.5小时上限内提前完成。独立v0.4.9实包专项/两模式/OS菜单调枪换盾暂停重开、ZIP解压启动通过；枪盾有限速、QA隔离、旧包/Claude既有改动保留。真人/持续OS长按未验收，见DEV-049交接。 |
| Codex | DEV-048：已完成，全部文件释放 | rider_view、core/character_appearance、visual/character_face、game_state、main、版本/导出/启动器、tests/*v048*及本轮证据和协作文档 | 基线a76a9df→ff8f85b运行代码，独立v0.4.8。实际EXE外观与双模式通过；解压Windows包以OS鼠标完成修改/保存/重开/取消/退出。保留旧档、枪盾限速、旧包和Claude改动。详情见DEV-048交接。 |
| Codex | DEV-047：已完成，全部文件已释放 | rider_view、rider_arm_art、新pixel_v047、battle、main、project/export、Play-Latest、tests/*v047*、协作文档与最终归档证据 | 基线fe94f9b→658b4c9运行代码；codex/v0.4，独立v0.4.7-r3。实包/OS/Windows及源码验包完成，91b7d63已推送核对，最后验包回执见HEAD；枪盾限速保留，马体/打击大修留下一次4.5小时，未自动开始。 |
| Codex | DEV-046：开发与验证完成，文件已释放 | 主负责人：game/scripts/visual/{horse_gait,horse_art,rider_view,sound_bank,impact_fx}.gd，core/joust_match.gd，battle.gd，main.gd，project.godot，export_presets.cfg，Play-Latest.cmd；game/tests/*v046*；DESIGN_DECISIONS.md；docs/collaboration/{TASK_BOARD,PROJECT_STATE,WORK_LOG}.md、handoffs/*046*；docs/development/*046*。motion_review只读研究与审查；motion_qa仅新test_motion_showcase_v046.gd及uid，须串行QA | 基线c255844，codex/v0.4。2026-10-28 22:44:33 UTC开始，2026-10-29 01:14:33 UTC截止。既有Claude文档与历史未跟踪证据保留。先改善已有结构，不重写玩法。 |
| Codex | DEV-045：已完成，文件已释放 | 主负责人：visual/{horse_gait,rider_view,horse_art}.gd、core/joust_match.gd、battle/main版本标识、project/export、Play-Latest、game/tests/test_*v045*、DESIGN_DECISIONS、协作与v045证据文档；子代理motion_review只读，motion_qa仅test_motion_showcase_v045.gd及uid | 2026-10-28 21:13:39 UTC开始，22:13:39 UTC停止扩展；基线675f4ca，codex/v0.4。既有Claude文档差异归属已知并保留；在原动作代码上修，不重写玩法。 |
| Codex | DEV-044：已完成，文件已释放 | game/scripts/{battle,main}.gd；core/{joust_match,opponent_ai,desktop_input_audit,game_state}.gd；visual/{horse_gait,horse_art,rider_view,impact_fx,sound_bank}.gd；game/tests/*044*；game/project.godot、export_presets.cfg；Play-Latest.cmd；DESIGN_DECISIONS.md；docs/collaboration/{TASK_BOARD,PROJECT_STATE,WORK_LOG}.md；handoffs/*044*；docs/development/*044*；新动作资产与来源（如需） | 2026-10-27 23:44:45 UTC开始，至2026-10-28 01:44:45 UTC；基线6ee235e，codex/v0.4。按住催马／松手减速替换旧点按缓冲，四步态及过渡和身体多部位随动，双臂对称骨长与左右职责。Claude既有文件保留。 |
| Codex | DEV-043 / R2：已完成，文件已释放 | 本轮登记的游戏源码、测试、启动器与协作文档，详见DEV-043交接 | 两小时上限内完成；最终运行dad3db7，源快照2f3a67d，独立v0.4.3-r2。两种ZIP验包及实际EXE输入／存档／双模式通过；真人未验收，Claude既有差异保留。 |
| Codex | DEV-042：已完成，文件已释放 | 本轮登记的源码、数据、测试、启动器和DEV-042文档 | 2026-10-27 21:47 UTC完成；基线92d7e15。后置审查20:57–21:47，独立v0.4.2包及源码快照已验收。详见DEV-042交接和V042_REVIEW；Claude既有文档改动保留。 |

DEV-049文件细分补充：root新增visual/horse_skin.gd与mounted_pixel.gdshader用于连续马体蒙皮，现接手exchange_director.gd；motion_review仅修改visual/sound_bank.gd；appearance新增素材已释放、转只读复核；motion_qa独占新增tests/test_exchange_timing_v049.gd、test_exchange_scene_v049.gd、test_mount_seams_v049.gd及UID。所有引擎运行由root串行执行，子任务不得并发写QA档。

DEV-049桌面复核补充：root认领core/desktop_input_audit.gd，仅给隔离QA日志增加实际时间缩放、演出阶段与枪盾/镜头记录；不改变输入行为或正式存档。

DEV-049发布复核：root新增tests/test_desktop_v049.gd，沿用v047的无注入桌面观察器，改为独立v049 QA路径和新日志；只记录原生桌面操作。

DEV-049证据整理完成：motion_qa交回V049_VALIDATION及desktop-summary，root补入归档/发布回执；上方DEV-049各细分认领全部释放。历史过程保留，不代表仍有后台任务运行。

认领前登记任务 ID、负责人、文件、开始时间与基线 SHA。修改范围扩大时先更新占用。完成／暂停／交出时释放，并留下具体交接记录。此表不是技术锁；`battle.gd`、`main.gd`、规则模型和同一图集禁止两人各改一套后互相覆盖。审查者先只读，修复需协调文件负责人。

DEV-042范围补充：Codex同时负责新增`game/data/equipment_expansion.json`、`docs/development/EQUIPMENT_042.md`及新的QA脚本；保留旧装备ID以兼容收藏。

DEV-042运行审查补充：`game/scripts/visual/impact_fx.gd`由Codex负责，给落马身体和碎片接入分跑道地面及遮挡，防止新分层与旧单地面冲突。

DEV-042输入诊断补充：Codex负责`game/scripts/core/desktop_input_audit.gd`，记录QA窗口收到的物理／逻辑键码以区分桌面工具投递和游戏处理。

## 建议顺序与验收标准

用户在DEV-050后的明确顺序（仅登记，未启动）：

| 阶段 | 目标 | 验收边界 | 状态 |
| --- | --- | --- | --- |
| 第三阶段：装备素材 | 德国、英国、意大利、法国各6种头盔/6种胸甲；有区别的素材、头/胸防护值和具体年代/用途/考据；骑枪外观更丰富 | 共24头盔+24胸甲，不能同图仅换属性；腿甲只外观/花纹，不另算护甲，不新增腿伤；保留已有收藏ID/存档 | DEV-051完成，独立v0.4.11；文件释放，验证边界见交接 |
| 第四阶段：运动甲声 | 由实际步态、起伏/冲击和材质驱动甲片碰撞声 | 停动安静、强弱随运动、有限叠音预算；区别于DEV-050的真实命中音 | 尚未实施、无文件占用 |

当前玩家要求的AI难度、菜单存档与枪盾反馈由DEV-043实现；上一轮[REQ-042](../requirements/RIG_HORSE_EQUIPMENT_DRAFT.md)的人物、步态、双跑道与装备由DEV-042交付。下方列的是后续验收／维护，不覆盖用户新指示。

优先级表示建议顺序，不表示当前有阻塞启动的故障。状态分别注明实现与待验收范围，不能把建议当作已发生的验证。

| ID／顺序 | 问题与目标 | 范围／先读文件 | 具体完成标准 | 状态／负责人 |
| --- | --- | --- | --- |
| Codex | DEV-045：已完成，文件已释放 | 主负责人：visual/{horse_gait,rider_view,horse_art}.gd、core/joust_match.gd、battle/main版本标识、project/export、Play-Latest、game/tests/test_*v045*、DESIGN_DECISIONS、协作与v045证据文档；子代理motion_review只读，motion_qa仅test_motion_showcase_v045.gd及uid | 2026-10-28 21:13:39 UTC开始，22:13:39 UTC停止扩展；基线675f4ca，codex/v0.4。既有Claude文档差异归属已知并保留；在原动作代码上修，不重写玩法。 | --- |
| QA-01 / 1 | 收集 v0.4.3 真人手感，确认加速、命中和攻防是否可理解 | 最终v0.4.3包、输入诊断、V043_REVIEW；优先只记录，不先调数值 | 记录实际包PCK散列、显示缩放／窗口、左键点按与连续按住3秒、空格对照；15–30分钟体验中记录能否读盾、失败部位与下一局调整、慢动作开关体验。分清玩家原话与评审推断；无真人参与不能标完成 | 待认领／无 |
| AI-01 / 2 | 三档延迟AI已改，继续确认真人可读性与装备差异 | `battle.gd`、AI测试、策略基准 | 先复现并说明漏洞窗口；保留延迟观察／可见承诺，不用即时读输入或随机伤害掩盖；固定种子、同装备、交换双方条件对照；给出真人可读性证据。不能只追某个脚本目标胜率 | DEV-043代码与144局对照已完成；真人部分待认领 |
| FIX-01 / 2 | 定位部分测试／自动试玩退出时 ObjectDB 残留 | `main.gd`、`battle.gd`、FX／音频生命周期、已有日志 | 找到可重复退出路径和具体残留对象／引用；修复后相同退出、重开、暂停路径有前后日志。未定位时明确记录，不能从退出警告推断持续运行泄漏 | 短测试音频收尾与最终6场节点／进程采样已核对，未见增长；历史间歇路径若复现仍须定位 |
| ART-01 / 3 | 程序步态、旋转像素闪烁和挂点接缝影响质感 | 两个分件脚本、像素资产、像素美术Skill | 先做一套完整骑手＋马匹样张：左右双向、前25°／后45°、高低盾、断枪／受击；正常显示尺寸下双臂握持和盾清楚，裁切与挂点一致；再决定扩展其他套装。保留旧资产，记录AI生成／人工处理来源 | 待认领／无 |
| UX-01 / 3 | 命中与败北解释是否足以支持学习；练习是否仍枯燥 | 玩家体验Skill、评论研究、HUD／练习代码 | 用QA-01具体失败案例提出改动，说明玩家如何读懂盾位、接触部位和姿态代价；实际渲染后检查文字／遮挡；至少一个反馈循环有真人记录，不能靠提示数量或断言数证明好玩 | DEV-043三档盾控／颜色／菜单已完成；真人反馈闭环待认领 |
| ARCH-01 / 4 | `battle.gd` 和 `main.gd` 承担过多职责，协作冲突高 | 先根据前几项实际改动梳理接口 | 提出最小拆分方案与文件所有权，保持规则／渲染挂点和时钟边界；逐步迁移并跑相关回归，核对同种子结果和发布画面。大的结构重构应开启下一版本分支，不与普通调参混在同一提交 | 待认领／无 |
| HIST-01 / 4 | 扩充地区装备、马衣／马铠与纹章／印章；避免虚假历史标签 | 历史档案、资产简报、装备规划、catalogue与equipment数据 | 先选定小批具体物件，每件写年代／地区／用途／来源Sxx／哪些是游戏改编；设计与实装状态分开；新增物品可购买装备、双向挂点可读。不为四地区强行编造早期甲结构差异 | 待认领／无 |
| QA-02 / 5 | 其他Windows、DPI、帧率和真实触控未验收 | 发布包、UI状态和触控逻辑 | 记录机器／系统／DPI／输入设备／版本；覆盖菜单、冲锋、暂停、结果、保存重启；触控必须在实际设备验收。未具备设备时保持未验收 | 待认领／无 |

## 每个里程碑都要保留的核对

- 不改坏竞技场非致死、轮间新枪不治疗、实战可死亡与残柄跨轮、血腥设置不改变规则、同时命中和结算去重。
- 输入、时钟、碰撞或美术挂点有改动时，按 AGENTS 阅读对应 Skill，运行相关测试并查看实际渲染。证据分为规则模拟、引擎注入、OS桌面操作、真人试玩。
- 测试前检查 QA 路径，串行跑共享QA档；新日志／截图用新目录，保留旧失败。导出必须到独立版本目录，再对实际 EXE/PCK 复验。
- 完成后填写交接模板、更新现状、任务状态与开发记录，提交到当前版本分支。没有运行过的检查清楚写出。

## 暂不扩张的范围

联机、军团战、完整战役、肢解、永久伤残、真实付费、云存档不是当前任务。更多内容不能替代对现有加速、攻防与打击感的验收。若后续用户明确改变范围，在设计增补记下决定后再排期。

DEV-044：v0.4.4已导出，实际EXE四项专项/双模式九图完成；运行代码82b6027。停止功能扩展并释放文件。OS输入与真人、满血追头平衡未完成，详见DEV-044交接。


DEV-045范围补充：battle.gd离场步态/位移也由Codex认领，修终局1.4秒马匹高速直接静止的展示问题；模型结算不变。子代理motion_qa新建showcase/motion/transitions/support_rider v045测试，motion_review只读审查。

DEV-045后续审查：首个v0.4.5候选包保留。修两轮之间turn直接静止，改为规则暂停但实际跑出交锋区；终局跑出、地面投影随高度变化。最终另导出v0.4.5-r2，不覆盖候选。

DEV-045动作审查补充：确认小跑马背高度与承重反相，依据Rhodin2022/ClaytonSha2006修HEIGHTS采样+.21相位，骑手delayed_height同步，腿序与pitch不改。最终独立v0.4.5-r3；r2保留。

DEV-045完成：最终运行dc09976，v0.4.5-r3独立包五项专项、双模式九图及连续动作预览已验。停止扩展，生产文件释放；接下去仅归档/源码验包/提交推送。OS仅23ms按下抬起到达，真人长按待验；其他问题见DEV-045交接。


DEV-046完成：运行43a6058，独立v0.4.6-r3；r2五项实际EXE专项、r3双模式镜头/九图/连续预览/输入与集成、Windows ZIP解压实跑通过。原生桌面只验菜单/练习/暂停/重开，长按和真人手感未验收。文件释放；只剩源码归档与文档远程核对。近景HUD遮脚/命中横条遮下半身登记为后续构图P2，详见DEV-046交接。

INC-059修复认领：Codex负责Start-MemoryBound.ps1、Play-Latest.cmd、game/project.godot、export_presets.cfg、visual/horse_skin.gd、新内存QA和本次交接。先验证Job限制，再串行短时QA；禁止无界启动。
INC-059范围补充：Codex认领scripts/ui/ui_factory.gd、scripts/main.gd、tests/test_memory_inc059.gd；固定字体缓存/帧预算与Windows启动保护。
INC-059范围补充：equipment_art.gd及pixel_v051/*.png.import、字体import由Codex负责；装备运行纹理上限512，原图保留，缓存最多12项。
INC-059补充：equipment_art_v051.json添加原图尺寸，导入缩图后按比例保持裁切/挂点。
INC-059启动器范围补充：Play-Input-Diagnostic.cmd也改为受保护执行，关闭旧诊断脚本无界启动路径。

INC-059当前：防护与优化落地，独立memory2实际包四次往返验证；历史40GB根因仍开放P0，后续只能限额复现。生产文件本轮收尾后释放。详见2026-11-03-INC-059-Codex交接。

INC-059B / Codex接手2491ad9：继续定位40GB根因，手机内存预算考据。认领Start-MemoryBound.ps1、新内存隔离测试及INC059B报告；既有他人差异保留。系统事件新发现：上午进程创建到首次耗尽仅约111秒，下午约179秒，因此上一轮82–90秒测试不足以排除启动后延迟增长。

INC-059B暂停运行：只读检查约3.1GiB可用，保护器要求4GiB；用户释放内存后续240秒隔离。诊断工具代码已保存，Godot新夹具未验收，P0根因未解决。

INC-059B状态追加：240秒原版受限运行未复现；用户现要求仅静态排查，动态验证暂停，根因仍开放。

INC-059C / Codex / 基线01ec9fb：仅静态排查40GB与性能热点；认领visual/horse_skin.gd、visual/rider_view.gd、新静态资源审计脚本及INC059C交接文档。禁止运行Godot/游戏；不改动作曲线与规则。

INC-059C范围补充：battle.gd仅修_on_hoof_contact重复IK计算；tools/audit_memory_assets.py仅读取资源头、源代码引用与文件尺寸，不加载引擎或解码图片。

INC-059C交出：静态优化与资源审计已保存，生产文件释放；GDScript解析/运行待授权阶段。40GB根因P0不关闭，详见2026-11-03-INC-059C交接。

INC-059D / Codex接手8894b26：用户允许动态排查；认领新的窗口/场景内存压力QA、INC059D报告与必要的根因修复。先遵守现有1GiB Job及内存余量，单实例、隔离存档。

INC-059D检查点：已准备窗口/字体缓存QA，未运行；RAM低于现有启动线，用户选择释放内存后继续。等待，不关闭根因任务。

INC-059D动态检查点：见INC059D_DYNAMIC_REVIEW；下一步真实关闭路径与font-one隔离，等待用户再次释放内存。P0未解决。

INC-059E / Codex：接手5d3c2fd，用户已无其他窗口；核查仍有后台应用但不终止。认领Start-MemoryBound.ps1启动预算计算与close/paused-close验证；默认1GiB硬限/900MiB早停/2GiB运行保留不变，启动余量改为2GiB+1GiB+256MiB，增加提交余量检查。

INC-059E范围补充：main.gd/project.godot/export_presets.cfg仅更新候选0.4.19版本标识与独立目录；Play-Latest.cmd验证后指向新包。Start-MemoryBound为默认试玩保存有界诊断日志。根因仍开放，不将保护包装当作根治。

INC-059E根因修复扩展：旧版最小化立即暴涨，新候选10FPS仍增长；freeze-rider控制稳定。认领scripts/core/window_activity.gd、visual/rider_view.gd、visual/impact_fx.gd、visual/lance_shard.gd、battle.gd、main.gd、QA和独立v0.4.19修复包。停止不可见窗口的持续绘制与模拟，保留原战斗暂停语义。

INC-059E交出：5394dec代码修复已提交；实际v0.4.19-memoryfix完成271秒最小化、六种页面/战斗恢复、229秒连续5局/4重开、最小化关闭及退出后60秒观察。已复现的不可呈现窗口持续绘制暴涨路径修复闭环；保留1GiB保护。Play-Latest指向新包；释放本轮认领文件（lance_shard最终无需修改）。历史全部系统卡死条件/跨驱动行为仍未排除，详见INC059E审查。交接文档与证据同分支提交并按远程SHA核对交出。

ART-060 / Codex / 2026-11-04：基线868a337；认领horse_skin.gd、rider_view.gd、catalogue.gd、新horse_coats资源与QA、版本/导出入口、协作记录。四国共享多套独立马匹素材，保留十项属性取舍及内存保护。既有Claude文档差异保留。

ART-060静态交出：素材与源码已保存，释放文件认领；等待用户后续允许动态验证。资源预算不足时未启动引擎，用户随后选择仅静态。尚不能标记美术集成验收完成或新版本发布。

ART-060V / Codex / 2026-11-04：接手7e8ecf2，用户授权恢复保护下的运行验证、修复、独立导出和GitHub提交。认领horse_skin/rider_view必要修复、新动态QA、版本/导出/启动入口、协作记录。保留既有文档差异。

ART-060V交出：四套素材运行验证完成，三份导入配置修复，v0.4.20独立导出且实际包复验；释放认领文件。保护器未关闭或降限；测试存档与备份独立到工作目录。日志环境证书/编辑器设置权限提示及未做真人试玩的边界见ART060V_REVIEW。

FEEL-061 / Codex / 2026-11-05 10:01–12:01 EST：基线0e603cd，用户授权两小时专项改善步态，不接管屏幕。认领horse_gait.gd、horse_skin.gd、rider_view.gd、必要的joust_match.gd挂点/步态状态、新QA、Start-MemoryBound.ps1后台隔离桌面选项、版本/导出入口及协作文档。保留他人未提交文档，内存/CPU限额不变。

FEEL-061验证扩展：test_terminal_pose_v056.gd 比较项补充新增head自由度，检查结算冻结／模型与渲染一致；只改QA，不改变原结算规则。

FEEL-061交出：已修曲线突变、后蹄倒甩、肩部卸载和离地时序，减少整马弹跳并加入协调头部。原骨长／角度／脚锁阈值保留；实际.21包、四套外观/双朝向、30次催马切换不均匀帧率、结算冻结及两组约313秒重开/最小化均完成。Play-Latest已切换独立.21包，保护器持续开启。释放全部认领文件（joust_match最终无需修改）；文档和远程回执见FEEL061_REVIEW及本日交接。无人接管用户屏幕，真人观感未验收。

DOC-062 / Claude / 2026-11-05：接收FEEL-061并整理过时的当前状态文档。基线e772acd（读.git引用文件并经ls-remote核对，与origin/codex/v0.4一致）。认领HANDOFF.md、docs/collaboration/{PROJECT_STATE,TASK_BOARD,WORK_LOG}.md、handoffs/2026-11-05-FEEL-061-Codex.md的“接收与复核”栏、新handoffs/2026-11-05-DOC-062-Claude.md。只改文档，不改游戏源码、素材、启动器或发布包，不运行游戏。按用户指示Claude不执行git：改动留在工作区未提交，由用户安排Codex审核后提交推送。

DOC-062交出：FEEL-061接收回执已填写，HANDOFF／PROJECT_STATE／TASK_BOARD过时段已修正，WORK_LOG已登记；全部认领文件已释放。改动未提交，逐段清单见handoffs/2026-11-05-DOC-062-Claude.md。未运行游戏，未改源码或发布包。

ART-063 / Claude / 2026-11-05：用户反馈部分马匹皮毛呈密集裂纹、观感恶心，要求更真实好看；马匹动作与骨架更自然；部位拼接处仍有黑线；GPT生成图案差，要求Claude制作马匹美术。基线e772acd（另有DOC-062未提交文档）。认领game/scripts/visual/{horse_skin,horse_gait,rider_view}.gd、mounted_pixel.gdshader、新马皮素材目录game/assets/art/horse_coats063/及其生成脚本与来源记录、新tests/test_horse_art063.gd、必要的四套马皮.import、版本/导出入口(project.godot、export_presets.cfg、main.gd版本标识、Play-Latest.cmd)、DESIGN_DECISIONS增补与协作/审查文档。先诊断再就地改进，保留十匹马属性、四套外观映射、规则挂点与内存保护；不接管屏幕，运行一律经Start-MemoryBound隔离桌面。Claude不执行git，改动交Codex审核提交；拟独立v0.4.22，不覆盖.21。

RIDER-064 / Claude / 2026-11-06：用户反馈人物骨架与动作僵硬、不灵活、不丝滑。基线e772acd加ART-063未提交改动。认领game/scripts/visual/rider_view.gd（seated_leg_pose、_draw_seated_leg、_head_hinge、_draw_pose_neck）、新tests/test_rider_motion064.gd、test_rider_legs064.gd、版本/导出入口与协作文档。只改视觉骨架，模型的rider_origin/pose_angle/hand/shield/head命中锚点及姿态惯性不改；不接管屏幕；改动不提交，交Codex审核。

HORSE-065 / Claude / 2026-11-06：用户要求马皮去掉花纹与毛发纹理；马腿不要“往后弹”的假动作，参考RDR2自然动作；加入马匹疲劳（耐力、承载、盔甲重量、长时冲刺与速度）；之后再改人物脸部和长枪/盾/盔甲的辨识度。认领tools/horse_coat_v063.gd与horse_coats063素材、visual/horse_gait.gd、core/joust_match.gd（体力与速度规则）、新core/horse_condition.gd、core/opponent_ai.gd（体力判断）、battle.gd（耐力HUD文字）、新tests/*065*、版本/导出入口与文档。规则改动记入DESIGN_DECISIONS；不接管屏幕；改动不提交，交Codex审核。

RIDER-064交出：腿部IK与马镫挂马鞍、马镫随步态摆动、前后倾时蹬住马镫、骑乘时头部反向稳定；命中锚点未改。独立v0.4.23已导出复验（PCK 9DA780F9…），Play-Latest已切换；全部认领文件释放，改动未提交。详见handoffs/2026-11-06-RIDER-064-Claude.md。姿态切换速度与枪盾缓动待用户决定。

ART-063交出：四套马皮重绘并改用mipmap线性过滤；关节轮廓黑线和远侧前腿碎片已处理；系骨/硬蹄分段，承重时球节下沉。独立v0.4.22已导出并复验，Play-Latest已切换。另认领并修改了test_horse_coats060.gd（一行断言）和新的tools/package_v063.gd。全部认领文件已释放，改动未提交。逐文件清单、验证和提交建议见handoffs/2026-11-05-ART-063-Claude.md。OS输入和真人试玩未执行。

DOC-065 / Codex / 2026-11-06：用户明确要求每次接手先读Claude的新进度、改动和日志，以实际最新工作区继续开发，不能沿用聊天中旧版。基线e772acd叠加DOC-062、ART-063、RIDER-064未提交改动（本地v0.4.23）。仅认领AGENTS.md、HANDOFF.md、PROJECT_STATE.md、TASK_BOARD.md、WORK_LOG.md的本轮流程增补，以及DOC-062/ART-063/RIDER-064的接收栏、新DOC-065交接；不改游戏、不运行引擎、不将Claude未复核代码直接提交。

DOC-065交出：接手基线和每次核对规则已写明；只读接收汇总集中在DOC-065交接，未预填Claude三份记录中的完整复核/放行栏。未改源码、素材、测试或发布包。仅提交本轮追加的流程记录，Claude未提交内容保持原状；释放全部认领文件，完整代码审查与运行复验未执行。

HORSE-065交出：马匹疲劳（负重/承载/恢复/疲劳上限）、无花纹马皮、腿部摆动、半格脸部、盾牌与长枪辨识。独立v0.4.24已导出复验（PCK 140491FD…B606），Play-Latest已切换；改动未提交。详见handoffs/2026-11-06-HORSE-065-Claude.md与HORSE065_REVIEW.md。

EQUIP-066 / Claude / 2026-11-06：用户要求盔甲细节、纹章与盾牌纹章看得清；新增纯装饰、轻微负重的马衣；按真实装备设定重量并平衡轻重甲（重甲防御高、轻甲快，轻甲可凭技术战胜重甲）；评估需求、调研同类游戏与玩家反馈并给出建议。基线a5b0c2f（.git引用）叠加DOC-062/ART-063/RIDER-064/HORSE-065未提交改动。认领core/{catalogue,game_state,horse_condition,joust_match}.gd、visual/{heraldry(新),shield_art,horse_skin,rider_view}.gd、main.gd（军械库）、新data/{equipment_weights_v066,caparisons_v066}.json、新tools/caparison_v066.gd与assets/art/caparison066/、新tests/*066*、版本/导出入口、DESIGN_DECISIONS与EQUIP066文档。部分接手HIST-01中马衣与纹章一项。不接管屏幕；改动不提交，交Codex审核。

EQUIP-066交出：重量表、马衣槽（12 张蒙皮贴图）、纹章盾面、负重门槛／灵活度／坐稳／冲力、军械库重量与负重显示，以及调研和建议文档。独立v0.4.25已导出复验（PCK 6679791C…A456），Play-Latest已切换；全部认领文件释放，改动未提交。待用户决定：盔甲配置（同档轻重选择）、计分、马衣非战斗收益、前倾切换速度。详见handoffs/2026-11-06-EQUIP-066-Claude.md与EQUIP066_REVIEW.md。

EQUIP-067 / Claude / 2026-11-06（用户授权70分钟）：看得见的马匹疲劳、头盔"胖"，以及用户对待定事项回复"开始做"（计分、前倾速度、马衣收益、马衣镜像）。认领battle.gd、core/{joust_match,game_state}.gd、ui/combat_report.gd、visual/{head_fit,rider_view}.gd、main.gd、caparison工具与新贴图、tests/*067*、版本入口与文档。
EQUIP-069 / Claude / 2026-11-08：用户批准计分加入护甲实击门槛并重测。认领core/joust_match.gd、ui/combat_report.gd、main.gd、tests/test_balance066.gd、版本入口与文档。
EQUIP-069交出：v0.4.28已导出复验（PCK D468711A…），Play-Latest已切换；释放全部认领文件，改动未提交。见handoffs/2026-11-08-EQUIP-069-Claude.md。
EQUIP-068 / Claude / 2026-11-06：枪盾缓动、骑手臂力、马疲劳分档。认领core/{joust_match,horse_condition}.gd、battle.gd、tests/test_arm068.gd、版本入口与文档。
EQUIP-068交出：v0.4.27已导出复验（PCK A80B7531…），Play-Latest已切换；释放全部认领文件，改动未提交。见handoffs/2026-11-06-EQUIP-068-Claude.md。
EQUIP-067交出：v0.4.26已导出（PCK 36467CD9…），Play-Latest已切换；全部认领文件释放，改动未提交。罩袍纹章与枪盾缓动未做，计分后AI胜率未重测。详见handoffs/2026-11-06-EQUIP-067-Claude.md。

REVIEW-070 / Codex / 2026-11-09：基线a5b0c2f，接收DOC-062至EQUIP-069已确认归属Claude的工作区。认领各交接接收栏、现状/日志/任务板、本轮审查证据；复验后按文档、素材数据、代码工具、测试、版本入口分组提交，保留所有旧包及存档。必要缺陷修复先记录。

REVIEW-070检查点：静态接收及PCK核对完成，指定动态复验被保护器启动预算拒绝，等待内存余量。分组提交保存已有成果，未标里程碑动态验收完成。

REVIEW-071 / Codex / 2026-11-09：接续REVIEW-070，认领Start-MemoryBound.ps1系统余量由2GiB改为用户指定1GiB；游戏1GiB硬限/900MiB提前停止保持。复验七项、必要修复与接收栏/现状/日志/审查记录；不接管屏幕、不覆盖旧包。

REVIEW-071交出：七项复验全部通过、无游戏代码缺陷修复；根保护器系统保留1GiB，旧包不覆盖。接收栏/现状/日志/证据完成，释放认领；真人手感和未完美术范围继续保留。

FEEL-072 / Codex / 2026-11-09：基线03d450a，认领后台画面复验与命中部位/受力可读性修复。文件：game/scripts/core/{joust_match,shield_geometry}.gd、visual/{rider_view,shield_art,combat_cues,impact_fx,exchange_director}.gd、battle.gd，新增tests/*072*，相关现状/交接/审查/设计记录与必要版本入口。保护1GiB系统余量及全部限制；不接管桌面、不覆盖旧发布。历史rules_v045_results与旧未跟踪证据保留。

FEEL-072范围补充：盾牌受力偏转需同步visual/hit_zone_overlay.gd判定绘制和visual/fallen_rider.gd落地包络，认领这两文件，避免视觉偏转后沿用旧碰撞边界。

FEEL-072画面发现：慢步/快步部分相位尾巴与后腿出现梳齿状交叠，认领visual/horse_skin.gd，复核网格权重与透明缝，不改马匹属性或步态。另将ui/combat_report.gd同步命中部位名称。

FEEL-072保护器诊断修复：测试正常退出与采样读数竞争会抛Process has exited异常，认领Start-MemoryBound.ps1，只修退出竞态，所有预算/CPU/单实例/桌面约束保持。

FEEL-072交出（2026-11-09）：c69384e已推送核对，.29-r3完成后台GPU/有限控制/实际包三轮及长结果滚动复验。头盔/马衣样本已复核，修尾腿缝与疲劳显示，增加可读受力；全部认领文件释放。罩袍纹章、真人手感/材质听感及历史平衡缺口保留。详见FEEL072_REVIEW与交接。

QA-073 / Codex / 2026-11-09：基线18fb3ba，用户要求恢复后台画面验证，系统保留改500MB，其他保护保持；不接管桌面。认领Start-MemoryBound.ps1（500MiB系统底线/日志）、DESIGN_DECISIONS.md、HANDOFF.md、现状/任务板/日志、本轮QA073审查与交接及072接收栏、新logs/qa073-*。复验现有.29-r3实际PCK；如发现生产缺陷先追加具体文件认领。历史rules_v045_results和未跟踪材料保留。

QA-073交出：500 MiB根保护线已生效，12次实际包后台运行退出0，逐图审查马匹/头盔/纹章/疲劳/双向受击与正常三轮比赛，未复现新生产缺陷。游戏包未改，证据/交接已保存，认领文件全部释放；真人手感、音频、长测及罩袍纹章缺口保持。详见QA073_REVIEW。

DOC-074 / Codex / 2026-11-09：基线6b19841，按用户指示固化双方默认后台验证与真实桌面操作事先授权。认领AGENTS.md、HANDOFF.md、DESIGN_DECISIONS.md、docs/collaboration/{HANDOFF_TEMPLATE,PROJECT_STATE,WORK_LOG,TASK_BOARD}.md与新DOC-074交接；仅文档，不运行游戏。

DOC-074交出：双方默认后台验证及真实桌面操作事先授权已写入AGENTS、交接入口/模板与现状/设计记录。仅文档检查，无引擎或桌面操作；认领全部释放，既有游戏差异保留。

FEEL-075 / Codex / 2026-11-09：基线f8d9b40，接续.29-r3；认领visual/{horse_gait,rider_view,sound_bank,fallen_rider}.gd、core/joust_match.gd、必要battle/exchange_director、tests/*075*及音频资产/生成工具、版本导出入口与设计/审查/交接文档。先诊断连续起步/加减速，再改受力/声音；实战致命门槛待用户回复。全部后台经保护器/QA，旧包与遗留差异保留。

FEEL-075范围补充：长测关闭未退出，隔离QA存档残留tmp；认领core/game_state.gd的存档目录处理及tests/test_save075.gd。先定位异常，不替用户关闭程序，不碰正式存档。

FEEL-075交出：保存退出修复27e8388，动作/声音/发布1013429；独立.30-r2实际包验证和文档证据保存。RiderView/LanceArt/ShieldArt/HeadFit/RiderArmArt临时诊断全部移除，生产未改；battle/exchange_director未改。保留一次无法复现的三角剖分告警，未声称修好，详见FEEL075_REVIEW。系统500MiB及其余保护不变，无OS接管。全部认领释放，既有rules_v045与历史未跟踪材料不纳入提交；仍待用户确认的规则/真人体验不标完成。
`nQA-077 Codex：基线6518573，认领tests/test_counter077.gd和本轮日志/交接；测试持续追头与防御对照，不接管屏幕。

QA-077交出：测试文件释放。未完成项：左右追头差异定位、远侧落马可读性、AI策略与听感验收。生产未改。

FIX-078 Codex，基线c5817e8：认领tests/*078*、必要core/joust_match、battle/impact_fx及版本入口/交接；定位左右追头与遮挡，后台保护验证。

FIX-078交出：两项已定位处理，实际包复验通过，认领释放。QA-077中的方向漏判怀疑已由双方事件排除，不再作为未定位碰撞bug；策略平衡仍需扩展。

FEEL-079 Codex：基线b41f595，认领core/horse_condition.gd、core/joust_match.gd、visual/rider_view.gd、必要battle.gd、tests/*079*及版本/交接。加强非终结身体受击、连续催马代价与甩枪臂力消耗。

FEEL-079范围补充：opponent_ai.gd同步留力节奏，避免旧AI因新耐力成本持续透支；不改变敌人装备/资源规则。

FEEL-079测试适配：test_head076.gd的全速致命夹具改为留力冲刺，避免将本轮刻意降低的疲劳速度当作高速夹具；原扫掠条件不变。

FEEL-079交出：v0.4.33，全部认领释放，实际包规则、受击和完整对局通过；保留真人平衡/听感范围，不宣称旧帧率与偶发告警已修复。

FEEL-080 Codex：基线95d2819；认领battle.gd、core/joust_match.gd、horse_condition.gd、opponent_ai.gd、tests/*080*及版本/文档。精简HUD、提高疲劳感并用速度-操控取舍避免单一末段冲刺。

FEEL-080交出：v0.4.34，认领释放，实际包复验通过。仍需不同装备和真实命中的策略胜率对照，不宣布最佳打法问题彻底消失。

FEEL-081 Codex / 2026-11-09：基线bbf8027，v0.4.34，认领battle.gd、visual/horse_gait.gd、visual/impact_fx.gd、必要sound_bank.gd、tests/*081*、版本/启动器及本轮设计交接文档。强化实际低/高速的姿态、蹄尘、声音和接触强弱可读性；不改伤害规则，不增加弹跳，不接管屏幕，保护不变。保留既有rules_v045_results.json和历史未跟踪材料。

FEEL-081复验适配：认领tests/test_impact_audio_v056.gd，旧测试仍硬编码已停用的impact_v056目录；将期望更新为已发布FEEL-075的impact_v075，保持PCM/峰值/材质/声部全部检验，不修改旧音频资产。

FEEL-081交出：v0.4.35，实际包双向低高速12场和三轮比赛通过。全部认领释放；未验真人听感/策略胜率，保护及旧包保持。见FEEL081_REVIEW及本轮交接。

QA-082 / Codex / 2026-11-09 23:24:42 UTC：用户授权3小时debug与UI改进，计划至2026-11-10 02:24:42 UTC，最后20分钟收敛交付。基线b5d610bd7292c5c2842784da5ae8ae9508a359c2。认领scripts/main.gd、battle.gd、ui/ui_factory.gd、必要core/game_state.gd、visual/combat_cues.gd、测试*082*、版本/启动器/交接。先复现UI状态、暂停重开、存档/军械库路径，再改实际问题；性能及绘图诊断扩展文件前补登记。后台保护、隔离档、正式档/旧包及遗留rules_v045保持。

QA-082性能排查扩展：认领visual/horse_gait.gd与tests/test_perf082.gd。先保存当前步态基线，测量重复姿态曲线计算；只允许结果一致的计算简化，不降低保护或改变步态。

QA-082性能排查补充：认领visual/rider_view.gd，仅在同一帧四腿求解中复用相同躯干姿态；缓存不跨帧、不进入规则判定。使用独立前后基线逐项比对腿部输出与实际连续低帧率回归。

QA-082 UI复核扩展：认领scripts/ui/combat_report.gd与tests/test_results082.gd。修正实战结算仍展示比武得分、默认明细数字过多的问题；竞技场分数规则不变，默认部位/受力/得分说明，完整数字可展开。

QA-082性能诊断扩展：认领visual/horse_skin.gd及tests/test_skin_perf082.gd；检查零权重骨骼的重复顶点计算，只保留逐点一致且实际节省CPU的改动，不改变拓扑/贴图/关节/保护。已导出的.36候选保持不覆盖，若采用新优化则另出r2。

QA-082收尾文档认领：HANDOFF.md、PROJECT_STATE.md、WORK_LOG.md、TASK_BOARD.md、QA082_REVIEW.md、本轮QA-082交接，以及上一轮2026-11-09-FEEL-081-Codex.md接收栏；新增test_package082/test_lifecycle082仅诊断实际包规则元数据和正式关闭，测试不进发布PCK。旧内存测试的直接释放路径暂不改，以保留退出警告复现条件。

QA-082退出诊断确认后扩展：认领game/tests/test_memory_windows_inc059.gd。pages-verbose02原节奏复现，具体遗留AudioStreamWAV/AudioStreamPlaybackWAV；测试直接释放并立即quit绕开Main已有120ms停音清理。保留修改前脚本到qa082-baseline/memory_windows_inc059.gd，测试结尾改走生产窗口关闭处理器，再按相同300次/1.5秒节奏复验；不改生产关闭代码。


PERF-084 / Codex / 2026-11-10 17:04 UTC：基线dd72c20，本地/远程一致，无新的未提交游戏功能。认领game/scripts/visual/{horse_skin,rider_view,shield_art,heraldry,head_fit,lance_art,rider_arm_art,impact_fx,hit_zone_overlay}.gd、scripts/{main,battle}.gd、ui/home_camp.gd（仅必要诊断）、tests/*084*、版本/导出入口、交接/审查文档。先捕获偶发多边形实际顶点，量重甲/切场景CPU；不减少素材/动作/120Hz判定，不放松全部保护、不接管桌面。原两份V051密文差异和rules_v045保持。

PERF-084扩展认领：game/scripts/ui/equipment_icon.gd（新）、main.gd军械库卡片图标；只延后屏外装备图片加载，完整素材不变，逐帧有界加载，退出取消未开始任务；测试*084*覆盖滚动、快速切页与最终材质。

PERF-084交出（2026-11-10）：v0.4.38运行fb616a1/33669ca/f78bd3a，全部认领文件释放。精确原生绘图故障及实际重甲/切场景/UI/实战/最小化关闭复验完成；详见PERF084_REVIEW。无质量/保护降级，主入口已切.38。后续优先项：首次军械库101ms剩余加载；特定前倾高盾侧击落马4秒安定/支撑旧问题（fall01与fall-old01完全同结果）。真人体验和跨机帧率仍未验。原V051两文档和rules_v045差异未提交，历史未跟踪材料不清理。

FIX-085 / Codex / 2026-11-10T18:39:36.641844+00:00：基线70885cae2efecfc18a1ea8bdf33d2ec0ff407c1a，本地/远程一致，无新Claude功能。认领game/scripts/main.gd、ui/{equipment_icon,ui_factory}.gd、visual/{equipment_art,horse_gait,rider_view,fallen_rider}.gd、core/joust_match.gd（仅必要统一挂点）、tests/*085*、版本/启动器及交接/设计文档。修军械库首开加载尖峰、极端姿势落马安定，增强与马背同源、随速度增强的骑手吸收动作；不降美术/步态质量，不新增随机偏枪。后台Start-MemoryBound、隔离QA、全部保护保持。三份旧差异和旧包不覆盖。

FIX-085扩展：认领新game/scripts/ui/build_queue.gd，用小额逐帧任务组装军械库可见卡片与详细考据文字，离开页面即随节点释放；不缓存全部素材、不碰存档。

| FIX-085 静态交出 | Codex | main.gd、ui_factory.gd、build_queue.gd、horse_gait.gd、fallen_rider.gd、tests/*085*与本轮文档 | 2026-11-10 | 基线70885ca；本地a36da44/ee2a3ee | 文件释放；任务待动态验证，未完成发布 |
用户选择先静态后未启动引擎，.38包/入口不动。恢复时须重跑新骑手姿态下落马、分帧首开全过程和实际画面，不能套用旧结果；详见FIX-085交接。

FIX-085 恢复验证 / Codex / 2026-11-10：实际HEAD 46036b53f246f9bf38fc395bfcff35997f86cdd3，远程70885ca，无新Claude功能。用户已释放内存并授权恢复后台。重新认领本轮main.gd、ui/{ui_factory,build_queue,equipment_icon}.gd、visual/{horse_gait,fallen_rider,rider_view}.gd、tests/*085*、版本/启动器与本轮文档；三份历史差异保留。保护全部保持，先验证再独立.39发布。

FIX-085最终交出 / Codex / 2026-11-10：v0.4.39-r2完成发布验证，运行4751ef5，修复3e801f4。所有本轮文件占用释放。原任务已完成；保留改进项：首次约23ms/按钮约0.1秒，重开偶发约65ms；真人骑手自然度/跨机显示未验收。无新的已复现阻断bug。详细范围、失败及修复见FIX085_VALIDATION.md。


FEEL-086 / Codex / 2026-11-10 23:14 UTC：接手8cd993552ebd341bb74df2a3c7ead41dfbeadccc（本地/远程跟踪一致，仍须交付时ls-remote），无新Claude游戏代码；三份历史差异保留。用户授权六小时开发至2026-11-11 05:14 UTC，并在本任务明确允许接管电脑。先研究并写验收要求，再诊断/修复马与骑手高频颠簸、动作僵硬、实战头部命中伤害与反馈。认领game/scripts/visual/{horse_gait,rider_view,combat_cues,fallen_rider}.gd、game/scripts/core/{joust_match,horse_condition}.gd、game/scripts/{battle,main}.gd、game/tests/*086*、本轮文档及版本/导出/启动器。需要扩展文件先追加登记。保留QA隔离、已有发布包；用户允许暂撤保护，本轮仍先保留硬内存安全网，按实际数据判断。不能以断言数/静态截图宣称真人认可自然度。

FEEL-086扩展认领：game/scripts/ui/combat_report.gd，修正实战结果误套竞技场17伤害门槛的说明，展示实际头伤累积原因；原比分规则不动。

FEEL-086交接收尾扩展：HANDOFF.md、PROJECT_STATE.md、WORK_LOG.md、本轮审查/验收/证据账本及2026-11-10-FIX-085-Validation-Codex.md接收栏；源代码6b78f0d/c1e74e4/e54b77a，独立.40-r2正在最终验包，仍不动三份历史差异。

FEEL-086最终交出（2026-11-11 UTC）：v0.4.40-r3运行8fef1dc；所有本轮文件释放。实际包规则、有限输入、满血/累计头伤落马、重甲和实战约60FPS、音库与正常退出验证完成；主入口已切r3，保护和历史差异保持。仍保留真人自然度/听感/平衡、重开约49–51ms尖峰和跨机长期范围，详见2026-11-11-FEEL-086-Codex.md；不把旧候选失败删除或算作最终通过。

COMM-087 / Codex / 2026-11-11 01:13:30 UTC：基线bf83aaac0c2998742658af23283d5e5e910584d8，实际工作区/远程跟踪一致。用户要求至少6小时、最多10小时向可销售品质推进，最早07:13:30收尾、最晚11:13:30。保护与隔离QA保留；默认后台，未把前一任务临时桌面授权扩大为新任务任意接管。本轮先认领：Start-MemoryBound.ps1（原则上复用现有核心，必要时才改）、launcher/（新可分发Windows启动器/构建工具）、game/scripts/{main,battle}.gd、game/scripts/core/{game_state,catalogue,joust_match}.gd、game/scripts/ui/{home_camp,combat_report,ui_factory}.gd及本轮新增引导/发布说明模块、game/tests/*087*、game/project.godot、game/export_presets.cfg、Play-Latest.cmd、README.md、docs/development/COMM087*、交接/任务/状态/工作记录与DESIGN_DECISIONS。先诊断现有不足再原位改进，未来扩展美术/音频文件先追加登记。不覆盖旧包或三份历史差异，不自动上架销售。

COMM-087 声音/设置扩展（02:40 UTC）：Codex认领game/scripts/visual/sound_bank.gd、新core/audio_mix.gd（有限共享音频总线）、既有main/battle/game_state内声音设置、tests/*087*；检查主音量/音乐/效果分别控制、默认音量不变、静音和暂停/存档切换一致。现有素材和接触伤害不改，除非实际证据指向问题。

COMM-087 发布说明扩展（02:52 UTC）：Codex持有新game/scripts/ui/help_pages.gd、game/tools/build_icon087.gd（仅将既有SVG图标转为Windows图标）、launcher/内玩家指南和构建元数据、README与本轮测试。原始SVG不改；不新增生成美术、不更换马或骑手素材。

COMM-087 连续运行扩展（03:05 UTC）：Codex认领tests/test_live084.gd，仅增加可选--blood测试参数与报告字段，原默认/时长/性能统计不变，用于真实实战落马和血腥开关负载。

COMM-087 装备决策扩展（03:18 UTC）：Codex认领新game/scripts/ui/equipment_comparison.gd及main.gd军械库详情，新增tests/test_compare087.gd；基于当前实际整套装备计算换装取舍，默认简短文字，保留完整数值和馆藏来源。没有改装备平衡、马匹规则或贴图；旧ProvenanceScroll仍保存完整考据，延后加载和离页取消保留。

COMM-087 军械库测试适配（03:18 UTC）：新取舍/考据页签延后创建隐藏考据；认领tests/test_icons085.gd及test_soak087.gd，使旧完整段落断言前实际打开数值与考据页签、等待队列，不删减原文本完整性断言。

COMM-087 坐骑图标修复（03:21 UTC）：Codex认领game/scripts/visual/equipment_art.gd，仅修复item_icon(horse)硬编码旧棕色头部图集，改用实际horse_coat对应的现有连续马皮。复用已存在的四纹理缓存，不生成或改变位图，不修改比赛马匹动画。

COMM-087 对手素材预备（03:41 UTC）：在已认领main.gd内复用BuildQueue，仅预备下一对手的胸盔、马皮、马衣四项，沿用Art/HorseSkin已有缓存，不新建纹理常驻池、不改draw、材质、动作或数值。新增tests/profile_*087、test_startup087、test_transition087及no_prewarm_main087诊断；原084保留作历史，087使用墙钟测量预热，避免启动帧delta吞掉Timer。

COMM-087 退出恢复与教程提示扩展：Codex继续持有main.gd，新增tests/test_exit087.gd；在保存长期失败时提供重试、返回及二次确认后放弃未保存内容退出。所有旧存档保持。另修已认领core/practice_guide.gd的纯鼠标防守提示，使用实际护盾按钮文字；不改教学条件或战斗规则。当前.41候选保留，生产修改验证后另导出候选修订目录。

COMM-087 隐藏结算边界认领（05:19 UTC）：Codex认领game/scripts/visual/combat_cues.gd、hit_zone_overlay.gd及tests/test_hidden_result087.gd。先实际复现比赛完成后H判定轮廓/枪线图层隐藏期间是否仍重绘；只修已证实的隐藏绘制遗漏，不改画面质量、动作或内存预算。

COMM-087 窗口输入扩展：Codex认领game/scripts/core/window_activity.gd、既有main.gd和tests/test_window087.gd。实际八窗口状态测试发现暂停时F11失效，原因Main随树暂停；将全局窗口快捷键交给已有Always WindowActivity，不改变对局暂停和音频状态。

COMM-087 策略审查扩展（06:46 UTC）：Codex认领game/tests/test_tactics082.gd，仅增加可选延迟观察换盾对照，原默认固定胸盾行为保留。最终包固定胸盾脚本几乎全败，不能据此断定平衡；用同种子/同装备/同催马策略区分固定防守弱点。生产AI、伤害、疲劳与素材不改。


COMM-087交出 / 2026-11-11 07:14:13 UTC：01:13:30以来所有本轮认领（含test_tactics082.gd）释放；没有正在运行的测试留给下一位。保留三份历史差异；下一人先核对实际HEAD和未提交归属，不恢复旧快照。


PERF-088 / Codex / 2026-11-12 09:27 America/New_York：接手本地/远程3b6b04dbb48bf4156bf735fe0f803088cc7ce5b9，v0.4.41-r6；仅三份原历史差异，归属已知且保留，无新Claude生产改动。用户要求修首次对局/重开卡顿，再重点验马步与撞击，不降画质/动作、后台、保护不变，导出独立新版并推送。认领game/scripts/main.gd、battle.gd、ui/build_queue.gd、visual/rider_view.gd（仅定位需要，修改前说明证据）、tests/*088*、本轮docs/development/PERF088*、交接/状态/工作/任务文档、project.godot、export_presets.cfg、Play-Latest.cmd、README.md、launcher/RELEASE-NOTES-v0.4.42.txt。暂不改运动或伤害公式，优先度量原实现。引擎串行、QA隔离，不修改内存保护，不覆盖旧包。

PERF-088 静态补查扩展：认领launcher/Invoke-Perf088.ps1，固定后台、单进程、原生保护、独立QA、严格日志错误检查的可复现复验入口；不改保护器。内存不足期间只整理/审查，不调用引擎。

PERF-088 检查点交出：动态阶段等待内存，任务未完成；本轮文件占用释放供接手，继续前重新核对HEAD/工作区并认领。已提交实现c1e5f0a，最后READY修复仍待复验。根入口.41-r6，.42候选保留，r2目录仅有空runtime，不能当已导出。下一步按PERF-088交接的顺序继续，不关闭内存保护。

PERF-088 继续认领（2026-11-12）：当前可用内存2705MiB恢复，Codex在c1e5f0a继续实际包验证。重新认领battle.gd、main.gd、tests/*088*及uid、launcher/Invoke-Perf088.ps1、版本/导出/入口/README、PERF088审查证据与交接/状态/日志；仍属同一任务，全部保护不变。

PERF-088 复验兼容修正认领：game/tests/test_guide087.gd。旧脚本在整装遮罩期间发送一次鼠标按下并自认为仍按住，导致练习停在第一步；改为等待presentation_ready后再执行玩家输入，不改游戏输入逻辑或放宽完成断言。

PERF-088 最终交出：本轮已认领文件全部释放，包括test_guide087.gd；独立.42-r2与ZIP、实际包复验完成，最终推送按交接回执核对。没有动历史三份差异。以下先前“静态待内存”是历史检查点，已被本次复验解除。

PERF-089（未认领，后续性能诊断）：正常重甲比赛偶有43–48ms尾部帧；一次集中turn，第二次主要终局/落马，尚无稳定同一热点。优先保留同条件逐帧证据、分离身体落地绘制/资源释放与系统调度，不能直接删马动作/效果或放松保护。首次入场与重开这轮的修复已有对照证据，不重复回退。

QA-111 11:05 UTC追加测试认领：game/tests/test_shop_timing111.gd、test_earned109.gd（仅界面就绪等待与时序证据），tools/qa111-*。实际包journey02第9关前购买eng_lance_long_2成功，但10帧后仍显示“正在整理装备”，装备断言失败；第10关已能装备。先做实际包有界就绪计时，未确认生产缺陷前不改main/build_queue，也不抹掉失败记录。

2026-11-25 PHYS-115 复验补充：认领 test_skinfloor115.gd、test_bundle115.gd、test_flow082.gd 的实际网格/封包与极简提示契约复验；修复仍在已认领 Rig/Rider/Fallen 内。旧流程测试仅把关闭辅助线时的必需断枪通知与长换枪解释区分，保留长解释的其他检查。

PHYS-115续验补充：Codex认领test_replay_body115.gd求解器副本参数，用于200真实对局新增屈膝失败的相同状态重放。生产修改仍限原四文件。

PHYS-115 c2交付补充认领：docs/development/PHYS115_C2_AUDIT.json、PHYS115_C2_VISUAL.json、PHYS115_C2_DELIVERY.json、PHYS115_C2_CAPTURES/dual_rest.png与head_rest.png、PHYS115_C2_RELEASE_NOTES.txt；仅复制实际包QA帧，不修改美术。复验指南与体验复核补本轮证据，历史段保留。

PHYS-117收尾补充：test_parallel117.gd增加显式--irregular输入，仅验证0时长、短帧、长帧与超过0.25秒积累上限时旧/串行/并行同轨迹。不改生产上限或原门槛，不以固定30/60Hz覆盖代替卡顿时序证据。

PHYS-117剩余慢帧定位：新增game/tests/profile_body117.gd及UID，在继承诊断体上统计关节、骨长、接触、耗能调用耗时；同时与未插桩体逐步比对位置/速度与收势，不改生产求解器。依据384实际包慢帧仍以单体求解为主，定位下一步是否存在不降采样的可靠优化。

PHYS-117报告修复认领：game/tests/test_live117.gd。390十场完成后报告解析失败，接地采样记录了另一名尚未触地骑手的-INF时间；改用null表示未发生，保留原始基础报告并对解析失败非零退出，不覆盖成null。生产物理和c6包不改。


PHYS-117-R1（后续，待认领）：重甲接地阶段稳定60FPS仍未达，实际c6约45FPS；沿靴底/骨长/关节约束热点做等轨迹优化，保持120Hz和全部采样。

PHYS-117-R2（后续，待认领）：398额外轻装备种子中持续催马收益偏低，后程催马与先催后收各有优势；先看399重装备对照，再固定命中部位/时机分离疲劳与命中分布原因。不得用自动探针胜率替代真人平衡验收或直接加入策略专属隐藏加成。

## CLEAN-118：过期发布副本清理（2026-12-01，完成／占用释放）
用户授权删除十天前无关、用不到的版本；基线86880d8。仅认领builds下经清单核对的过期二进制发布/解压验证副本及旧视频，docs/development/CLEAN118_*、交接与共享记录。保留源码快照、日志、存档、近十天全部版本及其他作者差异；不运行游戏、不接管屏幕。


CLEAN-118结果：删除35项、3,988,801,078字节；c6散列未变。旧稳定入口缺失属清理前状态，详见本轮交接。

## RESTORE-119（已完成，占用释放）
基线31f35c8；恢复缺失的builds/LanceAndLaurel-v0.4.60-c5，来源为保留的同版本便携验包；核对全部散列，不改源码/入口/存档，不运行游戏。认领本次恢复记录与共享交接。

正式筛查执行认领：root独占game/tests/run_experience122_formal.ps1；固定声明式64批清单逐批校验源/驱动SHA，保护串行运行，任何不完整或错误停止，不换种子重抽。combat仅新增summarize_experience122_throttle.py离线审计，不运行引擎。

成长提示续审认领：growth仅新增game/tests/test_growth_ui122.gd及UID、logs/experience122-growth-ui-proposal.patch，准备第39关显示名修正和首次跨声望门槛的简短军械库提示；不改冻结生产。root在完整成长后再评估集成，须证明80关行为/装备/奖励配置不变，并明确旧链与显示修订的证据边界。

反馈文案续审：root追加game/scripts/ui/combat_report.gd与game/tests/test_experience122_explanation.gd及UID，拟仅在实际盾击、己方无hit且没有更明确人体伤势/失衡原因时提示受击可能扰枪。冻结成长阶段先准备夹具；不根据事件数组顺序推定抢先或宣称未记录的因果，不改碰撞/支撑/伤害。

录像覆盖续审：learning接手game/tests/test_feel120_play.gd（仅默认装备选择钩子，原行为不变）、test_experience122_video.gd及run_experience122_video.ps1，增加显式starter/heavy/fast/balanced QA装备选项，确保10段素材实际覆盖轻重装备与四套马皮；不改生产或正在运行的journey驱动，不运行引擎。

EXPERIENCE-122续接（2026-12-02）：root现独占main.gd、core/campaign.gd、ui/combat_report.gd三处展示修复和test_experience122_explanation.gd；growth独占test_growth_ui122.gd及自身GROWTH_REVIEW。两行建议与待保存组合重叠已由root移动待保存区域，106/107后台复验中。learning已完成并释放3个录像工具的四档装备钩子。combat已完成并释放formal runner/汇总器审查；root接回run_experience122_formal.ps1、summarize_experience122_{throttle,counterplay}.py和正式manifest冻结。完整80链已审计通过，显示修复提交后只更新正式矩阵的源码指纹，1000行协议不变，首次正式执行尚未开始。

长测取证认领：growth已完成并释放game/tests/test_play087.gd与新summarize_experience122_longqa.py，root接回待60秒冒烟及两种代表装备各1800秒隔离GPU。追加精确>16.7ms计数、真实离鞍/重开活动分区与逐分钟心跳历史；未改生产、run_phys115或保护器。learning已完成并释放新summarize_experience122_motion.py；媒体完整性与真人连续动作/收势审查分列，拒绝复制视频充数。combat只读交叉复核的4项边界均已在对应工具修正。当前正式矩阵运行，HEAD保持14077f9直到全部同源取证完成；不提前提交QA驱动造成标签漂移。

EXPERIENCE-122左右审查追加：400催马正式矩阵完整性通过，但same-policy的50个唯一物理配置中13单方胜均为绝对侧1；role交换后的13胜13负不证明公平。267双落马平、45未决、零死亡，neutral lean=0，791接触中763为盾击，限制适用范围。600攻防仍按14077f9完成冻结基线，不根据结果改样本。

combat独占新game/tests/test_experience122_mirror.gd/UID与logs/experience122-mirror-candidates/候选链，root仍唯一执行引擎。候选A生产，B只将肩锚按朝向镜像，C统一arm projection，D两者；原始质量/规则/控制/角限公式保持，派生capture限位变化必须记录。learning只读审查Rig/Body/渲染接口及自己的arm-projection-review。尚未证明根因或合入生产；正式基线完成后优先诊断此风险，再跑最终源码长测与余下录像，避免将旧图性能冒充修复后验收。

左右诊断续审认领：combat独占新离线镜像A/正式基线等价汇总器与counter中期只读报告；learning独占新game/tests/test_experience122_arm_geometry.gd及UID；mirror_visual独占新game/tests/test_experience122_arm_view.gd及UID和logs/experience122-arm-view-plan.json。三者不运行引擎、不改生产或共享记录，root统一串行执行保护测试。镜像几何、真实接触、画面连接分项验证，不用胜负变化代替结构证明。

2026-12-03续审：原1000首轮全部完成，counter600完整性审计0阻断；A观察原相位玩法逐字段等价已确认（首份比较器误解res://父驱动记录，修复工具后r2通过，失败原件保留）。54对结构A/B/C均有差异、D零差异。root已接回arm_geometry/arm_view并执行；learning追加独占test_experience122_guard.gd的可选Model候选工厂与实际目标取证，原默认行为/门槛保持，测试完整初始盾位/两向/静止疾驰12组。生产仍冻结14077f9，尚未合入候选。

2026-12-03支撑续审认领：root独占logs/experience122-support-candidates/body_trace.gd及独立manifest；仅候选逐子步观测与接触顺序消融，不改生产。learning独占test_experience122_support.gd/UID，保留真实有限输入、原40度门和D失败；combat独占新的头颈注册E候选及manifest，须同时核对可见领口，不改既有A–D证据。全部引擎仍由root串行后台保护运行。

E候选画面认领：root扩展test_experience122_arm_view.gd和test_experience122_mirror.gd的显式清单/候选renderer入口，旧默认行为不变，原驱动SHA副本保留；所有生产修改仍待候选回归。

root同时接回arm_geometry的显式清单入口，仅扩展新候选的来源核对，54对几何/角度/有限输入门保持。

root认领镜像F候选：基于冻结E六份源码，仅在Mounted.initialize从canonical点重建按朝向的鞍座访问序；E保持原座序用于因果对照。新目录logs/experience122-mirror-candidates/F，生产不改。

G支撑候选认领：root仅在新logs/experience122-mirror-candidates/G中对两个鞍座接触点做同状态法向块求解及有限摩擦，本sweep真实承载控制brace；保留E/F原证据、所有现有力/曲率/采样/迭代参数，无空中扶正。未经原门槛复验不合入生产。

learning独占新增test_saddle122.gd/UID：候选鞍座座点反序/反射一致性、有限状态和无载荷边界检查；实际末gap作为统计，不宽松造通过。root仍唯一引擎执行。

root开始集成E已验证的注册/绘制修复：game/scripts/core/rider_rig115.gd、mounted_body115.gd、visual/rider_view.gd、head_fit.gd、fallen_rider.gd。原生产SHA逐一核对后接入；F/G鞍座候选失败不合入，Body114和JoustMatch规则不改。接入后原80关及1000筛查保留为修复前证据，必须重验实际当前源码。

combat接手run_experience122_formal.ps1的显式计划路径/独立ledger入口，保持原64批1000行冻结协议与所有保护/逐行完整性；旧计划与结果不覆写。后续E最终源码另立计划，旧数据不改标签。

EXPERIENCE-122 后续认领：root 继续独占保护引擎与共享记录。learning 仅建立 logs/experience122-mirror-candidates/J 候选及来源清单：从生产 E 修复盾手中段目标不可达和肘分支连续性，不含 H/I 收盾，不扩大限位，不改生产。combat 独占新增 docs/development/EXPERIENCE122_COUNTER_DIAGNOSIS.md，记录 E/H/I 与固定胸盾的实际证据；media_review 只读性能诊断。H/I 未采用，原失败保留；本次范围仍为第08节1–3，不导出、不改入口。
learning 追加独占新 game/tests/test_experience122_guard_path.gd/UID：逐段盾手可达性、双朝向、既有限位及有限变化检查；root 唯一运行引擎。J 目标肘限2.5799rad计入旧capture+.02注册余量，半径约25.0191px，1px连续过渡；实际中盾约移1.9486px，最大约5.0191px，低/高端点和枪臂目标保持。
media_review 追加独占 game/tests/prepare_experience122_media.py 及新轻量离线HEAD读取检查：兼容loose/packed refs和worktree，修复干净检出后的计划生成；旧e1计划保留原散列，之后新来源另立计划。不能改旧冻结证据。
root 接入已过guard12、brace12、54镜像与342密集路径/684身体注册的J：仅rider_rig115.gd及rider_view.gd缰绳复用实际姿态。原poses-j1因清单误列生产renderer为候选文件而拒绝，源码不变另建view-manifest后poses-j2后台12图通过，查看中盾前倾/高盾后仰两张。接入后复验原128收势、完整教学和实际成长；未验证前不提交生产。
J集成128组发现35=5.0s、79=4.8s超过原4秒，故未提交生产放行；其余126原门通过，失败和GPU复现保留。learning独占新logs/experience122-settle-candidates/K/body_K.gd及manifest，只验证手已实际触地时不再使用自由悬垂摆附加阻尼；基础阻尼、组织、有限摩擦和原4秒门不改，生产Body不动，root唯一执行A/B。
root已按restoration.json逐字节核对并撤回本轮两份未提交J改动，生产game/scripts与2ff0178再次无差异。K仅隔离候选，未改生产Body。正式e1来源保持，继续原预登记984剩余策略行、11–80成长与媒体长测。J/K不可达性/收势矛盾仍为待解决项，不列已修。
文档复核认领：learning仅EXPERIENCE122_GROWTH_REVIEW.md，修正E完整教学/前十关实际结果、四档长测口径并隔离J失败；media_review仅EXPERIENCE122_REVIEW_KIT.md，e1待生成录像及旧匿名音频来源。生产、64批正式驱动与协议均冻结，root引擎17090串行进行1–25。
后续独立候选认领：combat仅logs/experience122-mirror-candidates/L与新test_experience122_lane_geometry.gd/UID，核实屏幕投影角误用于身体握点弧；当前E54结构夹具因lane_y=0未覆盖。media_review仅logs/experience122-performance-candidates/M与新等轨迹/计时夹具，试验保持全部顺序的骨约束循环合并。所有生产与e1冻结驱动保持不动，两位不运行引擎；root在当前正式基线串行完成后执行。候选未通过前不合入。
2026-12-03 14:23 UTC续接：E1催马25批400条已完整、离线审计0阻断；learning独占新增EXPERIENCE122_THROTTLE_E1_REVIEW.md，按唯一物理配置分析侧别。L新真实跑道门E60/60失败、候选0/60失败，原断言保持；root串行运行12条自然L接触后再决定集成。M夹具实际文件名game/tests/test_experience122_bone_batch.gd，仅root运行。没有将07:56后的等待间隔算成持续开发或引擎运行。
combat独占新增docs/development/EXPERIENCE122_LANE_REVIEW.md：记录lane-e1/l1真实60对红绿及12条自然L/E对照，不把更少双落马或单方胜解释为已平衡。root仍唯一引擎执行；L未合入，当前M第1轮正在后台。
root临时集成L：仅game/scripts/core/joust_match.gd的握点物理角与共用纯标量反投影；60真实跑道红绿及12自然对冲已实际完成，但胜负不作为平衡通过。E Model副本按470fd4散列保留，正式e1其余counter暂缓，原数据保留不改标签。接入后跑原128收势、54注册、12举盾/教学及实际画面，失败则诊断；M因全22例收益1.37%未达到预登记3%拒绝，Body不改。
静态交付认领：root修改.gitattributes，仅对两份e1计划涉及的9个换行风险QA/保护文件固定当前字节（-text !eol），不编辑其内容或减弱保护；显式暂存后核对索引原始blob散列与计划，避免检出时换行破坏取证。新增EXPERIENCE122_CHECKPOINT.json及本轮handoff由root维护。L已按integration_pending.json恢复E，当前只静态审查。

EXPERIENCE-123 后台真实帧率对照认领：support_trace 仅新增 game/tests/test_experience123_mounted_live.gd 与 UID、docs/development/logs/experience123-mounted-parallel/MP2_live/ 内的 Main/Battle/Model 机械适配器及来源清单；原场景、运行入口、规则、画质和采样保持。root 仍唯一运行保护引擎。候选/基线共享入口，真实 90 秒 GPU、结算/重开/释放均需核对；headless 步骤耗时下降不代表帧率已通过。

EXPERIENCE-123 F3完整128已实际通过；physics_review 追加独占 game/tests/test_body_support123.gd/UID，移植靴面法向后接点与实际子步支撑的可移植回归，复用原观察器和断言，不依赖历史日志；不修改已有 support/contact_probe123.gd，生产仍待画面与审查。

EXPERIENCE-123 C7最小组合认领：C6-fuzz2已在保护下启动，40例中实际观察到0/12姿态和19收势失败，完整结果仍待结束。contact_review 仅新增 logs/experience123-fairness/C7/ 及 test_experience123_c7_fuzz.gd/UID：C6 Model/Mounted不改玩法，仅把F3已复验的Body增量与C5世界目标合并，需双向剥离精确证明；不加入质量、新碰撞体或新参数。先原案例0/12/19/35/49/75/111，失败则继续诊断，不放宽门槛。

EXPERIENCE-123 保守渲染诊断入口认领：support_trace 仅新增 game/tests/run_render123.ps1，调用现有 Start-MemoryBound 的 -RenderDiagnostics -IsolatedDesktop（512MiB子进程硬上限；500MiB系统保留/CPU/超时/QA隔离均不改）。仅白名单 test_physical_fuzz115.gd 的有限姿势截图，不允许实际Main对局/性能/导出。保留与run_phys兼容的来源、目标、日志和实际receipt，原runner与所有冻结清单不变。root唯一运行。

run_render123 的有限姿势白名单扩展为原 test_physical_fuzz115.gd 及仅机械工厂继承的 test_experience123_c6_fuzz.gd / test_experience123_c7_fuzz.gd；后两者必须显式携带冻结Input清单。三者均不得创建Main/Battle或作为FPS测量；其他脚本全部拒绝。

EXPERIENCE-123 C8实接触诊断认领：physics_review 仅新增 logs/experience123-tissue/C8/、test_experience123_c8_fuzz.gd/UID；先核实C7-53真实悬腿是否由旧腹部角度代理在无真实接触时施力造成。若成立，唯一候选仅用已有T1实际腿/躯干接触实现替换该代理，保留C7质量、世界控制、关节/材料参数和其余碰撞，不混入T7b整包。先实接触专项与原53，再实际失败四例/35；不扩展多参数矩阵或强制定姿。root仍唯一引擎执行。

C8局部回归认领补充：physics_review 仅新增 game/tests/test_experience123_c8_contact.gd/UID，沿用T1已验证的实际接触梯度/互易检查，重绑冻结C8工厂并加入C7实际穿入硬胸的近膝红例；原fuzz协议不改。

C8只读快照认领：physics_review 仅新增 logs/experience123-tissue/C8_observer/ 与 test_experience123_c8_snapshot.gd/UID；复用原53的实际流程，在age>=5首帧读取胸/骨盆world hull、腰两端、近远腿及实际thigh几何，快照<=20KB。原case/trace必须与C8-case53-1逐值相同；不得改物理/旧驱动/旧报告。由实际SAT几何决定后续，不预先合入T3。

C9真实硬轮廓接触认领：physics_review 仅新增 logs/experience123-tissue/C9/、test_experience123_c9_fuzz.gd/UID、test_experience123_c9_trunk.gd/UID；C8实际单帧快照与原轨迹精确相同，确认胸/骨盆硬轮廓最小SAT交叠15.877px、面积118.394px²，腰铰残差仅0.000924px。唯一新机制为旧T3真实硬胸/骨盆有限互易接触；不引入其它质量、材料、限位或整包T7b。先局部/53及四例，root串行运行。开发文档保存点d86b79e已推送，生产仍C2/Y。

并行回归可移植入口认领：support_trace 仅新增 game/tests/test_mounted_parallel123.gd/UID 及需要的 tests/support/mounted_pair_contract123.gd/UID，移植现有MP2预登记的4自然终局+尾步、严格语义及原13边界，默认用实际生产Model，串行参考只覆写成旧逐侧推进。不得依赖logs/冻结候选、不放宽数值或语义、不改生产，尚未并行的生产必须明确报告未接入而非造通过。root在最终物理基线确定后决定集成和执行。

EXPERIENCE-123 F3正式接入认领（2026-12-04，基线d86b79e）：root独占game/scripts/visual/rider_body114.gd，只应用已通过128例及107张后台截图的F3靴面接点、逐子步支撑与限幅弹力阻尼切线差异；逐字节核对Y基线及F3目标，不引入C5–C9。接入后使用默认生产入口重验材料、支撑、128姿态及实际渲染。旧冻结清单保持原来源，不给新源码沿用旧通过标签。physics_review继续只读分析C9-12/35，support_trace仅制作可移植并行回归。

EXPERIENCE-123 MP2接入准备：root独占game/scripts/core/joust_match.gd，待F3正式128结束后加入已验证的双骑手同回调并行，目标、结果和命中顺序保留；首次集成另跑生产可移植回归和实际画面。contact_review仅新增game/tests/test_mounted_fault123.gd/UID，覆盖调度前失败和已安全join后模拟错误，证明失败不发布、不继续命中/奖励；不真杀测试进程、不运行引擎。生产异常须停止推进；无法证明join完成时仅终止当前游戏进程，不能继续结算或保存。

EXPERIENCE-123 C10最小质量登记候选认领：physics_review仅新增logs/experience123-tissue/C10/及test_experience123_c10_mass.gd/UID、test_experience123_c10_fuzz.gd/UID；保留C9世界控制/真实接触，只抽旧Mass的胸胯分割COM、速度、惯量及Rig/Fallen初始原点读取，不搬旧Model或其他参数。先准备构建与自包含432capture专项，待root正式Model冻结后再生成精确来源清单。任何非正惯量须明确失败，不用clamp掩盖。不得改生产、旧候选、原验收门或运行引擎。

EXPERIENCE-123 新正式来源实景对照：support_trace仅新增logs/experience123-mounted-parallel/MP3_live/及game/tests/test_experience123_mounted_live3.gd/UID。复用此前已审查的原Main/Battle/087机械适配与有界只读生命周期观察；on直接实际生产Model，off仅同生产Model的串行_advance_pair123钩子。不沿用旧MP1子类（重复声明生产新增字段），不改画质、输入、AI、结果、重开或采样协议。先准备构建器，待正式Model复验冻结后生成新manifest；root唯一运行隔离GPU。

C10-49静态盆地只读取证：physics_review仅新增logs/experience123-tissue/C10_observer/及test_experience123_c10_snapshot.gd/UID。一次真实几何快照及最多4个子步的髋/膝/脊柱被动限速触发与角修正、两自接触预算，输出上限30KB；须证明观察前后状态、完整原case/trace不变。先证明是否有约束错误，不改材料/轮廓、不强制定姿。root在MP3四跑结束后运行原49后台画面与该观察入口。

C10只读观察容量修正认领：v1实际运行保留原49物理失败，另出现64条容量不足；旧入口与结果保留。physics_review仅新增C10_observer/r2/与test_experience123_c10_snapshot_r2.gd/UID，将容量改为104以覆盖4子步×5扫×5关节，仍保持总30KB硬门、原物理与四子步范围。root复验后才解释观察结论。

线程错误路径续审：root认领game/scripts/visual/impact_fx.gd，旧双落马调度也在wait失败后继续complete_step，与新骑乘路径的已修问题同类。仅补任务ID检查、失败锁定和本游戏进程终止，错误后不调用complete/finish；正常求解与画质不变。使用原test_parallel117正常路径回归，另由静态控制流复核异常边界，不宣称原生失联线程已实际发生。

双落马异常夹具认领：contact_review仅新增game/tests/test_fall_task_fault123.gd/UID，机械派生当前ImpactFX，仅替换add/wait/stop系统调用的诊断边界；反剥离必须精确一致。有限假身体记录prepare/body.step/complete/finish；真实任务安全join后才注入等待错误，禁止把没有真实join的故障伪装可释放。测试失败后再调用锁定、无后置姿态/信号；只覆盖调度边界，不冒称身体自然动作或原生线程失联验收。
