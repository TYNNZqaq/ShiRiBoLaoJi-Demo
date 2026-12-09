# 21 号 Batch W1 视觉比例与接地修复验收

本次只修改世界叙事贴片、交互热区、相关配置及验收代码。UIManager、scripts/ui、scenes/ui、9 个世界场景、16 张原底图、全部既有 PNG 与前端升级生产目录保持本次开始时的原字节。

## 文件清单

修改：

- `data/config.json`：仅 world_visual.narrative_states 三组定义的显示参数。
- `scripts/world/WorldNarrativeStates.gd`：道口三段等比装配、完好态原底图保留、花坛派生优先及运行时同掩膜回退、三组接触阴影。
- `scripts/entities/InteractHotspot.gd`：紧凑文字测量、旧图标抑制、实际头顶像素防遮挡、20px 微光钉。
- `tests/smoke_test.gd`：增加四组几何硬断言；旧矩阵适配 AtlasTexture、完好态基图保留和局部派生路径。

新增：

- `tools/derive_w1_flowerbed_overlays.gd` 及 Godot 生成的 `.uid`。
- `assets/scenes/states/derived/flowerbed_corner_{damaged,rain_washed}_{day,night}.png` 四张及 Godot 自动生成的 `.import`。
- 本报告；tests/.runtime/w1_acceptance/ 下的前后截图、夹具、测量 JSON 与日志。

## 五项问题精确前后对比

所有坐标为 3024×1296 世界像素。实体包围盒按实际 Alpha 非零像素边界计算，包含原 PNG 的微弱羽化尾像素；不是整张透明画布边缘。

| 项目 | 修复前 | 修复后 |
|---|---|---|
| D-1 道口 | 整图 1280×360，矩形 (1050,680,1280,360)；施工实体高 326，底缘 1023；公安实体高 336，底缘 1028 | 每段 X/Y 均为 0.42；画布高 151.2；施工实体高 136.92、底缘 1142.00；公安实体高 141.12、底缘 1142.42；装配范围 X=1130..2250 |
| D-2 花坛 | display_rect=(1850,775,520,420)；完整假砖盒覆盖完好原花坛；损毁与雨刷实体末尾羽化像素底缘 Y=1146 | D1–D3 只保留无纹理 Node2D；损毁/雨刷 display_rect=(1905,895,452,365)，底缘 Y=1216.55；上部墙体最右 X=2299.63；四张局部派生 PNG，无左侧假盒壁 |
| D-3 监控 | display_rect=(1160,640,160,160)，实体宽 144，底缘 Y=787.00 | display_rect=(1186,698,112,112)，实体宽 100.80，底缘 Y=800.90；96×12 柜台接触投影 |
| D-4 热区 | 花坛签 Rect2(1996,991,328,88)，底缘 1079；旧图标与铜章重叠；微光钉 32px，alpha 0.10..0.60 | 花坛签 Rect2(2038.5,891,243,48)，底缘 939；主角脚底 1248；E 行放在标签上方，三者均避开实际像素头顶；旧图标隐藏；微光钉 20px，alpha 0.18..0.38 |
| D-5 防回归 | 缺少比例、实体接地与真实头顶防遮挡专项 | 四类几何与遮挡专项共 84 条；完整 smoke 共 6981 条通过；既有 815 行断言源码全部保留 |

施工端件使用源区域 0..430 / 422..838 / 830..1280；公安使用 0..140 / 140..1140 / 1140..1280。中段水平重复，末段裁宽，全部等比，保留 -85 层及 state 元数据。夜版缺失时仍优先回退同态日版乘冷蓝色，再回退程序化警戒线。

派生输入仅为四张既有花坛 PNG，输出仅为 derived 子目录；左侧沿斜砖缝羽化，上部仅留木桩麻绳，右侧 y<305 裁除突入阶梯的墙体。日间石材乘 (1.06,0.99,0.82)，夜间衰减过亮高光。重复执行派生输出 SHA256 相同。

## 三条指定命令与回归

- Godot 4.7.2 派生脚本：exit 0。
- Godot 4.7.2 --headless --import：exit 0。
- Godot 4.7.2 -s res://tests/smoke_test.gd：exit 0。
- 最终三份日志 ERROR / SCRIPT ERROR / FAIL 为 0；测试存档始终为 res://tests/.runtime/smoke_loop.json。
- 进程的 AppData 与缓存重定向到已授权临时目录，未写玩家 user://save_loop.json。

```text
[SMOKE][W21] 84 ASSERTIONS PASSED (4 geometry/occlusion groups)
[SMOKE] 6981 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

08 Demo 管线、10 防穿模、12 死亡时间轴、14 暂替对白与既有世界/UI 回归均通过。

## 只读锁核验与历史差异

- 16 张原世界底图逐项匹配原锁，0 字节变化。
- basemap_sha256_lock.json 实际含 296 个 PNG 键：296/296 原哈希匹配。
- 活跃续作快照的 reference_sha256 实际覆盖 319 项：319/319 相对本次开始状态均未变化。
- 旧续作快照与当前文件的直接比较仍有 1 项历史差异：assets/ui/atlas_manifest.json 在上一轮已获准追加 world_prompts。它在本轮完全未改动。
- 因上一轮 W1 迁移、代码/测试元数据变更，原 capture_boundary.py --verify 并不返回 0：任务开始时已为 exit 1，本次结束仍为 exit 1。其输出正确列出 world_basemaps_verified=16、locked_sha256_verified=319、patch_violations=0。28 个交付碰撞也是上一轮已迁移 W1 文件，本轮没有增加。
- 未修改原锁、原快照或任何前端升级文件来消除差异。执行原验证器时，仅将它将要写入前端升级/质检/boundary-checks.json 的报告重定向到测试目录，验证器源码和判定逻辑未改。
- 前端升级目录内 732 个原文件 SHA256 均与任务开始时相同；9 个 scenes/world/*.tscn 与所有受保护 UI 文件同样不变。

原验证器报告：w21_original_verifier_after.json；本轮边界报告：w21_boundary_audit.json。二者区分旧快照差异和本轮新增变化，不将旧验证器失败写成通过。

## 同机位截图检查

自动后台渲染使用 IDE 配置的 MagicLomix 4.7.1 rc / OpenGL Compatibility，最终 80 帧、runtime_error_count=0；规定的导入及全部无头回归使用官方 Godot 4.7.2。前后均用同一相机、站位和时段。旧代码仅复制到隔离截图夹具，正式脚本未回退。

已逐张检查：道口不顶空调、端件落在轨前地面；完好花坛完全透出原图；损毁只覆盖右角、碎石落地且不侵入阶梯；监控落座木柜台；主标签与 E 提示均不挡脸。

| 场景 | 修复前 | 修复后 |
|---|---|---|
| TramCrossing 日间 | ![修复前](tests/.runtime/w1_acceptance/w21_tram_day_before.png) | ![修复后](tests/.runtime/w1_acceptance/w21_tram_day_after.png) |
| StreetResidentialA D1 完好与交互站位 | ![修复前](tests/.runtime/w1_acceptance/w21_flowerbed_d1_before.png) | ![修复后](tests/.runtime/w1_acceptance/w21_flowerbed_d1_after.png) |
| StreetResidentialA D4 撞毁与交互站位 | ![修复前](tests/.runtime/w1_acceptance/w21_flowerbed_d4_before.png) | ![修复后](tests/.runtime/w1_acceptance/w21_flowerbed_d4_after.png) |
| ZhiyongHome 监控柜台 | ![修复前](tests/.runtime/w1_acceptance/w21_monitor_counter_before.png) | ![修复后](tests/.runtime/w1_acceptance/w21_monitor_counter_after.png) |

## 证据索引

- tests/.runtime/w1_acceptance/w21_geometry.json：修复后实测实体坐标。
- tests/.runtime/w1_acceptance/w21_before_geometry.json：原 PNG 与原配置下实体坐标。
- tests/.runtime/w1_acceptance/w21_prompt_comparison.json：同机位花坛标签前后尺寸。
- tests/.runtime/w1_acceptance/w21_boundary_audit.json：319 项本轮未变化、16 张底图完整哈希、断言保留与源目录审计。
- tests/.runtime/w1_acceptance/w21_original_verifier_after.json：旧验证器原始判定与历史差异。
- tests/.runtime/w1_acceptance/w21_derive.log / w21_import.log / w21_smoke.log：最终三条命令日志。
- tests/.runtime/w1_acceptance/w21_capture_result.json：真实渲染进程结果。
- tests/.runtime/w1_acceptance/w21_git_status_short.txt：完整工作区状态（包含本轮以前的未提交改动）。
