# 骑枪与桂冠：开发阶段与市场对标

日期：2026-12-02；MARKET-121；游戏基线：v0.5.0-c8 / f2cba65。

## 骑枪与桂冠：开发阶段与市场对标

MARKET-121 / 决策报告 / 2026年12月2日 / Windows v0.5.0-c8

结论：项目已是内容和系统成形的 Alpha，正在向 Beta 收敛；还不宜称为可付费发布的候选版本。现在最需要补齐的，是玩家对操控、输赢和物理反馈的信任，而不是继续增加装备数量。

本报告采用游戏测评与产品评审视角，结合实际工作区、既有测试记录和 Apple 公开市场资料。它不是新的真人试玩测评，也不是销售预测。游戏没有在本轮启动，未操作用户桌面。

### 三个最重要的判断

| 判断 | 依据与含义 |
| --- | --- |
| 有完整产品基础 | 双模式、成长、80关、四档自由难度、教学与接触复盘均已实现。可以组织有目标的外部试玩。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L04](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md)[L07](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/campaign.gd) |
| 有值得保留的定位 | 历史装备辨识＋有限枪盾操控＋骑乘平衡与连续落马，适合形成“短时、高张力、能复盘”的骑士对决。优势来自组合和完成度，不能宣称独一无二。 |
| 尚未证明核心体验稳定 | 最新包缺新人独立试玩和听音验收；重甲尚非稳定60FPS；左右公平性、催马策略及首次接触的视觉解释仍有未闭环项。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L02](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/FEEL120_REVIEW.md)[L03](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/PHYS117_REVIEW.md) |

### 建议下一里程碑

做一个无需开发者陪同解释、陌生玩家能顺利完成的20分钟体验段：学会一枪 → 赢下入门对局 → 理解一次失利 → 换装应对新对手 → 主动再玩。该体验段通过后，再扩大内容、定价和 iOS 投入。20分钟是本项目建议范围，不是行业统一标准。

> 口径：基线 codex/v0.5，HEAD f2cba65；最新包 c8，运行源码 2c345eb。市场检索日为2026-12-02；历史榜采用2023至2025年度榜单，Apple未披露准确统计截止日。本文不估算销量、营收或成功概率。

## 01 / 我们到底在哪个开发阶段

以功能完成度、体验可信度和发布准备度分开判断

| 阶段（本报告定义） | 当前状态 |
| --- | --- |
| 原型：验证能否玩 | 已越过。对冲、规则、输入、命中与结算形成完整循环。 |
| 垂直切片：一小段代表性体验 | 功能广度已超过切片；但“少量内容也足够清楚、自然、好玩”的质量验收仍须补做。 |
| Alpha：主要系统与内容成形 | 当前最合适定位。人体、难度与命中解释仍有重要调整；不是仅做收尾。 |
| Beta：规则基本稳定，系统性验证 | 尚未进入充分可证的Beta。缺同版完整成长、外部新人、跨机器及更长资源测试。 |
| 发布候选：目标设备可交付 | 未达到。Windows用户体验与性能门尚未闭环；iOS更没有实机与发布证据。 |

### 不要把“已经做了”和“已经好用”混为一谈

| 维度 | 已经具备 | 仍需证明 |
| --- | --- | --- |
| 核心战斗 | 竞技场／实战、有限枪盾运动、身体支撑与落马 | 正常播放时能辨认擦过、盾挡、实击及离鞍原因 |
| 教学与难度 | 8步完整教学、3步专项、自由四档 | 新人无需口头提示能学会；四档递增而非突然压制 |
| 成长内容 | 8章80关、购买、收藏与存档 | 最新身体架构下全程复验；跨章产生新决策 |
| 视听与技术 | 多步态、材质命中声音、后台实际渲染 | 自然感与重量感的真人认可；稳定帧时间 |

> 证据边界：旧版 .59-c1 完成80首通、92场、21次购买，证明成长链可运行；不能把它改写成c8全程通过。c8近期证据包括教程、自由对战、接触复盘与极端姿势。最新包未经过真人手感／听感验收。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L04](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md)

## 02 / Apple 历史榜告诉了我们什么

美国区 iPhone 年度付费游戏下载榜；下表是选取的6个案例，不是整个榜单

| 作品 | 2023 | 2024 | 2025 |
| --- | --- | --- | --- |
| Minecraft | 1 | 1 | 1 |
| Geometry Dash | 3 | 3 | 5 |
| Plague Inc. | 7 | 7 | 4 |
| Bloons TD 6 | 4 | 5 | 6 |
| Stardew Valley | 11 | 9 | 7 |
| Balatro | 未列前20 | 15 | 2 |

数据来自 Apple 原始榜单，名次按页面顺序记录。[S01](https://apps.apple.com/us/story/id1719170084)[S02](https://apps.apple.com/us/iphone/story/id1778540703)[S03](https://apps.apple.com/us/iphone/room/6756363168) Apple 将此类年榜描述为下载榜；它不是收入榜、利润榜，也不是纯单机或纯离线榜。[S04](https://www.apple.com/newsroom/2024/12/apple-reveals-2024s-most-downloaded-apps-and-games-on-the-app-store/) Minecraft、Bloons TD 6 等含多人玩法，不能把整张榜当作“苹果单机市场份额”。

### 能得出的结论

五款所选老作品连续三年进入前11，说明付费游戏下载榜存在长线产品；Balatro从2024年第15升至2025年第2，说明新作品也可能进入头部。这只是名次变化，不能推出下载量增加多少或收入翻了几倍。

设计启示（推断）：清晰的核心动作、能反复学习的系统、长期积累的内容与可识别的风格，是值得拆解的方向。既有品牌、PC口碑、发行资源和多年更新也会影响结果，不能把排名全归因于某一设计。

### 不能得出的结论

没有公开且可核对的同口径销量、留存、获客成本、广告收入或利润，本报告不据此给项目估值。六个成功案例存在选择偏差，不能用它们推算新独立游戏的成功率。也没有核实2026完整年度榜，故不把当日分类排名冒充年榜。

> Apple设计奖与下载榜分开使用：Balatro获2025年设计奖，可作为设计认可的证据；不等于销售额排名。[S12](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/) 我们的优先任务是让核心体验成立，不是照搬排行榜品类。

## 03 / 同类与邻近作品：公开数据快照

美国 App Store，检索日2026-12-02；评分数量为商店展示值，K为约数

| 作品／关系 | 价格模式 | 评分／数量 | 页面体积 |
| --- | --- | --- | --- |
| Bloody Bastards<br>邻近：像素物理近战 [S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099) | 免费＋内购 | 4.8 / 48K | 392 MB |
| Knight Lancer<br>直接：横版骑枪对冲 [S06](https://apps.apple.com/us/app/knight-lancer/id6476990318) | 免费＋内购 | 4.7 / 11K | 434.2 MB |
| Joust Legend<br>直接：骑枪时机与瞄准 [S07](https://apps.apple.com/us/app/joust-legend/id680539008) | US$2.99＋内购 | 4.0 / 433 | 403.4 MB |
| Soul Knight<br>邻近：像素动作与成长 [S08](https://apps.apple.com/us/app/soul-knight/id1184159988) | 免费＋内购 | 4.8 / 128K | 1.6 GB |
| Dead Cells<br>邻近：动作学习与重玩 [S09](https://apps.apple.com/us/app/dead-cells/id1389752090) | US$3.99＋内购 | 4.8 / 12K | 1.9 GB |

这些数量是评分数，不是文字评论数，更不是下载量。免费、付费、上线时间与地区不同，不宜横向计算“谁赚得更多”。Knight Lancer直开详情失败，采用公开搜索索引（显示5天前抓取）；其余取详情页。价格及体积可能随更新或促销变化。

### 如何选对参照物

| 参照对象 | 应该学什么 | 不宜照搬什么 |
| --- | --- | --- |
| Knight Lancer | 同为骑枪题材，叙事任务、自由对战、落马物理和明确重击卖点。[S06](https://apps.apple.com/us/app/knight-lancer/id6476990318) | 把它的付费、多人或关卡数量直接当成我们的目标 |
| Joust Legend | 把对冲组织成有限时机与瞄准选择；使用装备身份感。[S07](https://apps.apple.com/us/app/joust-legend/id680539008) | 卡牌／数值加成造成的公平感问题 |
| Bloody Bastards | 手部控制、物理反应与角色装备共同形成辨识度。[S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099) | 只增加摇晃、血量或混乱，误以为这就是打击感 |
| Soul Knight／Dead Cells | 减少输入负担、失败后继续学习与改变打法。[S08](https://apps.apple.com/us/app/soul-knight/id1184159988)[S09](https://apps.apple.com/us/app/dead-cells/id1389752090) | 照搬双摇杆或扩大到本项目没有授权的近战系统 |

> 直接对冲竞品不是本报告已证实的年度畅销冠军。Knight Lancer有较多公开评分与编辑推荐，Joust Legend提供题材参照；两者都缺可核对的收入数据。Bloody Bastards、Soul Knight含多人功能，本报告只借鉴其单人体验。包体大小也不等于运行内存。

## 04 / 受欢迎作品的共同做法与玩家抱怨

机制学习是评审推断；评论是个案线索，不是总体满意度调查

| 可借鉴的做法 | 对应产品证据 | 对我们的含义 |
| --- | --- | --- |
| 让第一项动作容易开始 | Geometry Dash采用简单触控并提供练习模式。[S10](https://apps.apple.com/us/app/geometry-dash/id625334537) | 先教稳定持枪与有效接触，再引入疲劳、平衡和装备取舍 |
| 让辅助降低负担 | Soul Knight有自动瞄准；Dead Cells提供自动攻击、可调触控及手柄选项。[S08](https://apps.apple.com/us/app/soul-knight/id1184159988)[S09](https://apps.apple.com/us/app/dead-cells/id1389752090) | 保留有限枪盾运动，但用明确目标反馈帮助学习；辅助不应掩盖真实规则 |
| 让重玩改变决策 | Balatro围绕组合构筑；Dead Cells强调路线、武器与学习。[S11](https://apps.apple.com/us/app/balatro/id6502453075)[S09](https://apps.apple.com/us/app/dead-cells/id1389752090) | 下一匹马、下一面盾应改变打法，不能只有更大数值 |
| 让失败可解释 | 上述作品的机制及用户反馈共同指向可学习的重复尝试 | 玩家应知道是枪线、角度、盾挡还是失衡，并有一个能执行的改法 |

### 本轮复核的8条可见评论：主要警讯

取Bloody Bastards与Joust Legend美国页面各4条可见评论，按作者和日期去重；页面重复展示不重复计数。评论跨多年，不能认定其中抱怨仍是当前版本缺陷。[S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099)[S07](https://apps.apple.com/us/app/joust-legend/id680539008)

| 个案主题 | 本项目应避免的对应问题 |
| --- | --- |
| Bloody Bastards：打法自由受到喜爱；也有人抱怨强盾套路、等级装备差与姿态漏洞 | 身体物理要可读；强盾和高等级不应消除反制。多人投诉不能直接套成单人难度结论。 |
| Joust Legend：时机玩法受肯定；有人抱怨AI卡牌优势、购买按钮价格难辨、重复内容和穿模 | 不要让玩家怀疑AI作弊；把价格、购买条件、首个接触和落马原因显示清楚。 |

> 此前项目还整理过40条跨App Store／Steam／Reddit研究记录，属于策划选例，不是40名独立玩家，也不是随机样本；本轮只用作风险检索，不合并计算比例。[L10](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/PLAYER_FEEDBACK_RESEARCH.md) 公开评分高不代表没有严重个案问题；我们需要自己的匿名试玩数据。

## 05 / 我们的特点在哪里

最强定位建议：能看懂、能反制、有历史身份的骑枪物理对决

| 特点 | 已有基础 | 成为卖点还差什么 |
| --- | --- | --- |
| 一次接近中的攻防张力 | 催马、姿态、持枪、盾防与有限移动时间 | 正常速度下读得懂，不依赖菜单补课 |
| 历史装备与骑士身份 | 英格兰、法兰西、德意志、意大利四国系列 | 轮廓与年代辨识；来源可靠不等于数值或物理绝对写实 |
| 连续骑乘与落马 | 身体支撑、冲击传递与离鞍延续 | 反应自然、命中方向可信；避免蜷团与僵硬收势 |
| 成长中的取舍 | 十马、轻重装备、疲劳与机动的关系 | 至少数种策略可用；避免固定护胸或固定催马时机统治 |
| 竞技与实战两种风险 | 非致死竞技场与可致死实战 | 风险说明清楚，实战不能重新退化为无脑瞄头 |

内容计数：四国系列有24种头盔、24种胸甲、72个骑枪配置；另有10匹共通坐骑与80关。旧藏兼容合并后总目录数量不同，不能混用。10匹马使用4套马皮；72项骑枪不等于72种独立操作。[L05](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/data/equipment_expansion.json)[L06](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/catalogue.gd)[L07](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/campaign.gd)

![c8既有接触复盘画面](../../docs/research/MARKET121_contact_review.png)

> 图：c8既有后台实际渲染的接触复盘，不是本轮新试玩。它已经能解释双方接触；下一步须让战斗画面本身也能说明原因，复盘用于学习，而不是修补每一次困惑。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)

## 06 / 优先补的缺口：先做体验闭环

优先级按流失风险与当前证据排序，不代表本轮已修改代码

| 优先级／问题 | 现有证据与影响 | 下一项具体工作 |
| --- | --- | --- |
| P0 / 命中看不懂 | 首次接触后枪杆仍可能重叠身体；玩家会把后续画面当成再次命中。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md) | 以首次接触为核心统一动画、标记、声音与复盘；做无提示辨认测试。 |
| P0 / 新人难度与公平 | 四档已做，近期代理可赢，但不代表新人能赢；双侧支撑与催马策略仍有风险。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L03](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/PHYS117_REVIEW.md) | 同装、同延迟、交换左右侧做策略对照；再测陌生玩家前3场。 |
| P0 / 动作与声音说服力 | 已有多步态及受力系统；缺最新版本真人连贯动作与听音验收。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L08](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/visual/horse_gait.gd) | 连续看起步、加速、接触、落地；闭眼辨认盔／甲／盾，检查音量与材质差异。 |
| P0 / 卡顿与资源信任 | c7重甲均值56.90FPS，P99帧时间31.985ms、最大57.976ms；仍非稳定60。[L02](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/FEEL120_REVIEW.md) | 同版包覆盖轻重甲、落马、重开、军械库与长跑；保留画质并找长帧来源。 |
| P1 / 成长的新鲜感 | 80关链有旧版证据，但数量不足以证明中后期有新选择。[L04](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md) | 复核现有章节与对手习惯是否可辨认；记录主动换装、策略变化与重复感，再调整。 |
| P1 / 交付完整性 | 最新完整成长、第二台机器与手机实机证据不足。[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)[L11](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/VALIDATION.md) | 先做Windows干净安装、存档、更新、输入及跨机回归，再排iOS里程碑。 |

### 两条止损线

第一，别为了让新人赢而悄悄改变玩家与AI的公共伤害／损坏规则。优先降低AI反应、装备压制与组合复杂度，并在入门档明确提示。第二，别用更猛烈的震屏掩盖接触错误。震动、慢动作、身体受力和声音应共同指向同一次碰撞。

> 已有内存修复和数分钟稳定记录是积极证据，但不能据此宣称历史40GB问题的所有路径均已排除。后续仍应保留保护与资源趋势监测。[L03](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/PHYS117_REVIEW.md)

## 07 / 怎样验收：从“断言通过”转向玩家可理解

以下是本项目建议门槛，须在测试前固定；不是Apple规定或行业认证

| 验证 | 建议方法与暂定门槛 | 不能据此宣称 |
| --- | --- | --- |
| 首次学习 | 8至12名未接触项目的目标玩家；目标至少80%无口头提示完成8步教学，单列第7步实击、第8步支撑格挡的完成率 | 前三项输入教学通过就代表学会攻防；小样本等于总体留存 |
| 命中与失利辨认 | 混合盾心、擦边、躯干、头部和失衡片段；至少80%首次回答正确，并说出一种下次调整 | 看复盘能答题等于战斗时能看懂 |
| 入门难度 | 先测前3场；目标多数人3次尝试内至少赢1场；同时记录输入失误与不理解判定 | 所有人必须赢；自动代理胜率等于新人胜率 |
| 策略与双侧公平 | 相同装备／种子／观察延迟交换左右；每种策略先做至少50组配对筛查，异常再加样本 | 50组能证明绝对平衡；统计差异必然是bug |
| 自然动作与声音 | 正常速度连续看10段不同速度／接触；另做三种材质盲听。记录悬腿、穿模、机械震颤和无法辨识处 | 逐帧无断裂就等于动作自然 |
| 性能与资源 | 固定设备、分辨率和保护配置；每档30分钟，重点看P95/P99与内存趋势。60FPS目标用16.7ms帧预算分析 | 平均60就没有卡顿；Windows内存数字适用于所有iPhone |
| 重玩意愿 | 20分钟后不给奖励，询问愿不愿继续，并观察是否主动再开；记录原话与退出原因 | 口头“挺好”或一次继续就等于D1／D7留存 |

每位玩家分开记录：首次接触本项目与否、操作设备、教学完成时间、胜负、所理解的失利原因、主动换装、退出点。先保留原始观察，再归纳，不由开发者边教边替玩家解释。

> 阻断发布的情况：可稳定复现的判定／显示矛盾、存档丢失、无法继续流程、频繁长帧或资源持续增长。小样本结果偏差大，比例仅用于决定下一轮修什么；不能用“过线”替代专业判断。

## 08 / 后续路线与商业选择

先Windows核心体验，再扩内容；iOS是单独验证的产品交付

| 顺序 | 交付物 | 进入下一步的条件 |
| --- | --- | --- |
| 1. 锁定体验段 | 教学＋前三场＋一次装备选择＋一个有不同习惯的对手 | 陌生玩家看得懂，失败后能主动调整；主要P0已闭环 |
| 2. 做清楚攻防反制 | 轻重盾、头胸空当、速度／稳定／疲劳的对照场景 | 不同局面有不同有效选择，而非永远护胸、追头或最后催马 |
| 3. 审查完整成长 | 最新版新档跨章及完整回归；定位重复感并调整，保留关键挑战 | 成长节奏无突刺、存档可靠；新装备确实改变决策 |
| 4. Windows发布候选 | 干净安装、跨机性能、输入、退出恢复及发布说明 | 可重复安装与游玩，列清最低／推荐设备和剩余限制 |
| 5. 再推进iOS | 真实触控、手机帧率／发热／内存、前后台恢复与TestFlight | 实机通过；不能以Windows包或合成触控代替 |

### 商业模式：目前应做假设，不应做收益承诺

付费榜说明付费下载产品仍有需求；Bloody Bastards、Knight Lancer等免费加内购作品则说明不同模式可以并存。[S03](https://apps.apple.com/us/iphone/room/6756363168)[S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099)[S06](https://apps.apple.com/us/app/knight-lancer/id6476990318) 现有数据不足以为我们确定最佳售价、广告频率或付费率。应在核心体验验证后，分别测试买断／免费体验后一次解锁／可选奖励广告的接受度。

此前“每20次对冲播放30秒广告”的想法尚无本项目数据支持。强制中断可能影响连续尝试的节奏，尤其玩家刚失败时。若将来测试广告，应测退出率与满意度，且离线核心流程不依赖广告是否成功加载；本报告没有改变既定商业方案。

### 本阶段暂不扩展

不以多人、开放世界、拔刀近战、更多国家或大量新数值来解决当前的理解与公平问题。它们会扩大测试面，却不直接修复“我为什么只擦过”“为什么近满血落马”的核心困惑。

> 一个可用的产品承诺：用有限的枪盾操控读懂对手，用一次有重量的接触改变战局；每次失败都知道下次能怎么做。它比“完全真实”“装备最多”更可验证。

## 09 / 公开数据来源与使用方式

所有链接可点击；检索日2026-12-02，原页面可能随后更新

[S01](https://apps.apple.com/us/story/id1719170084) Apple 美国 2023 年游戏榜单

[S02](https://apps.apple.com/us/iphone/story/id1778540703) Apple 美国 2024 年 iPhone 游戏榜单

[S03](https://apps.apple.com/us/iphone/room/6756363168) Apple 美国 2025 年 iPhone 付费游戏榜单

[S04](https://www.apple.com/newsroom/2024/12/apple-reveals-2024s-most-downloaded-apps-and-games-on-the-app-store/) Apple：2024 年度下载榜口径说明，2024-12-16

[S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099) Bloody Bastards，美国 App Store

[S06](https://apps.apple.com/us/app/knight-lancer/id6476990318) Knight Lancer，美国 App Store

[S07](https://apps.apple.com/us/app/joust-legend/id680539008) Joust Legend，美国 App Store

[S08](https://apps.apple.com/us/app/soul-knight/id1184159988) Soul Knight，美国 App Store

[S09](https://apps.apple.com/us/app/dead-cells/id1389752090) Dead Cells，美国 App Store

[S10](https://apps.apple.com/us/app/geometry-dash/id625334537) Geometry Dash，美国 App Store

[S11](https://apps.apple.com/us/app/balatro/id6502453075) Balatro，美国 App Store

[S12](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/) Apple 2025 年设计奖，2025-06-03

### 来源层级与选择方法

年榜使用Apple官方美国页面，选取连续出现的五款作品及上升案例Balatro；这是一组设计参照，不是代表所有付费游戏的统计抽样。竞品选择两个直接骑枪产品、一个物理近战参照、两个动作与成长参照。

商店页面的产品描述用于确认其宣称功能，评分用于描述公开用户评价规模；玩家评论用于发现问题假设。它们不能替代对竞品的独立试玩，也不能证明当前版本每个细节。没有购买第三方销量估算服务，没有将宣传语当作销量证据。

> 本轮8条评论的去重键为“产品＋作者＋日期”；Bloody Bastards作者：Gage850、Ogspon、ThatPersonRobert、TrickNova。Joust Legend作者：PlasmaJedi、Mrdarkler、PriorHercules37、Jpharrison05。Ogspon页面只显示May21，年份不推定。公开页面选择性展示，不能报告“多少比例玩家抱怨某问题”。

## 10 / 项目证据、局限与交付范围

“已经实现”“既有测试通过”“本轮审查意见”在报告中分别表达

[L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md) 最新交接与证据范围：docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md

[L02](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/FEEL120_REVIEW.md) 最新体验修复审查与性能记录：docs/development/FEEL120_REVIEW.md

[L03](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/PHYS117_REVIEW.md) 人体物理、内存与策略风险审查：docs/development/PHYS117_REVIEW.md

[L04](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md) 旧版 80 关完整成长验证：docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md

[L05](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/data/equipment_expansion.json) 四国装备扩展数据：game/data/equipment_expansion.json

[L06](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/catalogue.gd) 装备合并与旧藏兼容：game/scripts/core/catalogue.gd

[L07](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/campaign.gd) 战役章节与关卡：game/scripts/core/campaign.gd

[L08](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/visual/horse_gait.gd) 马步实现：game/scripts/visual/horse_gait.gd

[L09](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/requirements/WINDOWS_PRODUCT_PLAN.md) Windows 产品计划：docs/requirements/WINDOWS_PRODUCT_PLAN.md

[L10](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/PLAYER_FEEDBACK_RESEARCH.md) 既有玩家反馈研究，2026-10-24：docs/PLAYER_FEEDBACK_RESEARCH.md

[L11](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/VALIDATION.md) 平台与触控验证边界：docs/development/VALIDATION.md

### 本轮实际做了什么

核对分支、HEAD、启动入口、最新交接和相关代码／数据；审阅既有测试及公开来源；独立交叉检查阶段判断与数量口径；生成本报告和数据表，并渲染检查PDF。未启动游戏、未接管屏幕、未改动游戏代码、存档、启动器或内存保护。

### 仍然不能回答的问题

我们还不知道陌生玩家实际留存、愿付价格、获客成本和推荐意愿，也没有最新包外部真人的操控与声音验收。报告因此不提供完成百分比、综合分、预计收入或“已达到商业成功标准”的结论。

> 下一步建议：先用当前c8做一轮不提示答案的新人观察，结合本报告P0清单形成具体修复任务；不要把“写完报告”当作这些问题已经解决。后续设计变更须按项目流程认领并更新交接。

## 来源索引

- [S01](https://apps.apple.com/us/story/id1719170084) [Apple 美国 2023 年游戏榜单](https://apps.apple.com/us/story/id1719170084)
- [S02](https://apps.apple.com/us/iphone/story/id1778540703) [Apple 美国 2024 年 iPhone 游戏榜单](https://apps.apple.com/us/iphone/story/id1778540703)
- [S03](https://apps.apple.com/us/iphone/room/6756363168) [Apple 美国 2025 年 iPhone 付费游戏榜单](https://apps.apple.com/us/iphone/room/6756363168)
- [S04](https://www.apple.com/newsroom/2024/12/apple-reveals-2024s-most-downloaded-apps-and-games-on-the-app-store/) [Apple：2024 年度下载榜口径说明，2024-12-16](https://www.apple.com/newsroom/2024/12/apple-reveals-2024s-most-downloaded-apps-and-games-on-the-app-store/)
- [S05](https://apps.apple.com/us/app/bloody-bastards/id1593430099) [Bloody Bastards，美国 App Store](https://apps.apple.com/us/app/bloody-bastards/id1593430099)
- [S06](https://apps.apple.com/us/app/knight-lancer/id6476990318) [Knight Lancer，美国 App Store](https://apps.apple.com/us/app/knight-lancer/id6476990318)
- [S07](https://apps.apple.com/us/app/joust-legend/id680539008) [Joust Legend，美国 App Store](https://apps.apple.com/us/app/joust-legend/id680539008)
- [S08](https://apps.apple.com/us/app/soul-knight/id1184159988) [Soul Knight，美国 App Store](https://apps.apple.com/us/app/soul-knight/id1184159988)
- [S09](https://apps.apple.com/us/app/dead-cells/id1389752090) [Dead Cells，美国 App Store](https://apps.apple.com/us/app/dead-cells/id1389752090)
- [S10](https://apps.apple.com/us/app/geometry-dash/id625334537) [Geometry Dash，美国 App Store](https://apps.apple.com/us/app/geometry-dash/id625334537)
- [S11](https://apps.apple.com/us/app/balatro/id6502453075) [Balatro，美国 App Store](https://apps.apple.com/us/app/balatro/id6502453075)
- [S12](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/) [Apple 2025 年设计奖，2025-06-03](https://www.apple.com/newsroom/2025/06/apple-unveils-winners-and-finalists-of-the-2025-apple-design-awards/)
- [L01](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md) [最新交接与证据范围](../../docs/collaboration/handoffs/2026-12-01-FEEL-120-Codex.md)
- [L02](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/FEEL120_REVIEW.md) [最新体验修复审查与性能记录](../../docs/development/FEEL120_REVIEW.md)
- [L03](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/PHYS117_REVIEW.md) [人体物理、内存与策略风险审查](../../docs/development/PHYS117_REVIEW.md)
- [L04](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md) [旧版 80 关完整成长验证](../../docs/collaboration/handoffs/2026-11-20-QA-111-Codex.md)
- [L05](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/data/equipment_expansion.json) [四国装备扩展数据](../../game/data/equipment_expansion.json)
- [L06](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/catalogue.gd) [装备合并与旧藏兼容](../../game/scripts/core/catalogue.gd)
- [L07](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/core/campaign.gd) [战役章节与关卡](../../game/scripts/core/campaign.gd)
- [L08](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/game/scripts/visual/horse_gait.gd) [马步实现](../../game/scripts/visual/horse_gait.gd)
- [L09](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/requirements/WINDOWS_PRODUCT_PLAN.md) [Windows 产品计划](../../docs/requirements/WINDOWS_PRODUCT_PLAN.md)
- [L10](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/PLAYER_FEEDBACK_RESEARCH.md) [既有玩家反馈研究，2026-10-24](../../docs/PLAYER_FEEDBACK_RESEARCH.md)
- [L11](https://github.com/pwzerus/Lance/blob/f2cba65b83b12712b51cab837ffbe22633115ec5/docs/development/VALIDATION.md) [平台与触控验证边界](../../docs/development/VALIDATION.md)
