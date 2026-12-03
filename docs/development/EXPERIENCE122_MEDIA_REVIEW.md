# EXPERIENCE-122：新版动作材料与四档长测协议

本记录只说明工具、预登记及离线审查。尚未运行下列 e1 录像或长测，不能据此填写游戏通过、稳定 60 FPS、正常速度动作认可或真人听感结论。

## 冻结基线

- 生产提交：`2ff0178565f90654f00b02df77e913bbd467f060`，同一 E 镜像修改基线。
- 计划：[experience122-media-plan-e1.json](logs/experience122-media-plan-e1.json)。SHA256：`e60fe0706715f9679643fea182230625fb439c5ed57beb02707ce58229b6641e`。
- 计划逐项锁定 64 个生产脚本／数据、项目设置、四层录像驱动、两层长测驱动，以及保护器、运行包装器和现有录像处理工具。
- 新证据只接受这份计划的目录、参数和完整散列。旧 `video100/101` 的主菜单展示例外不适用于 e1。
- 源码、驱动或保护器若继续改变，不能补改此计划或旧日志来冒充同一批次；须另行预登记。

## 十段动作组合

以下沿用旧计划的十个组合和索引；全部在本轮开始前登记。模式由索引奇偶决定，目标输入不代表实际命中部位。

| 索引／目录后缀 | 模式 | 自由难度 | 装备组 | 目标 | 催马策略 | 前倾支撑 |
| --- | --- | --- | --- | --- | --- | --- |
| 00 | 竞技 | 0 | starter | opening | held | 是 |
| 01 | 实战 | 0 | starter | opening | held | 是 |
| 02 | 竞技 | 2 | balanced | body | cruise | 是 |
| 03 | 实战 | 2 | balanced | body | cruise | 是 |
| 04 | 竞技 | 2 | fast | opening | late | 是 |
| 05 | 实战 | 2 | fast | opening | late | 是 |
| 06 | 竞技 | 3 | heavy | body | release | 是 |
| 07 | 实战 | 3 | heavy | body | release | 否 |
| 08 | 竞技 | 3 | heavy | head | held | 否 |
| 09 | 实战 | 3 | heavy | head | held | 是 |

完整目录名为 `phys115-experience122-video-e1-00` 至 `09`。由 root 串行调用既有 `run_experience122_video.ps1`，参数从计划 `motion_tasks` 逐项传入。脚本仍保留每段 35 秒、最多 840 帧、实际呈现时间戳、1280×720、24 Hz 有界采集及原有内存保护；不改变动作速度来补齐片段。

每段须经原无损帧采样、所有时间戳与受保护编码检查。自然对局可能在录像结束后才命中或落马，索引将这些事件单列为“录像之外”，不能算作动作覆盖。10 个文件并不自动覆盖五种命中类别，也不自动证明收势完整；真人正常速度查看仍单独记录。

新审核入口为 `summarize_experience122_motion.py --plan <本计划> --output <新JSON> <明确列出的录像目录...>`。允许先审查 1–9 段，但输出必须仍为不完整；所有目录均须属于计划。原历史材料只能用 `--legacy-a0 --reference-target <原冻结target>` 单独审核，参考文件固定 SHA 为 `6b59c0b2f7c708b1a8b15593821716867c4a823fa9235c68974f4148c0b990a9`，并明确不代表当前源码。

## 四档连续性能与资源检查

| 目录 | 自由难度 | 装备组 | 单进程实际测量 | 保护超时 |
| --- | --- | --- | --- | --- |
| phys115-experience122-longqa-e1-tier0 | 0 | starter | 1800 秒 | 1950 秒 |
| phys115-experience122-longqa-e1-tier1 | 1 | starter | 1800 秒 | 1950 秒 |
| phys115-experience122-longqa-e1-tier2 | 2 | heavy | 1800 秒 | 1950 秒 |
| phys115-experience122-longqa-e1-tier3 | 3 | heavy | 1800 秒 | 1950 秒 |

由 root 使用 `run_phys115.ps1 -Script test_play087.gd -Budget gpu -LongQa122` 串行执行，`Name`、`Extra` 和超时取计划 `longqa_tasks`。每项 `Extra` 明确包含 `--seconds=1800 --long-qa122 --kit=... --free-tier=... --capture-render`。普通运行上限和其他保护不变。

四档审核入口：

```text
summarize_experience122_longqa.py --plan <本计划>
  --tier0 <目录0> --tier1 <目录1> --tier2 <目录2> --tier3 <目录3>
  --source-root E:/GALUMU --output <新JSON>
```

沿用原检查：真实单进程起止与 PID、1800 秒实测、正常退出、周期／最终心跳、真实 Main 结算和重开、存档一致、逐秒资源、帧分组完整性、实际命中与落马覆盖。额外要求四个预登记目录、难度和装备完全对应，源码／驱动／保护一致、各进程时间不重叠、窗口和画质设置一致。两档旧入口继续保留，但不能将其结果称作四档通过。

报告保留 P95/P99、超过 16.7 毫秒的准确计数、33/50 毫秒长帧、实际落马与重开分组和内存窗口。审核完成只说明证据齐全；任何超过预算的结果继续呈现，不改阈值、不宣称平均帧率代表稳定 60 FPS。

## 已执行的离线复核

- 四个 Python 文件解析通过，未启动 Godot、编码器、前台窗口或真实输入。
- [32 项协议与拒绝检查](logs/experience122-media-audit-unit-e1.json)通过：真实源码清单可接受；旧源码混入、驱动／保护变化、改输入、缺一档、缩短时长、重复素材任务及真假布尔值混淆均被拒绝。合成元数据只用于工具单元检查，没有写入游戏运行目录，也没有伪造长测通过。
- [旧两段材料复审](logs/experience122-motion-index-a0-media-audit.json)：两段媒体完整性仍验证成功，整体仍为“不完整”；盾心、盾缘、头部和落马覆盖不足保持原结论。此复审只读取既有视频、元数据和验证日志，没有重新运行媒体处理。
- 当前 60 秒工具冒烟被正确拒绝作为 30 分钟验收。四档实际长测正例尚不存在；须等待 root 完成真实运行后验证，不能以离线正例替代。

## 文件归属与范围

本次仅修改两份审计器，新增计划生成器、轻量离线检查脚本和本记录。未改生产脚本、素材、冻结 Godot 测试驱动、保护器、启动器或发布包，未执行 Git 提交。共享交接与任务板由 root 统一更新。

| 工具 | 当前 SHA256 |
| --- | --- |
| prepare_experience122_media.py | `55cdaceef2c719f847e64efc193ae6d1955505d3a9fba622699cfe1c4a11ac1a` |
| summarize_experience122_motion.py | `3ad4c423d84419c8c93329744778e6d5e4d1883c4a0bc8a31836b0b4b9375a18` |
| summarize_experience122_longqa.py | `ca1601d4e86f676f2ef62df940753840bb93f2e3501f6e2a5659693bba3a031a` |
| test_experience122_media_audit.py | `0b8d13770138731b1454881f1d99f86e8083d7d7c223b15b218e49e6b19880c3` |

媒体工具散列是本地证据，不是防伪签名。录像 target 证明执行时四层 Godot 驱动及生产输入；计划里的编码工具散列仅证明本次冻结与审计时的工具状态，不补称每段都有独立编码源码快照。视频无音轨，声音盲听仍使用另行记录的人工事件音色夹具，并由真实参与者填写结果。

## 计划生成器的检出兼容修复

后续只读交付审查发现，media计划生成器只认分支的loose ref文件；干净克隆只有packed refs或使用worktree时会失败。已让其只读解析loose/packed refs、worktree `.git`及`commondir`，仍要求`codex/v0.5`和实际完整SHA。未调用Git、改元数据或改旧e1计划。

`test_experience122_media_head.py`的18项独立临时目录测试由编写者及root分别实际执行通过，不依赖旧游戏日志。当前生成器SHA为`1f316ac39928aaedb9b1e8bf269cf3a4e9ed035e911871e4f5bc47cc7f16e034`；测试SHA为`25fbc432f4c643e2d8f057d71cec6feb7cf8193ab79738e284170a831fe47ff8`。上表旧生成器散列作为先前离线审查记录保留。

原`test_experience122_media_audit.py`仍是依赖本地旧录像/短测元数据的一次性审查，不宣传为任意干净克隆可重复执行的单元测试。正式审计器使用实际运行证据；旧formal协议基准JSON须精确随工具保存，不能只交付新计划或整目录暂存本地日志。Godot、Python、ffmpeg与保护器的本机安装前提仍适用。

## Git检出时保留冻结字节

静态交付审查核对两份e1计划的16个工具/驱动：当前SHA均一致，但其中9个存在Git换行规范化风险。5个GDScript及run_phys115当前为CRLF；Start-MemoryBound、run_experience122_formal和run_experience122_video为LF却没有显式检出换行规则。

根.gitattributes为这9个精确路径设置`-text !eol`，保留当前取证字节，仍允许文本diff；未用binary宏、未修改保护或驱动行为。显式重新暂存时须核对索引原始blob SHA与计划，不经会转换换行的文本管道。三个协议JSON本来就是LF，沿用已有JSON属性。后续真实功能修改仍需新来源计划，不能因换行规则固定就继续沿用旧结论。

实际首次索引检查发现5个旧条目仍被规范化，失败报告保留为`logs/experience122-staged-byte-audit.json`。对9个明确路径重新执行索引规范化后，`logs/experience122-staged-byte-audit-r2.json`的19项全部一致（16个工具／驱动及3个计划）；这只验证Git中保存的字节，不是新的游戏运行。5个纯换行差异在忽略行尾空白后无逻辑差异；`test_play087.gd`另含已记录的长测工具变更，不能归为纯换行。

保留CRLF的精确路径同时声明`cr-at-eol`，继续检查行尾空格、文件尾空行和缩进前空格，避免将合法CRLF误报为每行尾随空白；没有全局关闭空白检查。
