# EXPERIENCE-122 恢复后台验证专项复核

审查日期：2026-12-03。审查者：Codex / support_trace。文件由 root 分配；本次仅离线读取源码、报告、保护日志及 PNG 文件头，未启动引擎、未接管屏幕、未修改生产代码或 Git 索引。

## 结论

U 的五个失败姿势在隔离 GPU 中得到精确复现。五份 case 记录及其完整 trace 与原 128 例对应项逐值相等，原六项断言失败也完全保留。图像已生成、隔离桌面已关闭，但测试退出码是 **1**，不能写成运行通过或姿势验收通过。

本轮新增 QA 工具可以作为诊断工具随提交保留。依赖的项目内父脚本存在，GDScript 文件均配有 UID；Python 汇总器仅使用标准库，已通过 AST 解析和六份实际报告的离线检查。候选驱动依赖本地冻结清单、候选源码和轨迹，不能宣称 Git 新检出后无需准备这些材料即可运行。

`test_experience122_lane_body.gd` 在 u4 后增加了「非生产工厂必须恰好匹配一条声明链」检查。初审没有把 u4 的通过转给修改后的字节；随后 u5 已按当前 SHA 完成 60 对检查，来源缺口现已补齐。V 的独立 128 例仍有 11 项失败，涉及 8 个 id，包含未受击提前掉落，U 和 V 均不接受合入。U 的十张自然姿态截图渲染完成，但不是连续动画验收。追加证据见文末。

## U 五个失败姿势的精确复现

对照输入：

- 原 128 例：`docs/development/logs/phys115-experience122-fuzz-u2/report.json`，SHA-256 `ac7f8218246761798d41fefe8711dc7f7e6a757534bd604ee42b4e2308b22ec8`。
- 隔离 GPU 五例：`docs/development/logs/phys115-experience122-fuzz-view-u1/report.json`，SHA-256 `1146776c7717b3ed92ab0ef9aff3179d9f31f9bbdaf3356f59f5ec1802065587`。

按 id 查找原 case 后，比较 case 的完整字典，包括装备、力、朝向、离鞍时间、收势结果、原始骨长误差、所有 trace 点位与速度。本次五个 case 均不含 `profile117`，因此实际比较没有删除任何 case 字段。顶层 `candidate122` 来源记录不属于物理结果；总 case 数和 releases 因选择五例而不同，不用于全报告恒等断言。

| id | 完整 case / trace | trace 条数 | PNG 数 | 离鞍时间（秒） | settled_at（秒） | final_gap | 原失败原因 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 0 | 逐值相等 | 14 | 20 | 1.408333 | 3.5 | 14.908712 | 支撑间隙超过 14 |
| 12 | 逐值相等 | 16 | 22 | 1.408333 | 3.9 | 15.259659 | 支撑间隙超过 14 |
| 19 | 逐值相等 | 21 | 27 | 1.458333 | 5.1 | 0.007439 | 超过 4 秒收势门槛 |
| 53 | 逐值相等 | 23 | 30 | 1.708333 | -1（观察期内未收势） | 0 | 超时，且 unsupported_leg 为 true |
| 79 | 逐值相等 | 12 | 19 | 1.65 | 3.0 | 16.215700 | 支撑间隙超过 14 |

五例 `transfer_error` 均为 0。两份报告的 `failures` 数组均为以下六项，顺序和文本相同：

```text
Unsupported shared-body pose: 0
Unsupported shared-body pose: 12
Four-second shared-body rest: 19
Four-second shared-body rest: 53
Unsupported shared-body pose: 53
Unsupported shared-body pose: 79
```

共核对 118 个 PNG，PNG 签名与 IHDR 均为 1280×720。此处证明文件数量、类型和尺寸，不代替逐张像素审阅、连续动作评估或真人试玩。截图是原模拟按既有间隔渲染的结果；数值恒等检查没有发现渲染改变这五例物理轨迹。

### 保护与进程结果

| 项目 | 原 128 例 | 隔离 GPU 五例 |
| --- | --- | --- |
| 保护日志预算 | Job 512 MiB，系统余量 500 MiB | Job 1024 MiB，系统余量 500 MiB |
| 日志采样私有内存峰值 | 146.8 MiB | 488.7 MiB |
| 结束记录 | `EXIT code=1 seconds=364.5` | `EXIT code=1 seconds=25.6` |
| 隔离桌面 | headless，无隔离桌面关闭记录 | `QA_DESKTOP_CLOSED=True` |
| 报告 passed | false | false |

GPU 日志明确写有 `not switched to input desktop`；本次没有接管用户输入桌面。其 engine.log 有一条 `Can't create shader cache folder ... user://`，图形后端仍完成上述截图。receipt 中 `cache_warning_count=1`、`unexpected_engine_error=true`、`guardian_exit_zero=false` 原样保留；不能把该回执描述为零错误通过。原 128 例 engine.log 没有额外脚本报错，但同样以失败断言退出。

两次 target.json 的 64 个生产源码／数据指纹均与审查时的实际工作区一致。内存数字是保护器采样峰值，不是瞬时峰值保证，也不是长期泄漏已排除的证明。

## 新增 QA 工具的依赖与可提交范围

审查范围为 `.gitattributes` 中「resumed EXPERIENCE122 physics diagnostics」段列出的 12 个 GDScript 和一个 Python 文件。所有 GDScript 均有对应 `.uid`，直接 `res://` 依赖全部存在。

| 工具组 | 必要依赖与边界 |
| --- | --- |
| support / force / capture | `support_trace → counter_guard → counterplay_trace`；force 继承 support，capture_support 继承 force，capture_candidate 继承 support。上述新增父子驱动须一并提交；不能只提交最后一层。 |
| render_support | 使用原 `rider_view.gd`，读取指定报告中的十份真实值快照；`get_var(false)` 禁止对象反序列化，检查快照 SHA、字节数、身份、时间和渲染源码指纹。 |
| hip_target / spine_pd / joint_pd / support_friction / torso_sensing | 使用项目内原 Model、Catalogue 或 Body，并在运行时显式选择已冻结候选。局部几何或单步求解通过不等于自然动作通过。 |
| physical_fuzz | 继承已跟踪的 `test_physical_fuzz115.gd`；原 `test_support115.gd` 也已跟踪。候选选择只替换完整 Model/Mounted/Body 工厂，原随机顺序、900 tick、转交、4 秒收势和支撑断言保持。 |
| lane_body | 项目内依赖存在；实际加载的 Model/Mounted/Body 必须属于同一已核对清单。u4 后增强严格匹配检查，u5 已补齐当前字节的引擎回执。 |
| summarize_support | 标准库 `argparse`、`hashlib`、`json`、`math`、`pathlib`、`sys`，不调用引擎、网络或第三方包。 |

只读 `git ls-files` 已确认 `test_experience122_counter_guard.gd`、`test_counterplay_trace122.gd`、`test_physical_fuzz115.gd` 和 `test_support115.gd` 属于已跟踪依赖。本审查没有暂存或提交文件。

候选 N/P/R/S/U/V/O 等位于本地 `docs/development/logs/experience122-*` 路径，部分驱动还校验固定 manifest SHA。保留这些前置要求是来源保护，不应为使新检出「直接能跑」而跳过 SHA 或改为隐式生产回退。提交交接应区分可携带的 QA 源码与仍留在本地的候选输入、二进制快照、大轨迹和图片。

### 源码与运行证据的对应范围

- Python 当前 SHA 为 `a45265f588bd06e0a45f212e6ff516258de820bd1c8715f164b6aaadb752c2a6`。本轮离线 AST 解析成功；现存 metrics-r2 的六份报告审计与防覆盖实测见下节。
- support、capture、render、hip、spine、joint、friction、torso 和 physical_fuzz 的当前驱动 SHA 均能对应既有实际运行来源。physical_fuzz 对应的运行是断言失败，证明解析和执行到位，不能写成规则通过。
- force 作为继承父脚本，来源 SHA 由 force-e2 的 `force_observer122.driver_sha256` 记录，不能只查最外层 `external_driver_chain` 就认定它未执行。
- lane-u4 的驱动 SHA 为 `4ea49cbd2b7e20692801d2e09da013c47f1d35aac9853ad495e25dd843d8d37f`；当前 SHA 为 `2e7e4c5adacea934997cba38e9ad5ea6a10766d4def89d11db3005ed57c79722`。差异为 root 确认的严格工厂匹配检查增强，已由文末 u5 新回执覆盖。
- 本子任务没有再次调用 Godot 编译器。静态可读和已有来源对应不是本轮重新编译的声明。

## 有限内存与汇总器复核

support 观察器最多四行、每行 1400 个 post-step 加一份初始化记录；每帧立即写 JSONL，每 120 行 flush，最终报告只留 sidecar 描述符，不把全部轨迹重新组织成巨型 pretty JSON。原先发生分配失败的旧实现和失败日志仍保留，不能将旧失败算为四行完成。

force 仅保留当前 tick 的记录，单身体每步上限 512；capture 仅十个既定时刻，逐份保存值快照。render 每次建立一组固定尺寸视口，释放后才处理下一快照。physical_fuzz 的 count 上限 128、单例循环上限 900 tick，每 30 tick 才保存一条落马 trace，场景逐例释放。上述工具保留 Start-MemoryBound 和隔离 QA 存档要求，没有关闭或提高保护限额。

Python 汇总器的关键限制：

- 输入报告逐份处理，原始报告上限 32 MiB；sidecar 逐行读取，单行上限 2 MiB、总行数上限 1401。
- 核对 SHA、字节数、行数、完整序列、每帧身份、两个角色索引、有限数值、120 Hz 时间间隔和首次自然 hit 的边界；事件时间使用实际 `simulation_time`。
- 命中 tick 不进入命中前指标。分别保留两名角色的最大躯干目标角误差、骨盆目标角误差、无 saddle 接触 tick 数、最长连续段及最后状态；不使用平均值掩盖最坏情况。
- `support_contacts_in_tick` 是整 tick 内多个子步／迭代的累计接触名单。「没有 saddle」不能解释成完全悬空，更不能推导实际受力或能量。
- 输出以 `open("x")` 创建，拒绝覆盖；输入报告必须由调用者明确列出，不自动扫描并混入其他实验。

实际离线输出 `docs/development/logs/experience122-support-metrics-r2.json` 为 155,552 字节，SHA-256 `309136ecdd6657cad01b9bd94b2e5fb228a437c0d74b12e53cf92a222c4d7ad9`。E3/L2/N1/P2/Q1/R1 共 24 行、48 个角色的完整性检查通过。重复指定同一输出的实测被拒绝，原 SHA 不变。

这里的 32 MiB 是输入字节限制，不是 Python 进程硬内存限额；JSON 解码对象会有额外开销。实际应用仍限于本地可信、已冻结的小型 QA 报告。汇总结果明确 `acceptance_status=not_assessed`，不得转换为姿势、平衡或商业发布的放行标准。

## 后续处理

1. U 保持未放行，五例失败证据和 118 张截图保留。
2. V 独立 128 例已失败，不以自然骑姿指标改善替代落马回归通过；优先定位第 35 例未受击失去支撑及其余收势失败。
3. 当前 lane_body 的严格匹配检查已通过 u5；保留 u1–u4 的失败／旧来源记录，不覆盖历史。
4. 只提交已认领的 QA 源码、UID、精确字节规则和审查记录；生产实现、发布包与候选是否可合入另行验收。

## 追加复核：u5、V 全量落马与 U 自然姿态渲染

本节仅离线审计 root 后续完成的回执和文件，没有重新运行引擎。三次 target.json 中的 64 项生产源码／数据指纹均与审查工作区相符；三份实际驱动 SHA 也与当前源文件相同。

### u5 补齐严格工厂路径检查

`phys115-experience122-lane-u5/report.json` 的 SHA-256 为 `62476ed607d397659fea31d198b78b40d40ee9623adb607de5487b499318765b`。target 的驱动 SHA 和当前 `test_experience122_lane_body.gd` 均为 `2e7e4c5adacea934997cba38e9ad5ea6a10766d4def89d11db3005ed57c79722`。

实际完成 60/60 对，`asymmetric_pairs=0`，`failures=[]`，`passed=true`。receipt 和保护日志均为退出码 0，耗时 2.2 秒，采样私有内存峰值 121.5 MiB，Job 256 MiB、系统余量 500 MiB 保持。该结果覆盖合成几何、目标注册、有限枪速及共享枪手／枪尖一致性，不覆盖自然对局或画面手感。

### V 的 128 例未通过

`phys115-experience122-fuzz-v1/report.json` 的 SHA-256 为 `481b079e069b587f317016975bbd1a5b5b046ad13080de509b364831f0691b98`。实际 128 例、108 次离鞍、11 条失败，涉及 **8 个 id：12、19、35、49、53、75、93、111**。

| id | 失败情况 | 关键结果 |
| --- | --- | --- |
| 12 | 支撑间隙过大 | final_gap=15.386604 |
| 19 | 超过 4 秒收势 | settled_at=5.7 秒 |
| 35 | 未受击提前失去支撑 | detach_time=0.933333 秒，早于 tick 144 的受击注入 |
| 49 | 超时及无支撑腿姿 | settled_at=-1，unsupported_leg=true |
| 53 | 超时及无支撑腿姿 | settled_at=-1，unsupported_leg=true |
| 75 | 超时及无支撑腿姿 | settled_at=-1，unsupported_leg=true |
| 93 | 超过 4 秒收势 | settled_at=4.2 秒 |
| 111 | 超过 4 秒收势 | settled_at=4.7 秒 |

上述八例 transfer_error 均为 0；这只排除了记录到的身体转交位置／速度跳变，不能替代支撑和收势合格。保护日志为 `EXIT code=1 seconds=343.5`，采样私有内存峰值 145.7 MiB，报告 `passed=false`。V 不合入，原结果完整保留。

### U 十张自然快照渲染完成

`phys115-experience122-natural-view-u1/results/report.json` 的 SHA-256 为 `a0e4f4e7efb5e566e91dd8ba361dfb4036fab0904baf9f889d7161417a324bb0`。输入为 support-u1 的真实捕获报告，输入 SHA 与渲染来源记录相等。十个 PNG 及各自捕获二进制的 SHA 均匹配，PNG 尺寸均为 1240×662。

十份记录对应 side=0、phase_swapped=true、seed=122000 的双角色自然姿态，时间为 2.7、2.85、3.1、4.75、5.0、6.9、7.033333、7.133333、7.333333、7.5 秒；`had_natural_hit` 均为 false。渲染报告 `passed=true`、`failures=[]`，退出码 0，8.5 秒后隔离桌面正常关闭，采样私有内存峰值 455.9 MiB。

receipt 保留一条 shader cache 警告，`unexpected_engine_error=false`。root 报告已查看第 01、10 张；本子任务仅核对文件来源、SHA、尺寸及回执，不冒称逐帧目测。稀疏快照不构成连续马匹动作、冲击动画、帧率或声音验收，且不撤销 U 落马回归失败。


## 追加复核：Y 地面摩擦的生产集成

本节由 contact_review 独立复核 root 已完成的运行，只读取生产代码、冻结候选、回执和截图，并追加本节；没有启动引擎、修改生产、执行 Git 或接管屏幕。审查对象为冻结 E 上的四行局部修复，不包括 U 的骑乘控制方案。

### 源码范围与预算

实际 `game/scripts/visual/rider_body114.gd` 与 `experience122-mirror-candidates/Y/body_Y.gd` 逐字节相同，SHA-256 为 `ec13cc7da4603ba62715e8c0ae027059b883e379f234b340eabcbdc9e974d223`。删除 `_solve_torso_contacts`、`_solve_pelvis_contacts115` 中法向投影之后新增的两组 `r/point` 更新，共四行，所得字节 SHA 为冻结 E 的 `64492a8dbdf8671ba3d95c74f3bd0bff1b69afdc360dc5461bb2fc328da54260`。Y manifest 其余 source 指纹均与审查工作区一致。

修复只让随后的摩擦使用实际法向投影后的接点位移和力臂。原接触资格、法向计算、法向乘子、`FRICTION=.25`、每次摩擦上限、接触点顺序和调用次数保持；未改变骨长、软组织、关节范围、肌肉、落马门槛或求解步数。没有带入 L 枪手投影、N 髋目标、U 躯干反馈或 S 鞍座摩擦。位置约束乘子的符号诊断不是物理能量测量，也不能单独证明自然落姿。

### 完整矩阵与生产 GPU 对照

`phys115-experience122-fuzz-y1/report.json` SHA 为 `f91f0e0de594d0ad5178dcd0523e4b070b11df57d5c6a870943baedb2afbef2a`：完整 128 例、103 次实际离鞍，`passed=true`、`failures=[]`，最长收势 3.9 秒。该运行使用保持原协议的完整候选工厂驱动；不将它描述为通过正式生产入口的全 128 例。

生产集成后的 `phys115-experience122-integrated-y-view1/report.json` SHA 为 `e55e7dfee99d2f361ef217b2ac7b8e0ae0b8b713c839f136f64978a4d10d8f27`。它直接运行原 `test_physical_fuzz115.gd`，选择下列八例；实际驱动及继承依赖 SHA 与当前源文件相同，target 的 64 个生产源码／数据指纹均与当前工作区相同。八例全部通过，每例的全部 14 个顶层字段以及完整 `trace` 与 Y 完整矩阵中相应案例逐字段严格相等，没有只比较结论或使用近似误差。

| id | 收势时间（秒） | 最终核心间隙（px） | 悬腿判定 | 转交误差 | 与 Y 全字段相等 |
| --- | --- | --- | --- | --- | --- |
| 0 | 2.9 | 0.001174 | false | 0 | 是 |
| 12 | 3.4 | 8.019447 | false | 0 | 是 |
| 19 | 3.8 | 2.144341 | false | 0 | 是 |
| 29 | 3.9 | 0 | false | 0 | 是 |
| 53 | 1.9 | 0.000065 | false | 0 | 是 |
| 67 | 3.9 | 0.000046 | false | 0 | 是 |
| 79 | 2.5 | 0.000027 | false | 0 | 是 |
| 111 | 3.8 | 0.000111 | false | 0 | 是 |

后台 GPU 共生成 160 张 1280×720 PNG，文件签名和尺寸均已核对。实际打开并目测 `case053-t210/t420`、`case029-t300/t630`、`case067-t330/t690` 六张原图：这些样本没有可见断肢、离散骨架或末态双靴悬在头上的姿势；29、67 从落地阶段的腿部抬起转为末态靴部落下。仍可见马尾／马身遮挡及折臂半卧、肢体投影重叠，不能据此称全部动作自然或所有遮挡问题已解决。稀疏截图不等于连续动画、真人操作或整场画面验收。

### 保护与结论边界

完整矩阵使用 Job 512 MiB、系统余量 500 MiB，315.3 秒以退出码 0 完成，日志采样私有内存峰值 137.9 MiB。生产 GPU 使用 Job 1024 MiB、系统余量 500 MiB，27.9 秒以退出码 0 完成，采样峰值 490.2 MiB；日志明确 `not switched to input desktop`，结束为 `QA_DESKTOP_CLOSED=True`。这些是保护器采样值，不是瞬时峰值或长期泄漏结论。

GPU engine.log 保留一条无法建立 shader cache 目录的错误文本；receipt 分类为 `cache_warning_count=1`、`unexpected_engine_error=false`，没有 SCRIPT ERROR。不能将本轮记录描述为零引擎告警。

结论：四行地面摩擦修复的生产集成范围、完整候选矩阵和八例生产 GPU 等轨迹复验已核实。U／V／X 失败证据不变；Y 基于 E，因此不能用 Y 的第 53 例通过声称已单独解决 U 的悬腿，也不能据此宣布左右命中公平、自然骑姿、稳定 60 FPS 或商业发布门槛已通过。
