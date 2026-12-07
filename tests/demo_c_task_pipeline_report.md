# C 类任务 Demo 管线验收报告

验收环境：Godot 4.7.2 stable（Windows），2026-12-07。

> 本文保留 Demo 初版验收记录。随后用户指出人物脚部离地，已补充真实路面校准与画面复核；最新站位、几何指标及 4207 条断言结果见 [人物落地整改日志](actor_ground_contact_fix_log.md)。初版锚点几何通过不代表已验证实际画面落地。

## 实装文件

| 文件 | 改动 |
| --- | --- |
| `data/config.json` | 50 元目标、可关闭的 demo_mode、08 第 4.2 节完整九场景站位和朝向、死亡资产槽位 |
| `data/items.json` | 两项磁带相关描述同步 50.00 元 |
| `data/tasks_c.json` | 14 项高薪、C-04/S12、C-08/S11、独立全天 Demo 窗口 |
| `scripts/autoload/GameConfig.gd` | Demo 查询和仅作用于内存的覆盖接口 |
| `scripts/autoload/TimeSystem.gd` | 强制事件静默、Demo 结算锁、末日边界信号分流 |
| `scripts/autoload/NpcManager.gd` | Demo 室内门禁放行 |
| `scripts/autoload/LoopSaveManager.gd` | Demo 死亡结算结果 |
| `scripts/autoload/TaskManager.gd` | 宽池、首推、动态额度、计数持久化、六项任务死亡事务 |
| `scripts/autoload/UIManager.gd` | 宿命过场入口和盖章信号 |
| `scripts/main/Main.gd` | 延迟推入死亡过场、死亡存档恢复、退出时清理绑定 |
| `scripts/world/WorldSceneBase.gd` | 读取配置朝向、Demo 张师傅驻场、同一 NPC 多事项共用实体 |
| `scripts/ui/MainHUD.gd` | 零工体验进度、空任务提示 |
| `scripts/ui/TaskBookPanel.gd` | 取消替换选择、动态额度、备选任务滚动区 |
| `scripts/ui/DemoDeathTransitionOverlay.gd` | 牛奶过场、Esc 阻断、左键/Space/Enter 加速 |
| `scenes/ui/DemoDeathTransitionOverlay.tscn` | 全屏模态过场场景 |
| `scripts/ui/LoopEndOverlay.gd` | 死亡档案、干血 Shader、朱砂印章下压和微震、翻页/返回标题 |
| `tests/smoke_test.gd` | 正式模式原 1–12 组、动态经济适配、第 13 组 Demo 全链路 |

## 九场景实际几何校验

各场景选取包含相应任务、玩耍驻场或 D10 驻场的代表时段，遍历全部已生成 NPC 与全部可达热区，并逐对校验人物间距。表内距离均为实际引擎输出；“—”表示该样本无相应人物对。

| 物理场景 | 在场 NPC | 最近热区距离 | 单人最小横距 | 含双人最小横距 | 结果 |
| --- | ---: | ---: | ---: | ---: | --- |
| StreetResidentialA | 9 | 152.78 px | 160 px | — | PASS |
| StreetResidentialB | 5 | 197.20 px | 335 px | 245 px | PASS |
| ZhiyongHome | 2 | 227.02 px | 1080 px | — | PASS |
| XuyaHome | 3 | 160.26 px | 430 px | — | PASS |
| GulinHome | 5 | 147.34 px | 320 px | — | PASS |
| TramCrossing | 2 | 191.93 px | 450 px | — | PASS |
| StairwellA | 1 | 480.73 px | — | — | PASS |
| StairwellB | 1 | 803.60 px | — | — | PASS |
| ZhangRepairShop | 1 | 362.63 px | — | — | PASS |

全部 NPC 满足热区净空 ≥130 px；同屏人物满足单人横距 ≥150 px、含双人横距 ≥215 px，或纵距 ≥64 px。另校验脚底 -24 px、Z-Sort、配置坐标/朝向、左右站定点、墙柱/楼梯水管/自行车架/乒乓球台/石砌花坛避让。

## 双轨测试结果

执行命令（标准输出与标准错误另保存于 `tests/.runtime/demo_pipeline_smoke.log`）：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

实际退出码：`0`。末尾原始输出：

```text
[SMOKE] Demo 路线 = C-01 → C-11 → C-04 → C-08 → C-06 → C-05；D1_1 → D1_7；死亡信号1次
[SMOKE] Demo 验收：自然/点击过场、盖章、标题继续、六条线索继承、一键取缔全部通过
[SMOKE] 3276 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

通过真实驻场对话完成六项零工，跨越 D1_5 不被强制事件打断；验证五项进度磁盘重载、自然过场与点击加速、Esc 和世界输入阻断、盖章信号及震屏复位、返回标题后继续死亡存档、翻回七月一日和六条线索继承。取缔测试恢复正式窗口、2 次替换上限、住院/好感/帮助门禁、HUD 与强制对话，且正式规则下完成六项任务不触发 Demo 死亡。

## 保护边界与取缔方式

- 与本次实施前快照比较，553 个受保护文件未改变，包含五个原始美术目录、主角/NPC 实体脚本和场景、交互基线、`DialogueOverlay.gd` 与 `project.godot`。
- `WorldSceneBase.gd` 的脚底排序、动态间距、位置解算、安全推离和出生点五个既有函数保持原样。
- 14 项正式 `open_windows` 保持原样；原 1–12 组测试函数完整保留，仅三处旧经济数值表达式改为动态读取配置。
- 全程使用 `res://tests/.runtime/smoke_loop.json`；测试包含玩家存档存在性及 SHA256 不变断言。
- 死亡专用 PNG 尚未导入，当前按契约回退到牛奶道具、现有纸卡与 `author_emblem.png` 加精确署名。五项正式资产放入 `assets/ui/death_ending/` 并导入后自动优先使用。
- 正式版取缔：将 `data/config.json` 的 `demo_mode.enabled` 改为 `false`。50 元高薪基准与九场景精细站位保留。测试/调试可调用 `set_demo_mode_override(false)`，通过 `clear_demo_mode_override()` 恢复磁盘配置。
