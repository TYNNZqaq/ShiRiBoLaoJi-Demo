# Batch U1 / I1 正式美术合流与 UI 验收

2026-12-09。按根目录 AGENTS.md、18 号 UI 方案及 16 号方案 2.2 / 2.3 节实施。

## 结果

- U1：21 / 21 件完成迁移，其中 20 张运行时贴图、1 张归档母版。
- I1：28 / 28 件完成迁移，其中 14 件道具、2 张拍立得、10 张插画、2 张归档母版。
- 共复制 49 个 PNG；46 张进入新运行时目录。源文件和目标文件 SHA256 全部相同，无覆盖、无源 `.import` 复制。
- `ui_skin_v2.enabled=true`，22 个 `assets` 键均为 `formal`，14 件道具与全部 10 张插画解析正常。
- `clue_illust_ded_relic_hairpin.png` 已补齐并激活，当前没有暂缺项。通过内存替换为不存在路径，验证单件道具回退、插画空路径与居中标题；恢复配置后自动激活。
- 官方 Godot 4.7.2：导入退出码 0；全量无头回归退出码 0；7,197 条断言通过，错误和警告均为 0。

## 本次文件归属与只读边界

修改文件：

| 文件 | 本次变更 |
| --- | --- |
| `assets/ui/atlas_manifest.json` | 原文末尾追加 4 个 UI 顶层块 |
| `scripts/ui/MainHUD.gd` | 日历安全区、行距、居中文具盒与道具栏、窄提示签、箭头按钮尺寸 |
| `scripts/ui/ClueDeductionPanel.gd` | 标题及结果提示移出软木包边，棉线端点对齐图钉，预览文字限制在纸卡内 |
| `scripts/ui/LoopEndOverlay.gd` | 胜利分支标题和统计排入纸面留白，保留旧皮肤文字布局与死亡分支 |
| `scripts/ui/TaskBookPanel.gd` | 新纸面状态文字加深；完成章绕中心旋转，奖励文字与印章分开 |
| `scripts/ui/ClueGalleryPanel.gd` | 缺图标题命名及纸面墨色；锁定相纸编号提高对比度 |
| `tests/smoke_test.gd` | 保留既有测试，追加清单、正式解析、布局、缺图回退断言；W1 锁校验前仅剥离新增 UI 后缀 |

新增文件：

- 下表列出的 46 张 PNG，各自的 46 个运行时 `.png.import`。
- `美术/美术/ui5_retro_hud_widgets.png`、`ui6_items_sheet.png`、`ui7_clues_polaroids.png`，原有空 `美术/.gdignore` 保持不变。
- `tests/frontend_ui_capture.gd`、同名 `.gd.uid`、`tests/frontend_ui_capture.tscn`：本次截图用的可复现 fixture；其存档标记异常及重拍限制见文末，不应据此声称渲染隔离通过。
- 本报告。日志、截图、开工基线和机器审计放在已忽略的 `tests/` 验收目录内。

工作区开始时已有 W1 / W21 等未提交改动，本次没有回退这些内容。以开工快照核验：

- 2,764 个保护文件 SHA256：**0 改动**。包括生产源目录、旧 UI PNG 与 `.import`、角色、占位图、数据表、世界脚本和场景、世界 Shader、`project.godot`。
- 16 张原世界底图：**16 / 16 匹配**。
- `basemap_sha256_lock.json` 当前实际包含 **296 项**，全部匹配；`boundary-before.json.reference_sha256` 实际包含 **315 项**。需求中的“319 项”与当前文件条目数不同，未修改锁文件来凑数。
- 上述 315 项边界检查全部通过。清单按原有 W1 规则剥离新增块后比对原锁；另外独立确认仅移除本次 UI 后缀即逐字还原开工时的完整清单，含 `world_prompts`。
- `hud_money_derivatives`、`ui`、`ui2`、`ui4`、`world_prompts` 内容及次序保持不变。
- `data/items.json`、`data/clues.json`、`data/npcs.json`、整个 `data/config.json` 均未修改；因此 `world_visual`、`scene_grounding` 保持原样。
- `scripts/world/*.gd`、`scripts/entities/*.gd`、`scripts/main/Main.gd`、主场景及世界场景、世界 Shader：**0 误改**。
- `前端升级/.gdignore` 仍为 0 字节空文件，整个生产目录原有文件均未变化。

机器记录：[最终审计](tests/.runtime/u1_i1_final_audit.json)、[49 件复制回执](tests/.runtime/u1_i1_migration.json)、[开工快照](tests/.runtime/u1_i1_before.json)。

## U1 21 件清单

所有运行时路径均以 `assets/` 开头，以下为其后缀；母版只归档，不参与运行时加载。

| 编号 | 目标文件 | 尺寸 | 状态 / 皮肤键 |
| --- | --- | --- | --- |
| U1 | `ui/overlays/liner_diary_ruled_spread.png` | 1420×780 | 激活 `task_liner` |
| U2 | `ui/overlays/liner_clue_kraft_spread.png` | 1420×780 | 激活 `clue_liner` |
| U3 | `ui/overlays/pad_cork_deduction_overlay.png` | 1020×620 | 激活 `deduction_pad` |
| U4 | `ui/overlays/liner_right_page_index.png` | 380×740 | 激活 `deduction_index_liner` |
| U5 | `ui/overlays/overlay_map_compound_foldout.png` | 960×640 | 激活 `npc_map_foldout` |
| U6 | `ui/overlays/inspect_evidence_tray.png` | 540×540 | 激活 `inspect_tray` |
| U7 | `ui/overlays/victory_cassette_overlay.png` | 850×810 | 激活 `victory_overlay` |
| U8 | `ui/atlas_slices/ui5/hud_tear_calendar_card.png` | 360×116 | 激活 `hud_calendar` |
| U9 | `ui/atlas_slices/ui5/hud_todo_ruled_slip.png` | 356×216 | 激活 `hud_todo` |
| U10 | `ui/atlas_slices/ui5/hud_pencilbox_tray.png` | 540×148 | 激活 `hud_item_tray` |
| U11 | `ui/atlas_slices/ui5/panel_clipboard_popup.png` | 512×512 | 激活 `popup_panel` |
| U12 | `ui/atlas_slices/ui5/btn_paper_choice_strip.png` | 680×74 | 激活 `choice_strip` |
| U13 | `ui/atlas_slices/ui5/btn_metal_plate_hd.png` | 340×92 | 激活 `metal_button` |
| U14 | `ui/atlas_slices/ui5/tab_bookmark_kraft_active.png` | 180×96 | 激活 `bookmark_active` |
| U15 | `ui/atlas_slices/ui5/tab_bookmark_kraft_idle.png` | 180×96 | 激活 `bookmark_idle` |
| U16 | `ui/atlas_slices/ui5/pin_brass_red_tack.png` | 48×48 | 激活 `pin` |
| U17 | `ui/atlas_slices/ui5/line_red_cotton_tile.png` | 64×16 | 激活 `cotton_tile` |
| U18 | `ui/atlas_slices/ui5/stamp_task_done.png` | 128×64 | 激活 `stamp_done` |
| U19 | `ui/atlas_slices/ui5/stamp_case_solved.png` | 240×240 | 激活 `stamp_solved` |
| U20 | `ui/atlas_slices/ui5/avatar_unknown_charcoal_256.png` | 256×256 | 激活 `avatar_unknown` |
| U21 | `美术/美术/ui5_retro_hud_widgets.png`（完整项目路径） | 2048×2048 | 归档 |

## I1 28 件清单

14 件正式道具均为 `assets/ui/items_formal/<下列文件名>.png`，512×512 RGBA，实际图标解析全部指向正式路径：

| 编号 | 文件名（不含 `.png`） | 编号 | 文件名（不含 `.png`） |
| --- | --- | --- | --- |
| I1 | `item_demolition_notice` | I8 | `item_fresh_flower` |
| I2 | `item_cassette_flyer` | I9 | `item_garden_trowel` |
| I3 | `item_milk_cup` | I10 | `item_gold_earring` |
| I4 | `item_candy` | I11 | `item_hairpin_half` |
| I5 | `item_flower_bookmark` | I12 | `item_monitor_tape` |
| I6 | `item_cassette_player` | I13 | `item_toolbox_oil` |
| I7 | `item_comic_book` | I14 | `item_withered_flower` |

拍立得及插画均位于 `assets/ui/clues_formal/`：

| 编号 | 文件名 | 尺寸 | 状态 |
| --- | --- | --- | --- |
| I15 | `polaroid_frame_clean.png` | 300×400 | 激活 `polaroid_frame`；透明取景窗 |
| I16 | `polaroid_locked_back.png` | 300×400 | 激活 `polaroid_locked` |
| I17 | `clue_illust_demolition_notice.png` | 248×248 | 激活 |
| I18 | `clue_illust_flowerbed_broken.png` | 248×248 | 激活 |
| I19 | `clue_illust_hairpin_half.png` | 248×248 | 激活 |
| I20 | `clue_illust_store_night_window.png` | 248×248 | 激活 |
| I21 | `clue_illust_worker_old_photo.png` | 248×248 | 激活 |
| I22 | `clue_illust_cctv_static.png` | 248×248 | 激活 |
| I23 | `clue_illust_flower_feud.png` | 248×248 | 激活 |
| I24 | `clue_illust_stray_cat_night.png` | 248×248 | 激活 |
| I25 | `clue_illust_ded_guarded_flowerbed.png` | 248×248 | 激活 |
| I26 | `clue_illust_ded_relic_hairpin.png` | 248×248 | 已补齐并激活 |
| I27 | `美术/美术/ui6_items_sheet.png`（完整项目路径） | 2304×2304 | 归档 |
| I28 | `美术/美术/ui7_clues_polaroids.png`（完整项目路径） | 2048×2048 | 归档 |

所有 10 张插画按规格满幅不透明，Alpha=255；其他新贴图保留透明边。49 件源文件均通过原 U1 / I1 像素质检及其 SHA256 核对。

## 增量清单与导入

只无损追加生产补丁中的 `standalone_overlays`、`ui5_retro_hud_widgets`、`ui6_items_sheet`、`ui7_clues_polaroids`。各块与补丁结构完全相同，所有已迁移切片 SHA256 匹配。

IDE 自动选择的 `StreamedTexture2D` 与官方 Godot 4.7.2 不兼容。仅对新增的 46 个运行时导入 sidecar 指定 `texture / CompressedTexture2D`、无损压缩、关闭 mipmap 与 alpha-border 改写，随后由官方引擎重新导入。旧资源 `.import` 没有修改，PNG 本体没有改变。

## 最终排版坐标（1920×1080 设计坐标）

| 检查位置 | 最终值 | 验收 |
| --- | --- | --- |
| CalendarCard 内时间 | `Rect2(18,28,314,44)`，18px，`line_spacing=-6` | 真实 WenKai 两行高度 44，避开顶部 26px 铁夹 |
| SlotPunchStrip | 本地 `Rect2(28,76,294,22)`；圆点本地 y=0 | 全局 y=96..118，位于白纸内，不压时间 |
| ItemTray | `Rect2(640,760,640,200)` | 中心 x=960，容纳原 125px 槽及箭头 |
| ItemBar | 原点 `(745,790)`；槽位局部 x=0/148/296；图标 101×101 | 箭头外沿全局 x=680..1240，中心 x=960 |
| 物品翻页按钮 | 局部 `Rect2(-65,8,55,88)` / `Rect2(440,8,55,88)` | HD 铭牌文字边距单独收窄，实际按钮保持 55px |
| InventoryToggle | `Rect2(760,970,400,58)` | 中心 x=960 |
| ControlsHintBackdrop | `Rect2(400,120,1120,40)` | 节点名、透明包围盒契约保留 |
| ControlsHintSlip | 父节点内 `Rect2(200,0,720,40)` | 全局 x=600..1320，围绕提示文字 |
| 推理台标题 | `Rect2(400,120,800,56)` | 底边 176，小于软木板顶边 190 |
| 推理台结果 | `Rect2(420,814,840,42)` | 位于垫板底边 810 下方，底边 856 小于按钮顶边 865 |
| 棉线与图钉 | 9 点二次贝塞尔、下垂 14px、双层线；纹理平铺 | 首端点=`origin+(155,6)`，与图钉几何中心一致 |
| VictoryTitle | 全局 `Rect2(835,567,410,52)`，34px | 卡内 `(300,442,410,52)`，实际文字避开右上磁带机 |
| VictoryBody | 卡内 `Rect2(300,510,410,112)`，18px，`line_spacing=-4` | 实际高度 112，在中心纸面安全区内，底边 622≤625 |
| ResultCard | `Rect2(535,125,850,810)` | 完全保留 |
| 完成章 | 卡内 `Rect2(230,46,112,56)`，中心 pivot，-8° | 奖励文字缩至左侧 170px 安全列；DoneStrike 保持卡内 |

`time_label` 引用、正式模式“自由行动剩余”、Demo 的“0 / 6”等文本契约保留。正式对话 `BodyLabel Rect2(510,854,880,100)` / 36px / 单字“无”、Demo `Rect2(556,876,780,78)` 及 ConfirmHint 原文均通过既有测试。NotebookHub 同帧切页及 ghost 释放、五礼物滚动越界、胜利 `death_phase=-1`、开启新周目按钮与不发死亡盖章均通过。

## 无头验收

依次执行了需求指定的官方引擎命令，最终两次退出码均为 0。导入阶段将 `APPDATA` / `LOCALAPPDATA` 指向允许写入的临时编辑器配置目录，避免沙箱外的编辑器缓存写入；回归在常规玩家路径下执行，测试存档仍严格使用 `res://tests/.runtime/smoke_loop.json`。

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

| `_test_frontend_ui_upgrade()` 组 | 结果 |
| --- | --- |
| 01 配置、正式 PNG 尺寸 / Alpha、清单、哈希锁、14 道具 / 全线索解析 | PASS |
| 02 GL Compatibility 与 5 个 UI Shader 源码 / 加载契约 | PASS |
| 03 手账同帧换页与 ghost | PASS |
| 04 任务完成章、划线、卡片计数 | PASS |
| 05 拍立得编号、倾角、锁定背板 | PASS |
| 06 棉线 9 点悬垂、正式平铺、图钉、合成同步与失败反馈 | PASS |
| 07 五礼物滚动及边界 | PASS |
| 08 HUD 七时段、日历 / 提示 / 背包排版、飘字、角标与强制事件 | PASS |
| 09 正式对话精确几何、字体、正文与独立箭头 | PASS |
| 10 弹窗、正式物证图标、1.45 倍检视 | PASS |
| 11 内存关皮肤、关动效、单件道具 / 发簪插画缺失回退及恢复激活 | PASS |
| 12 胜利安全区、原卡片 Rect、终态跳过与零死亡信号 | PASS |
| 13 config 与玩家存档 SHA256 不变、隔离路径 | PASS |

- UI：13 / 13 组，985 条断言。
- 世界层：13 / 13 组，807 条断言（含 W21 几何验收 84 条）；既有世界测试函数未删减。
- W1 32 项矩阵：正式绘制 30，完好态保留原底图 2，无资源回退。
- 暂替对白 800 条、死亡演出 1,015 条、HUD 金钱 111 条及全部既有数据 / 玩法 / 场景 / 输入回归通过。
- 总计 **7,197 条断言**；最终日志无 ERROR / SCRIPT ERROR / WARNING。

```text
[SMOKE] UI层新增 985 ASSERTIONS（13组）
[SMOKE] 7197 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

日志：[导入](tests/u1_i1_import.log)、[全量回归](tests/u1_i1_smoke.log)。

## 实机图与存档核验说明

通过内置受保护的后台捕获，在 MagicLomix 4.7.1.rc 的 OpenGL Compatibility 渲染器中运行保存后的主场景 fixture；运行时错误为 0。下列 7 张游戏视口图均为 1920×1080，已经逐张查看。官方 4.7.2 的验证范围为上面的导入与全量无头测试。

- [HUD 与展开物品栏](tests/screenshots/u1_i1_01_hud_inventory.png)：铁夹下两行文字清晰，三槽与箭头居中且在内衬内。
- [任务本与完成章](tests/screenshots/u1_i1_02_task_book.png)：奖励文字与完成章互不遮挡。
- [线索拍立得](tests/screenshots/u1_i1_03_clue_polaroids.png)：透明窗口、插画、编号及锁定背板清晰。
- [软木推理台](tests/screenshots/u1_i1_04_deduction_cotton.png)：标题 / 结果移出包边，四卡红线、图钉及右侧预览均可见。
- [人物本与赠礼](tests/screenshots/u1_i1_05_npc_gifts.png)：折页图与档案清晰，赠礼保持滚动裁剪。
- [正式物证检视](tests/screenshots/u1_i1_06_evidence_tray.png)：发卡 PNG 透明边干净，托盘与说明清晰。
- [胜利结案卡](tests/screenshots/u1_i1_07_victory_case.png)：标题与统计不压磁带机或干花，按钮与结案章保留。

上述图片未见白边噪点、铁夹遮字或文字压磁带机。已有图片足以核验本次布局。

最后一次成功截图的内部存档一致性标记为 `false`，原因尚未解释，不能将这个标记记为通过。为补充诊断申请的额外重拍被自动审批拒绝，理由是可能触及原生存档；已停止重复截图，没有绕过拒绝。原始标记保留在 [渲染几何记录](tests/.runtime/u1_i1_visual_geometry.json)。

独立只读检查确认：原生 `TenDayShrike/save_loop.json` 的存在性、SHA256 与修改时间均不变（修改时间仍为 2026-12-08）；SHA256 为 `9ad17593ac338caf19ae72c06c2834dba4af94074997dd56dd2d7d8d6b2315e1`。官方无头回归的 UI 13/13 也确认玩家存档存在性及哈希不变。此结论记录于最终审计，不依赖截图脚本的异常标记。
