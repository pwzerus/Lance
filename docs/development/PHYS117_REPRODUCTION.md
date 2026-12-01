# PHYS-117 复验入口

运行源码为 `c4c5f61d3c87cc36558dcd35d80a25f7683ea531`，分支为 `codex/v0.5`。后续提交仅补测试、证据、预览入口及交接。开始复验前重新核对实际工作区，不将这份文档当作恢复旧版本的指令。

## 保护与证据

- Godot 4.5.1。所有引擎进程由 `game/tests/run_phys115.ps1` 调用 `Start-MemoryBound.ps1`，一次只运行一个。
- 有画面的 `gpu` 档自动使用隔离桌面；没有前台窗口、OS 输入或真人听感验收。使用 QA 档，禁止接触正式存档。
- GPU 档保留 1024 MiB 硬限制、900 MiB 早停、500 MiB 系统余量、CPU 25%、单实例和超时。启动预算不够即停止，不能绕开保护。
- 每次用新 `phys115-...` 名称，旧目录不能复用。外部驱动脚本可测实际 PCK，但不在 PCK 内；`target.json` 记录脚本依赖与包散列。
- 原始日志留在本机 `docs/development/logs/`，不将大量日志和个人路径复制进 Git。提交的 `PHYS117_AUDIT.json` 等文件保存精简结果与散列。实际截图的本地路径见本轮交接；远程接手者需要重新运行来取得图像。
- 已知的单条隔离 GLES 缓存目录告警单独分类。不能忽略其他 `ERROR`、脚本错误、非零退出或未回收桌面。383 外层原失败回执保留，分类理由见 `PHYS117_OUTER_AUDIT.json`。

## 最小复验顺序

以下命令在 `E:/GALUMU` 的 PowerShell 执行。每条完成并检查结果后再执行下一条，示例名称必须改成未使用的新名称。

```powershell
./game/tests/run_phys115.ps1 -Name phys115-review117-parse -Script test_parse065.gd -Budget small
./game/tests/run_phys115.ps1 -Name phys115-review117-fuzz -Script test_physical_fuzz115.gd -Budget normal
./game/tests/run_phys115.ps1 -Name phys115-review117-profile -Script profile_body117.gd -Budget small
```

`profile_body117.gd` 是诊断继承体，逐步验证插桩前后的身体状态与收势完全相同。计时器本身有明显开销，不能把函数计时相加或当作实际游戏 FPS。

本地 c6 包已导出。异机必须先取得完整包，或按既有保护导出流程生成自己的新目录；禁止覆盖已验收的 c6。

```powershell
$phys117Bundle = 'E:/GALUMU/builds/LanceAndLaurel-v0.5.0-c6'
./game/tests/run_phys115.ps1 -Name phys115-review117-bundle -Script test_bundle115.gd -Target bundle -Bundle $phys117Bundle -Budget normal -Extra '--expected-version=0.5.0-c6'
./game/tests/run_phys115.ps1 -Name phys115-review117-matrix -Script test_live117.gd -Target bundle -Bundle $phys117Bundle -Budget gpu -Extra '--first=20 --count=10'
./game/tests/run_phys115.ps1 -Name phys115-review117-lifecycle -Script test_soak087.gd -Target bundle -Bundle $phys117Bundle -Budget gpu
```

`test_live117` 的三档切片起点为 0、10、20，每档 10 场。每档使用十种马、轮换地区、实际 AI 和有限速度的枪盾控制。默认自动策略一直催马并瞄头，不能用其结果代表真人胜率、购买可达性或完整策略平衡。报告中的 `cue_at: null` 表示该身体尚未产生落地声音，不能转成 0 或无穷大；`report.base.json` 保留注释前报告。

## 复现并行对照

`test_parallel117.gd` 需要旧 c5 的 actor 脚本作为外部参照。原文件来自提交 `5162612ea11af5b2fa387e45e571cb1cef9b867a` 的 `game/scripts/visual/fallen_rider.gd`，仅删除第一行 `class_name FallenRider`，避免全局类名冲突；不要改其余实现。原参照的 SHA-256 为 `0f172ad7617966d814f983fbd41af67a1d65f371b0b5d64ded2cec059e103bcb`。本地文件仍在：

`docs/development/logs/phys115-p117-parallel-baseline360/fallen_reference.gd`

异机用 `git show` 读取该提交并写入新的诊断目录，不能 checkout 覆盖当前源码。核对内容及散列后，将其绝对路径传给 `--reference=`：

```powershell
./game/tests/run_phys115.ps1 -Name phys115-review117-parallel -Script test_parallel117.gd -Budget small -Extra '--reference=E:/GALUMU/docs/development/logs/phys115-p117-parallel-baseline360/fallen_reference.gd --irregular'
```

向量、显示轮廓、收势、接地事件与声音时序要求一致；角度双精度单独记录舍入界限。356 的逐位标量比较失败不能删除，也不能把调整测量口径写成修复了物理误差。原四秒、支撑、骨长及真实对局门均未放宽。

## 下一轮的具体起点

先复现重甲落马的长帧，再针对 `rider_body114.gd` 的靴底接触、骨长和关节约束做等轨迹优化。候选应与当前 c6 同进程交替测量，并检查完整实际身体、破盾缓存、单/双人、暂停/退出与不均匀帧时间。不要减少 120 Hz、子步、碰撞点或马匹动作来提高数字。

当前 c6 实际包 480 秒、36 场平均 57.29 FPS；冲锋和接触约 60，结束/落马 45.35。稳定 60 尚未达到。人物二维投影遮叠、支持性半坐/半卧及主观重量感仍需玩家评价；此复验流程不构成商业发布验收。


诊断或交接更新不要求覆盖已封存的运行包。只有生产脚本、数据、美术或导出设置变化后才生成新的独立目录，并重新验证该新包；不要把旧 PCK 改名冒充新构建。当前封包后生产范围与 c4c5f61 无差异。
