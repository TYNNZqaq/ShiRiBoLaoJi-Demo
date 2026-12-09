# Batch W1 世界层独立接入验收

本次仅补齐 17 号方案。18 号 UI / HUD / 手账方案未执行。开始时工作区已经存在世界层、UI 层未提交实现及 ui_skin_v2 配置；保留这些内容，以下变更以本次开始的文件 SHA256 为基准。

## 本次文件变更

新增复制 28 张 PNG，保留 4 张与生产成品 SHA256 相同的既有 W1 PNG；Godot 自动生成新增 PNG 的 .import，未复制任何源 .import。32 项路径和实际消费节点见下表。

本次修改的既有文件：

- `assets/ui/atlas_manifest.json`
- `scripts/entities/InteractHotspot.gd`
- `scripts/main/Main.gd`
- `scripts/world/WorldNarrativeStates.gd`
- `scripts/world/WorldSceneBase.gd`
- `scripts/world/WorldVisualRig.gd`
- `scripts/world/WorldWeatherRig.gd`
- `shaders/character_env_light.gdshader`
- `shaders/world_puddle_ripple.gdshader`
- `tests/smoke_test.gd`

另新增本报告；测试截图夹具、原始日志、逐项激活清单及校验数据放在 `tests/.runtime/w1_acceptance/`，不参与正式运行。

以下 17 号组件在任务开始时已具备，本次检查后复用：`data/config.json` 的完整 world_visual、六室内 floor_profile；`scenes/main/Main.tscn` 的暖黑 FadeRect 与 LocationStamp；PlayerZhiyong / NpcAnchor / GroundContactShadow 的角色增强；WorldFallbackTextures / WorldPromptArt；其余三枚世界 Shader。配置与 Main.tscn 本次没有改动。

修正包括：夜封条先回退同状态日版并乘冷蓝色，再回退斑马线；正式涟漪纹理接入局部 UV Shader；角色纹理仅采样一次；交互标题与吊牌 Tween 显隐/透明度/位置同步；地点签按配置布局并在直接切场时隐藏。

## 保护边界与 SHA256

- Stage 0 `capture_boundary.py --verify`：通过，16 张原底图、319 项锁定文件、changed_count=0。该结果为迁移和代码修改前的核验。
- 本次前后保护边界：2034 个受保护既有文件 SHA256 一致，违规项 0。
- UIManager.gd、scripts/ui/*.gd、scenes/ui/*.tscn、三枚既有 UI Shader、9 个 scenes/world/*.tscn、全部既有角色/占位/UI 图像、data/items.json / clues.json / npcs.json、所有生产源目录本次均 0 字节变化。
- `前端升级/.gdignore` 为 0 字节，原始 SHA 锁文件没有改动。
- atlas_manifest.json 仅尾部追加 world_prompts；移除该新块后，整份原文件字节完全相同，四个原顶层块未重排/重写。
- 原清单 SHA256：`11345540e9b41928bd7f9030be5880368f77430cfab448e36cfca081425c59a0`。
- data/config.json 本次整文件 SHA256 不变；未新增、删除或改写 ui_skin_v2。
- 原 smoke 中 785 行断言源码逐字保留，删除/改写行数 0。
- 对获准追加的清单元数据，测试重建追加前原文字节再交给既有 SHA 断言，同时新增对 world_prompts 内容及 SHA 的独立校验。

| 原底图 | 原锁 SHA256（当前一致） | 结果 |
|---|---|---|
| `building_a_day.png` | `1faf66cff04b37141d1915fd0f574dd7d5160ef80eaf952794dbfa7443d23a9d` | PASS |
| `building_a_night.png` | `5a581d7c39b35991f03d62681f2b8ad80bc71ca2529b71ff41af74f5d1b32d24` | PASS |
| `building_b_day.png` | `1a94abdb7bf7aacbdcf5814d0d0aba1fdd00481ebfe776a5fd4bb7fb86b268e3` | PASS |
| `building_b_night.png` | `5cfc008b2fad85bd3e7b7b3fa0e972e479cd6e975d080cd147ce8fd9947a4203` | PASS |
| `gulin_home_day.png` | `148a01800d6e44d12d695ec968ddbfe9fafc69a36d1f915471d475f3557de852` | PASS |
| `gulin_home_night.png` | `8a7e3f0b71fe180e44f614cf69095a77b1c6acd2bf998bae3d91ae756992b545` | PASS |
| `lightrail_day.png` | `8da2c332266b731fcafcc943482aaaad5c88b75dccb8f64c27194ef9b41c4b9f` | PASS |
| `lightrail_night.png` | `f1a54e6813422b5a506ad39b1575ce30ad8f3e369708ab00904d4a8a6fba0079` | PASS |
| `stairwell_unit_day.png` | `112386e9b37d5f923991b7feccbe80d8766dfaa18741bfdf6f7a03b851d65cc1` | PASS |
| `stairwell_unit_night.png` | `c12361ddb635308619e0eb6541f4f94b4cd81213d80789f72ecec0416d5c8e75` | PASS |
| `xuya_home_day.png` | `e9583c9b21c299c6e7934361fe2d87d994624f0f989363f388f3fdfa959db4b9` | PASS |
| `xuya_home_night.png` | `5bf864218119bfd3f2994bb2a1b3063813d807195d1039554d2ca4dbdc6e2f19` | PASS |
| `zhang_repair_shop_day.png` | `788e74fe12357ebeef6fa00bf7b556fa067f38d0f94b2125d6823bdc689cfffd` | PASS |
| `zhang_repair_shop_night.png` | `ad2ea64bfd49cfd25224f2e4b073419e5a55bf59ddbdb51e0b08a8e4dc631398` | PASS |
| `zhiyong_home_day.png` | `93d21ccbbfffb07821e19878fa2a488bc549780be5d208a7d0eaaf4bad63af61` | PASS |
| `zhiyong_home_night.png` | `36887041c1eeabdcec81e41f73294d1885c5e8eeb9e1b9ddeb80ce9e9af61310` | PASS |

## 32 项 W1 实际激活

正式 PNG **32/32**，优雅回退 **0/32**。这是昼夜/叙事状态矩阵下的实际节点与 Shader uniform 引用核验；各贴图按时段/天数/标志条件显示，不表示同屏同时显示。缺图回退保留并通过内存缺图夹具验收。

| # | assets/ 下路径 | 本次迁移 | 实际消费节点 | 状态 |
|---|---|---|---|---|
| 1 | `scenes/parallax/fg_street_a_day.png` | 保留同内容 | `ForegroundSprite` | 正式 PNG |
| 2 | `scenes/parallax/fg_street_a_night.png` | 复制 PNG | `ForegroundSprite` | 正式 PNG |
| 3 | `scenes/parallax/fg_street_b_day.png` | 保留同内容 | `ForegroundSprite` | 正式 PNG |
| 4 | `scenes/parallax/fg_street_b_night.png` | 保留同内容 | `ForegroundSprite` | 正式 PNG |
| 5 | `scenes/parallax/fg_tram_day.png` | 复制 PNG | `ForegroundSprite` | 正式 PNG |
| 6 | `scenes/parallax/fg_tram_night.png` | 复制 PNG | `ForegroundSprite` | 正式 PNG |
| 7 | `scenes/states/flowerbed_state_intact_day.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 8 | `scenes/states/flowerbed_state_intact_night.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 9 | `scenes/states/flowerbed_state_damaged_day.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 10 | `scenes/states/flowerbed_state_damaged_night.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 11 | `scenes/states/flowerbed_state_rain_washed_day.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 12 | `scenes/states/flowerbed_state_rain_washed_night.png` | 复制 PNG | `FlowerbedState` | 正式 PNG |
| 13 | `scenes/states/tram_seal_construction_day.png` | 复制 PNG | `TramSealState` | 正式 PNG |
| 14 | `scenes/states/tram_seal_construction_night.png` | 复制 PNG | `TramSealState` | 正式 PNG |
| 15 | `scenes/states/tram_seal_police_d10_day.png` | 复制 PNG | `TramSealState` | 正式 PNG |
| 16 | `scenes/states/tram_seal_police_d10_night.png` | 复制 PNG | `TramSealState` | 正式 PNG |
| 17 | `scenes/states/monitor_state_broken_day.png` | 保留同内容 | `MonitorState` | 正式 PNG |
| 18 | `scenes/states/monitor_state_broken_night.png` | 复制 PNG | `MonitorState` | 正式 PNG |
| 19 | `scenes/states/monitor_state_repaired_day.png` | 复制 PNG | `MonitorState` | 正式 PNG |
| 20 | `scenes/states/monitor_state_repaired_night.png` | 复制 PNG | `MonitorState` | 正式 PNG |
| 21 | `scenes/fx/fx_sunbeam_wedge.png` | 复制 PNG | `Sunbeam_0` | 正式 PNG |
| 22 | `scenes/fx/fx_dappled_leaf_mask.png` | 复制 PNG | `LeafShadow` | 正式 PNG |
| 23 | `scenes/fx/fx_tungsten_halo.png` | 复制 PNG | `LampHalo_bedside` | 正式 PNG |
| 24 | `scenes/fx/fx_rain_streak.png` | 复制 PNG | `@CPUParticles2D@66772` | 正式 PNG |
| 25 | `scenes/fx/fx_puddle_ripple_ring.png` | 复制 PNG | `Puddle/ripple_texture` | 正式 PNG |
| 26 | `scenes/fx/fx_dust_mote.png` | 复制 PNG | `SunlitDust` | 正式 PNG |
| 27 | `ui/world_prompts/tag_hotspot_kraft_9slice.png` | 复制 PNG | `CaptionTag` | 正式 PNG |
| 28 | `ui/world_prompts/badge_key_brass_e.png` | 复制 PNG | `BadgeE` | 正式 PNG |
| 29 | `ui/world_prompts/pin_distant_glint.png` | 复制 PNG | `DistantGlint` | 正式 PNG |
| 30 | `ui/world_prompts/marker_npc_story_seal.png` | 复制 PNG | `StoryMarker` | 正式 PNG |
| 31 | `ui/world_prompts/marker_npc_task_clip.png` | 复制 PNG | `TaskMarker` | 正式 PNG |
| 32 | `ui/world_prompts/cursor_walk_chalk_ring.png` | 复制 PNG | `ChalkRing` | 正式 PNG |

## 自动化验收

用户要求的 Godot 4.7.2 两条命令已按顺序执行，最终均退出 0，最终日志 ERROR / FAIL / SCRIPT ERROR 均为 0。编辑器临时数据和缓存通过进程环境重定向至获准临时目录；测试存档始终为 `res://tests/.runtime/smoke_loop.json`。

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

17 号 6.1 既有契约全部通过：6/8/8 帧、首帧昼夜/暴雨显隐、封条与热区距离、NPC 脚底和 scale、avatar 契约色与 flip_h、140px 走廊绕行、S0 热区 ≥130px、阴影和胶囊几何、Demo 管线、死亡时间轴与暂替对白双轨。

17 号 6.2：

```text
[SMOKE][FRONTEND] WORLD 01/13 配置与16底图锁 PASS
[SMOKE][FRONTEND] WORLD 02/13 九场景绝对Z与只读底图 PASS
[SMOKE][FRONTEND] WORLD 03/13 分时调色与交叉淡化 PASS
[SMOKE][FRONTEND] WORLD 04/13 三机位视差覆盖 PASS
[SMOKE][FRONTEND] WORLD 05/13 花坛坐标与退让 PASS
[SMOKE][FRONTEND] WORLD 06/13 叙事三态与双态 PASS
[SMOKE][FRONTEND] WORLD 07/13 角色受光与呼吸契约 PASS
[SMOKE][FRONTEND] WORLD 08/13 分层暴雨窗雨水洼倒影 PASS
[SMOKE][FRONTEND] WORLD 09/13 交互签微光与模态 PASS
[SMOKE][FRONTEND] WORLD 10/13 脚步阴影与落点反馈 PASS
[SMOKE][FRONTEND] WORLD 11/13 暖黑转场与地点签 PASS
[SMOKE][FRONTEND] WORLD 12/13 缺图内存回退 PASS
[SMOKE][FRONTEND] WORLD 13/13 隔离与可选视觉截图 PASS
[SMOKE][W1] 正式PNG实际激活 32/32，优雅回退 0/32
[SMOKE] 世界层新增 733 ASSERTIONS（13组）
[SMOKE] 6907 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

完整 smoke 还回归了本次开始前已存在的 UI 专项；没有新增 UI 实现。HUD 金钱 111 条、Demo 暂替对白 800 条、死亡结局 1015 条均通过。

短时渲染：MagicLomix 内置 Godot 4.7.1 rc，OpenGL Compatibility，30 帧，runtime_error_count=0；检查 S0 日间花坛视野，正式前景、花坛、角色与牛皮纸签正常显示。此截图仅证明该视野的渲染，D7/夜间的行为由无头断言验证。截图见 `tests/.runtime/w1_acceptance/w1_day_parallax.png`。

## 证据文件

- `tests/.runtime/w1_acceptance/git-status-short.txt`：完整 git status --short。
- `tests/.runtime/w1_acceptance/git-status-before.txt`：开始时状态，证明 UI 等 M 项为预存。
- `tests/.runtime/w1_acceptance/boundary-audit.json`：本次 SHA 边界和 16 张原底图完整哈希。
- `tests/.runtime/w1_acceptance/w1_runtime_assets.json`：32 项实际激活节点、SHA256。
- `tests/.runtime/w1_acceptance/migration.json`：28 张复制 / 4 张同内容保留。
- `tests/.runtime/w1_acceptance/import-final.log` / `smoke-final.log`：最终完整原始日志。

## 保留事项

室内底部踩入楼板断面仍受 140px 走廊契约约束，本轮未收窄行走带，待策划确认后另行处理。
