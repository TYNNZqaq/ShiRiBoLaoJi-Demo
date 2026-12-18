# 17 / 18 前端升级工程交付记录

本轮以执行开始时的工作区为基线，保留已有未提交的金钱 HUD、写实死亡资产与工程设置。世界和 UI 的代码升级均已接入；新增成品缺失时自动回退。没有生产、涂改或重新导出任何图片。

## 本轮文件清单

修改 22 个工程文件：

- `data/config.json`
- `scenes/main/Main.tscn`
- `scripts/autoload/UIManager.gd`
- `scripts/entities/GroundContactShadow.gd`
- `scripts/entities/InteractHotspot.gd`
- `scripts/entities/NpcAnchor.gd`
- `scripts/entities/PlayerZhiyong.gd`
- `scripts/main/Main.gd`
- `scripts/world/WorldSceneBase.gd`
- `scripts/ui/MainHUD.gd`
- `scripts/ui/NotebookHub.gd`
- `scripts/ui/TaskBookPanel.gd`
- `scripts/ui/ClueGalleryPanel.gd`
- `scripts/ui/ClueDeductionPanel.gd`
- `scripts/ui/NpcSandboxPanel.gd`
- `scripts/ui/DialogueOverlay.gd`
- `scripts/ui/ItemInspectOverlay.gd`
- `scripts/ui/LoopEndOverlay.gd`
- `shaders/clue_blood_stage.gdshader`
- `shaders/gaussian_blur_darken.gdshader`
- `shaders/ice_blue_glow.gdshader`
- `tests/smoke_test.gd`

新增 12 个脚本 / Shader，以及引擎生成的同名 `.uid`：

- `scripts/world/WorldVisualRig.gd`
- `scripts/world/WorldNarrativeStates.gd`
- `scripts/world/WorldWeatherRig.gd`
- `scripts/world/WorldFallbackTextures.gd`
- `scripts/world/WorldPromptArt.gd`
- `shaders/character_env_light.gdshader`
- `shaders/world_sunbeam_sway.gdshader`
- `shaders/world_leaf_shadow.gdshader`
- `shaders/world_puddle_ripple.gdshader`
- `shaders/world_lamp_flicker.gdshader`
- `shaders/avatar_circle_feather.gdshader`
- `shaders/portrait_edge_blend.gdshader`

按镜像路径复制 4 张通过现有单件像素检查的部分成品，仅复制 PNG 本体，由本机 Godot 生成 `.import`：

| 新增文件 | 源文件与目标文件的共同 SHA256 |
| --- | --- |
| `assets/scenes/parallax/fg_street_a_day.png` | `3dd0fa0bac1ac8cb0ba9b307090faee2273df5331eff6ee6868fbac303e7f032` |
| `assets/scenes/parallax/fg_street_b_day.png` | `e0bb36d2bed0ee79bdd2e80e7b60fbf526cbe70489fe074cab2c17201f79441c` |
| `assets/scenes/parallax/fg_street_b_night.png` | `6f351ab58471b48436e5689c79c9a5f7b9fe96653e316423e454f5bfc59da8f0` |
| `assets/scenes/states/monitor_state_broken_day.png` | `471dfa2484ee6fcc36fb7c71f4d71ee3ecb1f56049924498e6c03a8b2193b29a` |

补充本交付记录。过程脚本、日志、只读基线和加载状态放在被 Git 忽略的 `tests/.runtime/`；不参与正式运行。

## 只读锁和既有基线

- 16 张世界底图、140 张既有 UI PNG（连同原 UI 导入文件和清单共 281 文件）、全部原角色和占位资产均保持执行前 SHA256。
- `scenes/world/*.tscn` 9 个文件与 `data/items.json`、`data/clues.json`、`data/npcs.json` 均未修改。
- 美术工作流的 `basemap_sha256_lock.json` 296 项及 `boundary-before.json` 的 `reference_sha256` 315 项均由冒烟测试逐项核验。
- 本轮 `assets/ui/atlas_manifest.json` 字节未改，四个旧顶层键未改；没有产生 `atlas_manifest_patch.json`，故没有合入清单补丁。Git 显示的该文件差异来自开工前。
- `前端升级/.gdignore` 原已存在且为空，保持不变。
- 本轮没有写入原始生产目录。并行美术线程更新了 `前端升级/README.md` 与 `前端升级/质检/boundary-checks.json`，并新增产出与回执；未覆盖这些外部改动。1293 文件开工快照中，其余 1291 个原有文件均保持原 SHA256。
- 美术线程的整体边界回执将本轮获授权的工程修改也记作差异，因此其整批交付仍为未批准；上述 4 张图片仅作为用户明确要求的“部分成品”镜像接入，不能解读为 81 件美术已整批完成。
- 金钱面板 6 个核心函数、死亡结局 35 个既有函数逐字未改；原有 42 个测试函数逐字未改，`_init` 仅增加隔离指纹，`_run_all_tests` 仅追加两项测试调用。
- `config.json` 旧顶层业务数据逐项一致，仅追加 `world_visual`、`ui_skin_v2` 和六个室内 `floor_profile`。顾琳家的脚线采用 1036，保持最小热区间距 130.65px 和 140px 走廊回归。

Git 原始清单及机器核验结果：

- [开工 Git 状态](../tests/.runtime/frontend_baseline/git_status_before.txt)
- [交付 Git 状态](../tests/.runtime/frontend_git_status.txt)
- [SHA256 与函数保护核验](../tests/.runtime/frontend_boundary_result.json)
- [4 张镜像 PNG 的哈希回执](../tests/.runtime/frontend_mirrored_assets.json)

`.gitignore`、`project.godot`、`DeathEndingFallbackArt.gd`、旧 `atlas_manifest.json` 的已存在差异，以及旧的 5 张写实死亡 / HUD PNG、导出目录等未跟踪内容，均属于用户开工前工作区，本轮没有回退或修改。

## 世界层实际状态

| 图层 / 资产 | 实际加载状态 |
| --- | --- |
| `SlotGradeOverlay(-95)` | 程序化乘色层；日间按时段配置；底图保持 WHITE |
| `TimeCrossfadeSnapshot(-94)` | 昼夜切换时的原纹理临时快照，0.45s 后释放 |
| `LightingFXBack(-90)` | 程序化树影噪声、室内夜间边缘柔暗 |
| `NarrativeStateLayer(-85)` 花坛三态 | 六张新图缺失，不创建贴片，保留文字状态 |
| 道口施工 / D10 警戒双态 | 四张新图缺失，使用两条程序化条纹封带，位于角色身后 |
| 监控故障日景 | 已导入 `monitor_state_broken_day.png`，对应 flag 为 true 时显示 |
| 监控故障夜景 / 修复昼夜 | 新图缺失，不创建贴片 |
| `PuddleLayer(-50)` / `WetReflection(-45)` | D7 室外程序化涟漪与共享角色纹理倒影；水洼只用局部 UV |
| `GroundFeedbackLayer(-40)` | 程序化粉笔圈、4 个脚步粒子池与阴影宽度脉冲 |
| `LightingFXFront(1350)` | 6 项 FX 成品均缺失，程序化光楔 / 灯晕 / 微尘 / 雨丝与 Shader 涟漪回退 |
| S0 `ForegroundParallax(1400)` 日间 | 已导入 `fg_street_a_day.png` |
| S0 `ForegroundParallax(1400)` 夜间 | 复用原 `title_foreground_poles.png`，1.125 倍，按实际显示宽高计算覆盖 |
| S6 `ForegroundParallax(1400)` 昼夜 | 已导入 `fg_street_b_day.png` / `fg_street_b_night.png` |
| S9 `ForegroundParallax` | 正式昼夜图均缺失，不创建 |
| 室内 6 场景 `ForegroundParallax` | 按规则不创建 |
| `RainOverlay` | 保留原根节点显隐，透明容器；室外冷色遮罩、远近斜雨及屋檐滴水；室内窗洞裁剪雨 |
| `CaptionTag` / `BadgeE` / `DistantGlint` / `StoryMarker` / `TaskMarker` | 六项世界交互签成品缺失，使用纸牌 / 铜章 / 自绘标记回退；提示绝对 Z=1500 |
| 主角 `run_front` | 可选图缺失，保留原 idle / run_side / run_back |
| `LocationStamp` | 程序化牛皮签底与思源宋体；仅 FadeRect alpha≥0.5 的切场触发 |

## UI 皮肤 key 实际状态

| `ui_skin_v2.assets` key | 实际状态 |
| --- | --- |
| `task_liner` | 回退 `bg_task_blurred.png` |
| `clue_liner` | 线索页回退 `bg_clue_board.png`；指认页保留原日记底图 |
| `deduction_pad` | 回退原模糊底板与图钉底图 |
| `deduction_index_liner` | 缺失，不创建衬纸 |
| `npc_map_foldout` | 回退原场景与人物沙盘底板 |
| `inspect_tray` | 缺失，不创建托盘 |
| `victory_overlay` | 缺失，不创建磁带归档插画 |
| `hud_calendar` | 回退 `bar_dark_capsule.png`，七时段打孔格生效 |
| `hud_todo` | 回退 `panel_dark_note.png` |
| `hud_item_tray` | 缺失，不创建文具盒托盘 |
| `popup_panel` | 回退 `panel_confirm_popup.png` ×2.5 |
| `choice_strip` | 回退旧金属按钮 |
| `metal_button` | 回退旧金属按钮 |
| `bookmark_active` | 回退旧金属按钮亮态 |
| `bookmark_idle` | 回退旧金属按钮暗态 |
| `pin` | 程序化圆钉 |
| `cotton_tile` | 纯色双层悬垂棉线 |
| `stamp_done` | 思源宋体朱砂“已办妥” |
| `stamp_solved` | 程序化圆框与“真相 / 查明” |
| `avatar_unknown` | 原未知人物剪影 |
| `polaroid_frame` | 原 `polaroid_13367.png` |
| `polaroid_locked` | 原 `polaroid_warning.png` |

14 项正式道具映射全部回退各自 `items.json.icon_path`；10 项线索插画均缺失，保持标题展示。翻页、拍立得编号与倾角、棉线反馈、赠礼越界修复、HUD 飘字 / 打孔 / 角标 / 强制事件提示、立绘受光 / 箭头、物证缩放和程序化结案章均已生效。`enabled=false` 与 `motion_enabled=false` 已作内存切换验收，不写回配置。

逐 key 运行结果见 [frontend_skin_status.json](../tests/.runtime/frontend_skin_status.json)。

## 验收记录

世界层 13 组：配置与 16 底图锁、9 场景 Z 阶梯与底图引用、分时调色与昼夜快照、三机位视差覆盖、花坛坐标与近景退让、叙事三态 / 双态、角色受光与呼吸契约、D7 分层雨 / 窗雨 / 水洼 / 倒影、交互签与远距微光、脚步与粉笔落点、暖黑切场与地点签、缺图回退、隔离存档。逐组结果写入最终日志。

UI 层 13 组：配置 / 正式图规格 / 资产锁、Shader 签名、手账同帧换页与 ghost 释放、任务完成章、拍立得编号与锁定背板、9 点悬垂棉线及合成反馈、5 礼物滚动、HUD 打孔 / 飘字 / 角标 / 强制提示、正式对白全部硬约束、通用弹窗与物证 1.45 倍缩放、皮肤及动效关闭回退、胜利结案演出、磁盘配置与玩家存档零污染。逐组结果写入最终日志。

原有 5405 条验收保留，包含 08 Demo 六任务闭环、10 防穿模几何、12 死亡时间轴、14 Demo 暂替对白。所有测试仍只写 `res://tests/.runtime/smoke_loop.json`；正式玩家存档存在性与 SHA256 保持不变。

已按要求使用指定 Godot 4.7.2 执行 `--headless --path ... --import`，随后执行 `--headless --path ... -s res://tests/smoke_test.gd`。导入阶段仅在子进程临时重定向 APPDATA / LOCALAPPDATA 到项目测试目录，结束即恢复，避免写全局编辑器配置与缓存；冒烟运行使用原用户环境并核对真实玩家存档指纹。

- [导入日志](../tests/.runtime/frontend_import.log) / [导入退出码](../tests/.runtime/frontend_import_exit.txt)
- [完整冒烟日志](../tests/.runtime/frontend_final_smoke.log) / [冒烟退出码](../tests/.runtime/frontend_smoke_exit.txt)

最终导入退出码 **0**，导入日志无 ERROR / WARNING；最终冒烟退出码 **0**，无 ERROR / WARNING。世界层 **260 条 / 13 组**、UI 层 **755 条 / 13 组**新增断言全部通过，加上原有 5405 条，共 6420 条：

```text
[SMOKE] 世界层新增 260 ASSERTIONS（13组）
[SMOKE] UI层新增 755 ASSERTIONS（13组）
[SMOKE] 6420 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

实际主场景渲染额外通过 IDE 的 OpenGL Compatibility 后台截图检查（IDE 使用 MagicLomix 4.7.1 rc；指定 4.7.2 的验收依据为上述两条命令），runtime_error_count=0。已查看最终接入 4 张 PNG 后的渲染帧，未发现视差边缘露底和 HUD 布局遮挡新增问题。

室内底部楼板断面的踩入问题按 17 号方案保留：本轮仅加后墙脚线，不收窄行走带，继续保护 140px 绕行几何。完整新美术覆盖仍取决于其余成品交付；运行时加载入口和回退已经就绪。
