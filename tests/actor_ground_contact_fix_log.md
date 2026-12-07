# 人物脚部离地整改日志

日期：2026-12-07。

## 用户反馈与复现

用户提供的 A 栋街景图共有 **10 人（9 名 NPC + 主角）**，脚部落地表现均不合格：有人悬在墙面/柜台前，有人叠在花坛墙体或楼梯上。已使用隔离预览复现同一任务和驻场组合，并逐一查看九个物理场景的实际引擎渲染。

原验收只证明锚点间距、热区距离与 `anchor.y - 24` 的内部一致性，没有把这些坐标与背景图真实路面核对，因此几何断言通过仍会出现整个人物悬空。这是本次整改补齐的验收缺口。

## 原因

1. 31 张驻场图的有效鞋底基本在素材第 748 行，贴图透明留白不是主要原因。
2. 原 A 栋配置把 NPC 鞋底放在约 `y=1080..1162`，主角初始鞋底约 `y=1096`；这些位置在实际底图中仍属于墙、外摆家具、花坛或楼梯区域。
3. 旧室外行走边界最高只允许锚点到 `y=1220`（鞋底 `1196`），不能把右侧人物正确放到更低的前景道路。
4. B 栋自行车架/球台前、道口铁轨前也存在同类落点问题。六个室内场景经实际渲染复核保留原站位，并补充接触阴影。

## 修复

- `data/config.json`：新增独立的 `scene_grounding`，以底图实际像素定义三处室外场景的行走范围、分段路面边界与出生点；更新对应 NPC 及兜底站位。
- `scripts/world/WorldSceneBase.gd`：统一提供地面投影，应用于出生点和 NPC 位置候选；保留双人间距、脚底排序与防重叠推离。
- `scripts/entities/PlayerZhiyong.gd`：移动整个人物节点落到路面，并让热区可达点采用同一地面约束；脚底胶囊和自动接近逻辑继续保留。
- `scripts/entities/NpcAnchor.gd`：左右站定点采用同一地面约束；将操作提示移到头顶，避免因站位靠近画幅底部而出屏或遮住鞋底。
- 新增 `scripts/entities/GroundContactShadow.gd`：程序绘制柔和接触阴影，与物理脚底对齐，不参与碰撞或鼠标拾取。
- `scripts/ui/MainHUD.gd`：将底部操作说明上移，给真实路面和鞋底留出完整可见空间。
- `tests/smoke_test.gd`：九场景热区距离改用真正可达交互点；新增 `_test_actor_ground_contact()`，检查实际透明像素鞋底、物理脚底、接触阴影、旧悬空坐标回归、花坛/楼梯/球台前道路与 HUD 遮挡。

本次移动的是人物整节点；没有仅向下挪贴图而把碰撞体或 Z-Sort 留在旧位置。

### A 栋 NPC 校准记录

坐标为锚点坐标，鞋底仍严格为 `anchor.y - 24`。

| 人物 | 修复前 `[x,y]` | 修复后 `[x,y]` | 修复后鞋底 Y |
| --- | --- | --- | ---: |
| 豆豆 | `[370,1156]` | `[370,1264]` | 1240 |
| 居委会老吴 | `[720,1104]` | `[720,1246]` | 1222 |
| 赵大壮 | `[1040,1158]` | `[1040,1268]` | 1244 |
| 顾琳 | `[1390,1148]` | `[1390,1266]` | 1242 |
| 陈小雯 | `[1555,1184]` | `[1555,1280]` | 1256 |
| 许雅 | `[1865,1166]` | `[1865,1284]` | 1260 |
| 万青 | `[2045,1182]` | `[2020,1302]` | 1278 |
| 周青青 | `[2205,1186]` | `[2290,1302]` | 1278 |
| 蔡阿姨 | `[2410,1152]` | `[220,1288]` | 1264 |
| 赵建国（其他时段） | `[2610,1168]` | `[220,1224]` | 1200 |

主角默认出生改为 `[520,1280]`，鞋底 `1256`；其余出入口也采用路面出生高度和分段投影。蔡阿姨移出楼梯；花坛前人物鞋底置于真实柏油路。

## 实际画面复核

以下为项目实际渲染的脚部区域，未修改背景或人物原始资产。预览使用 IDE 的 MagicLomix Engine 4.7.1.rc；正式自动化另由指定 Godot 4.7.2 执行。

修复前：

![A栋整改前脚部](.runtime/ground_before_StreetResidentialA_feet.jpg)

修复后（同一驻场组合，仍为 9 NPC + 主角）：

![A栋整改后脚部](.runtime/ground_after_StreetResidentialA_feet.jpg)

完整 PNG：`.runtime/ground_before_StreetResidentialA.png`、`.runtime/ground_after_StreetResidentialA.png`。B 栋与道口对照保存在同目录 `ground_before_*` / `ground_after_*`。

## 无头验收

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

实际退出码：**0**。最终完整工作区共 **4207 条断言通过**，包含已有正式流程、防穿模、六任务 Demo、对白管线与新增落地检查。

```text
[SMOKE] 落地专项：真实路面、人物鞋底/碰撞/阴影对齐与行走投影
[SMOKE] 落地整改：真实路面约束、透明像素鞋底、物理脚底与接触阴影一致；旧悬空坐标回归通过
[SMOKE] 4207 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

完整输出：`.runtime/ground_contact_smoke.log`。

### 九场景几何回归

| 场景 | NPC 数 | 最近可达热区 | 单人最小横距 | 含双人最小横距 | 结果 |
| --- | ---: | ---: | ---: | ---: | --- |
| StreetResidentialA | 9 | 133.42 px | 150 px | — | PASS |
| StreetResidentialB | 5 | 165.30 px | 335 px | 245 px | PASS |
| ZhiyongHome | 2 | 227.02 px | 1080 px | — | PASS |
| XuyaHome | 3 | 160.26 px | 430 px | — | PASS |
| GulinHome | 5 | 147.34 px | 320 px | — | PASS |
| TramCrossing | 2 | 164.45 px | 450 px | — | PASS |
| StairwellA | 1 | 480.73 px | — | — | PASS |
| StairwellB | 1 | 803.60 px | — | — | PASS |
| ZhangRepairShop | 1 | 362.63 px | — | — | PASS |

热区净空继续满足 ≥130 px，单人/含双人间距继续满足 ≥150/215 px 或纵距 ≥64 px。

## 保护检查

- 原始美术、运行时 `assets/`、实体 `.tscn` 和 `project.godot` 共 **1126 个文件 SHA256 未变化**。
- **11 个既有防穿模方法源码原样保留**，包括双方 `get_foot_y()`、主角身侧接近/到达/取消逻辑、世界脚底排序、动态间距和安全推离。
- 胶囊尺寸、-24 px 脚底基线、物理层分工、`group_half_width_px=140` 与 Demo 开关均保留。
- 本次不修改对话数据、`DialogueOverlay.gd` 或任务结算规则；保留工作区既有对白管线。
- 自动化只写 `res://tests/.runtime/` 隔离存档；玩家 `user://save_loop.json` 未改。
- 审计记录：`.runtime/ground_contact_audit.json`。
