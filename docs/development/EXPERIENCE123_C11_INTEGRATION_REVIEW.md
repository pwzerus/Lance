# EXPERIENCE-123：C11 最小生产集成预案

本文件是只读集成清单，尚未执行生产修改。C11 的七个重点例通过，但随后完整 128 例、109 次离鞍出现四项失败，**组合未获放行，以下仅为将来复验通过后的移入边界**。候选使用冻结的串行 Model，不能用它整文件替换当前已验证的并行 Model。

实际报告为 `docs/development/logs/phys115-experience123-c11-fuzz1/report.json`：第 4、108、123 例分别在 4.2、4.2、4.3 秒达到原收势条件，超过四秒门；第 113 例在 3.8 秒收势，但核心间隙为 21.1648，触发原支撑门，`unsupported_leg=false`。没有把这四项删除、改阈值或改称通过。M1 的独立 128 例已通过，可以单独审查保存；不需等待组合被接受，也不能将它的通过范围扩写为 C11 已通过。

独立比较先将 C11 的绝对候选 preload 路径归一为生产路径，再比较真实函数、实例状态和发布逻辑。[审计回执](E:/GALUMU/docs/development/logs/experience123-material-contract/audit_c11_integration.json) 与 [完整归一化差异](E:/GALUMU/docs/development/logs/experience123-material-contract/audit_c11_integration.diff) 保存来源散列和准确行号。文中行号指当前生产基线，不是未来移入后的行号。

## 一、Model 只移入握点换算，保留全部并行调度

[joust_match.gd:423](E:/GALUMU/game/scripts/core/joust_match.gd:423) 的 `hand_position` 是唯一需要从候选移入的 Model 算法变化：

```gdscript
var depth = -2.0*float(fighter.get("lane_y",0.0))/maxf(1.0,float(fighter.stats.get("reach",247.0)))
var relative_aim = asin(clampf(sin(float(fighter.aim))/sqrt(1.0+depth*depth),-1.0,1.0))-atan(depth)-angle
```

它替换原 `relative_aim = fighter.aim-angle`，将投影瞄准角还原为握点使用的物理仰角。保留该函数其它握持弧线、已解身体优先路径和返回逻辑；不顺带改变枪长、臂力、镜头或命中阈值。当前 C0 公共输入限幅、C2 初始枪角和其它 Model 方法无需恢复旧版。

以下生产内容必须原样保留：

- `class_name JoustMatch`、生产 preload 路径与 `PairTrace123`。
- `pair_dispatches123`、`pair_waits123`、`pair_completed123`、`pair_fallbacks123`、`pair_trace_fallbacks123`、`pair_cache_fallbacks123`、`pair_wait_errors123`、`pair_active_task123` 八个状态字段。
- `_advance_pair123`、`_start_pair_task123`、`_wait_pair_task123`、`_stop_pair123`、`_worker_pair123`、`_publish_pair123` 六个函数。
- `step` 的错误锁、主线程条件、`_advance_pair123(delta)` 和失败立即返回。
- `_advance_body115` 调用当前 `_publish_pair123`，不改回候选的内联发布块。

独立静态比较已证明：候选 `_advance_body115` 的内联发布尾部与当前 `_publish_pair123` 中的对应发布逻辑完全相同。它不是另一个动作修复，不应再次合并。候选 `step` 的普通循环仅属于旧串行调度，不是需要移入的物理功能。候选头部看似新增的 `mode`／`fighters` 等基础状态在生产中已经存在，只是位于并行函数之后，不能重复声明。

## 二、Mounted、Rig 和 Fallen 的精确改动

| 生产位置 | 需要移入 | 必须保留 |
|---|---|---|
| [mounted_body115.gd:65](E:/GALUMU/game/scripts/core/mounted_body115.gd:65) `_muscles` | 增加 `result.torso_world_angle122=down.angle()`；髋目标从 `DOWN` 改为 `DOWN.rotated(desired_hip)` 的参考轴 | 原清醒判断、插值、臂力、目标角限、有限速度和支撑计算 |
| [rider_rig115.gd:361](E:/GALUMU/game/scripts/core/rider_rig115.gd:361) `body_pose` | 胸块初始绘制原点由 `captured.data.com` 改为 `body.chest_initial123` | 原胸胯蒙皮、腿链、盾与头像变换 |
| [fallen_rider.gd:190](E:/GALUMU/game/scripts/visual/fallen_rider.gd:190) `_setup_shared115` | `com_local114` 使用同一个身体的 `chest_initial123-capture_origin115` | 原身体身份、速度移交、关节及呈现状态 |
| [fallen_rider.gd:256](E:/GALUMU/game/scripts/visual/fallen_rider.gd:256) `_make_body` | `body.build(data)` 后，将 legacy 绘制原点设为 `body.chest_initial123-origin` | 原捕获资料、guide 关闭规则和其余兼容流程 |

这四处必须与 Body 新质心登记一起移入，不能只改 Body 或只改绘制原点。共享身体和 legacy 新建身体两条路径都需要覆盖。候选删除了 `FallenRider` 全局别名以避免测试类冲突；生产必须保留 `class_name FallenRider`。候选 preload 的绝对日志路径、测试工厂和验证类均不进入生产。

## 三、Body 的功能片段

相对当前 F3，C11 Body 有七个原函数变化和十个新增 helper。不能直接从某一旧 U／T 候选整文件恢复；应使用本次 C11 的准确片段并保留当前 F3 已通过的靴接点、最新接触戳、头肩支撑及组织限幅切线修复。

| 原函数／生产行号 | C11 真实变化 |
|---|---|
| [build:233](E:/GALUMU/game/scripts/visual/rider_body114.gd:233) | 按原总质量拆分胸胯；不再以 20 的胸质量下限凭空增加质量。保持声明的合成质心、总惯量和刚体速度场，重登记胸局部锚点、腰铰、硬轮廓与 `chest_initial123`。保留正质量／正惯量断言，不新增隐式夹取。最后准备两个实际接触轮廓缓存 |
| [_solve_joint:593](E:/GALUMU/game/scripts/visual/rider_body114.gd:593) | M1：深膝髋压缩的完整髋／膝梯度，一份原弹性预算；普通阈值外路径保留 |
| [_spine_constraint115:800](E:/GALUMU/game/scripts/visual/rider_body114.gd:800) | 仅骑乘、清醒且有世界躯干目标时，以实际骨盆轴计算相对目标。原 P 响应、有限力矩、速率和角限仍在，不加入世界锁或空中外力矩 |
| [_extension_contact:999](E:/GALUMU/game/scripts/visual/rider_body114.gd:999) | F4：原法向投影后，重算同一个已选头／盾材料点及其滑移，再执行原切向摩擦；不重新选碰撞点、不改摩擦系数 |
| [_damp_joints:1309](E:/GALUMU/game/scripts/visual/rider_body114.gd:1309) | 深膝使用 M1 完整 `Cdot`；保持普通髋拖曳。另外在原近腿接触耗能之后加入真实胸胯接触耗能。其它材料族的限幅问题不扩大处理 |
| [step:1391](E:/GALUMU/game/scripts/visual/rider_body114.gd:1391) | 从本次 `support` 设置骑乘控制开关；每子步重置两类接触预算；在原近腿接触之后求解胸胯接触。离鞍空 `support` 会关闭世界躯干反馈 |
| [_abdominal_contact116:1739](E:/GALUMU/game/scripts/visual/rider_body114.gd:1739) | 以真实近侧大腿采样／硬胸轮廓接触替换原 `hip+spine` 角度代理。沿真实法向互易传递，保持有限材料与单子步预算；不把远腿的二维投影当成同平面实体 |

新增 helper 按完整依赖组移入：

- M1：`_deep_hip_compression123`。
- 近腿／胸：`_prepare_thigh_contact123`、`_chest_sample123`、`_thigh_geometry123`、`_thigh_jacobian123`，配合已替换的 `_abdominal_contact116`。
- 胸／骨盆：`_prepare_trunk_contact123`、`_trunk_geometry123`、`_trunk_gap123`、`_trunk_jacobian123`、`_trunk_contact123`。

`_trunk_gap123` 是真实选中特征的只读间隙计算，供现有梯度检查使用；并非另一份力或独立求解循环。碰撞几何仍是现有硬胸／硬骨盆保留轮廓，不填充柔软腹部桥、不增加远腿假碰撞。

## 四、新状态与线程边界

新增常量 `THIGH_SAMPLES123` 只读。12 个新增实例字段如下：

| 类型 | 字段 | 初始化与所有权 |
|---|---|---|
| 近腿接触缓存 | `thigh_hull123`、`thigh_normals123`、`thigh_length123` | Body `build` 时由本体轮廓构建，后续求解只读 |
| 胸胯接触缓存 | `trunk_hull123`、`trunk_normals123`、`trunk_length123` | 同上，不存入全局或共享静态字典 |
| 单子步预算 | `thigh_normal_impulse123`、`thigh_normal_vector123`、`trunk_impulse123`、`trunk_vector123` | 每个 Body 每子步独立清零和累积，不跨骑手共享 |
| 控制资格 | `mounted_torso_control122` | 每次 `step` 由当前支撑输入设置；不从旧骑乘帧永久继承 |
| 初始胸原点 | `chest_initial123` | `build` 后只读，供 Rig 与 Fallen 注册；不修改传入 capture 字典 |

静态检查没有发现新增共享写入：凸包在初始化阶段由 `Geometry2D.convex_hull` 构建；新增求解 helper 仅使用本体状态和局部数组／字典，不调用绘制节点、资源加载或全局缓存写入。不过，这不替代实际并行验证。

保留当前 MP2 的主线程捕获、HeadFit 预热、全键检查、Trace 启用时串行回退及等待后发布。Mounted 新目标字段属于本次本骑手的字典，不应缓存为全局结果。ImpactFX 已验证的双落马等待失败锁与只终止自身进程逻辑也必须保留，C11 不修改该文件。

新几何在每次约束扫中分配短局部数组／字典，长度有界但会增加热路径工作。必须用实际集成后的重甲对局、双落马检查 CPU 时间和 FPS；不能由串行候选原矩阵通过推断当前并行版本维持 60 FPS。不得通过减少马匹动作、轮廓点或画质掩盖回归。

## 五、建议移入和复核次序

1. 先解决 C11 四项真实失败，再完整复验和检查画面；当前禁止执行组合移入。将来放行时核对五个生产源与下表基线，尤其 M1 若已独立合入，不得重复移入或覆盖其修复。任何新改动先做局部合并，不覆盖来源。
2. 原子移入 Body、Mounted、Rig、Fallen 的相关片段与 Model 握点两行；保持所有生产 class_name／preload 和 MP2 函数原样。保持旧可运行包。
3. 静态审计应得到：Model 只有 `hand_position` 改变；MP2 六函数、八状态、错误锁逐字不变；其它四个源仅有上述物理或原点变化。Candidate 的工厂／清单／别名变换不进入生产。
4. 复验实际生产捕获、共享同体移交和 legacy 原点。原 432 捕获质量专项与实际自接触梯度专项若仍绑定候选清单，需要另建指向新生产来源的严格入口，保留原循环和断言；不能改写旧清单，也不能把旧报告直接改称生产已验。
5. 运行生产默认的材料、接触、原自然矩阵，以及 Mounted／双落马的串并行语义、失败锁和缓存回退检查。用新生产的后台渲染确认改变的姿态及握点，并复测重甲性能。

以上为条件性计划；当前没有实施第 2 步。C11 完整自然结果是四项失败，不能用七重点通过覆盖它。M1 单独已过 128 例、C10 质量专项和 C11 七重点通过，各自只能支持其实际范围。不能据组合的改善宣称 M1 单独解决 C10 第49例。

## 审查基线

| 生产源 | SHA-256 |
|---|---|
| Body | `495e13ee07e7cced3284f2784e64a7efc6612b3c9d2a9f5f3114c81289481105` |
| Model | `7035b51b87ab98dae2ead5889ed0288d8f80b452483a41a92ad32d946c3f6efe` |
| Mounted | `7b0b513486fc1b47886d115de5ffb510905eac04c59e8084f148cf6d1cf0e200` |
| Rig | `dafadd84d5ec5067a93d9f368b59146ee1e4bbcce87c11a63045a34c41cad4e9` |
| Fallen | `7014f187755c657c724c9ac5746e07537f091a4ba7b6a7274b56559da9d6a298` |

C11 清单 SHA 为 `8e8131013132b82f8c9e1c3327cbe7fca44125acea93f6bd9931e8ce6ef85a10`，候选 Body SHA 为 `955b3a0047910dea83dad93db956a7fa94d8eb35fcbea32e43bffae65c2c5e05`。实际执行基线仍应由主任务交接记录中的 HEAD 与未提交工作区共同确定，不能仅凭候选版本名判断。
