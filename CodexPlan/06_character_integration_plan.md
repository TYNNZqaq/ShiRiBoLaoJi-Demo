# 《十日伯劳记》角色立绘包接入与形象修复 — Codex 工程执行方案

> 本文档基于对项目新引入立绘包 `角色驻场/角色idle/`（27 张透明背景全身斜侧面立绘）与现有 `assets/characters/{portraits,avatars,player}/`、`data/npcs.json`、`NpcAnchor`、`WorldSceneBase` 的完整实测盘点，规划由 **Codex** 落地执行的 Godot 4.7 工程改造方案。
> 实施过程中须严格遵守项目根目录 [AGENTS.md](../AGENTS.md) 的数据驱动、单例隔离与测试隔离约束。

---

## 1. 现状诊断与资产盘点结论

### 1.1 新立绘包（`角色驻场/角色idle/`）实测规格
目录中共包含 **27 张** `Format32bppArgb` 透明背景 PNG（对应 `data/npcs.json` 全部 27 名独立角色）：
- **标准规格（25 张）**：`1024×1536` RGBA 透明 PNG，人物占画布高度约 `1293–1439 px`（`84%–94%`），底部透明留白 `botPad = 45–137 px` 不等。
- **高分辨率差异（1 张）**：`01智勇_idle_斜侧面.png` 为 `1664×2496` RGBA（同为 `2:3` 比例，字符高度 `2311 px`，`botPad = 83 px`）。
- **紧裁切异常（1 张）**：`03郑秀秀_idle_斜侧面.png` 为 `348×1017` RGBA（左右透明边距被紧裁切，`botPad = 24 px`），**严禁直接按 2:3 拉伸**，必须保持纵横比居中补齐左右透明边距。
- **缺口（4 组）**：`data/npcs.json` 另有 4 个 `is_group_alias: true` 合并户主条目（`chen_parents`、`zhou_parents`、`xuya_parents`、`gulin_parents`，其中 `chen_parents` 用于任务 `C-06`、`zhou_parents` 用于任务 `C-08`），需由对应父母双方立绘左右并排合成为双人驻场图，覆盖全部 **31 个** NPC 条目。
- **比例问题**：原图中儿童（如 `04顾琳` 高度 `1367 px`、`11豆豆` `1293 px`）与成人（如 `02何一刚` `1309 px`）在画布内几乎同高，若在世界场景使用统一缩放系数会导致儿童与成人一样高，必须按人物年龄/身份校准目标世界像素高度。

### 1.2 现有世界展示与半身立绘/头像缺陷
1. **世界场景 `NpcAnchor.gd` 仍在使用 256×256 圆头像**：目前仅加载 `avatar_path` 并以 `scale = 0.5, position.y = -100` 悬浮显示，缺少全身驻场立绘、脚底落地对齐与头顶标签避让。
2. **现存半身立绘与头像存在批量抠图破损**：
   - `55ed690` 初版提交的 **7 名核心角色**（`heyigang`、`zhengxiuxiu`、`gulin`、`xuya`、`wanqing`、`wangxiufang`、`zhaojianguo`）的 `*_bust.png` 与 `*_avatar.png` 质量完好，**必须保留不动**。
   - `tang_hui_bust.png` / `tang_hui_avatar.png` 为九年前失踪女工的**黑色剪影设定**，默认**建议保留剪影**（由策划决定是否揭面）。
   - `677baf8` 批次从 `角色基础形象/` 阈值抠图生成的其余 **23 个角色**存在明显破损（如 `he_zhiyong`、`zhang_shifu`、`doudou`、`gulin_mother`、`cai_ayi`、`lao_wu`、`chen_xiaowen`、`zhou_father` 及 4 组 `*_parents_bust.png` / `*_parents_avatar.png` 出现残余米黄背景块、横线、头发/衣袖抠穿白洞，以及父母头像头部缩在底部的问题）。可同步利用干净的 `角色驻场/角色idle/` 上半身与面部裁切重建修复。
3. **`PlayerZhiyong` 约束不可破坏**：`tests/smoke_test.gd` 明确校验 `PlayerZhiyong/AnimatedSprite2D` 含 `idle` 6 帧、`run_side` 8 帧、`run_back` 8 帧，因此主角序列帧 `assets/characters/player/zhiyong_*.png` **保持不变**，其渲染身高（`362 × 0.78 ≈ 282.4 px`）作为全院角色世界身高标尺。

---

## 2. 完整保留边界（严禁改动）

- **严禁修改或删除** `角色驻场/`、`角色基础形象/`、`美术/`、`智勇Sprite_Sheet/` 目录内的任何原始文件。
- **严禁覆盖或替换**以下 7 名角色原有精绘 `*_bust.png` 与 `*_avatar.png`：
  `heyigang`、`zhengxiuxiu`、`gulin`、`xuya`、`wanqing`、`wangxiufang`、`zhaojianguo`。
- **严禁改动** `assets/characters/player/zhiyong_side_run.png`、`zhiyong_run_back.png` 及 `PlayerZhiyong.gd` 的 6/8/8 帧动画结构。
- **严禁破坏** `DialogueOverlay.gd` 现有占位正文 `"无"` 硬约束、启动场景 `StartupScreen`、以及 `tests/smoke_test.gd` 原第 1–10 组核心断言。

---

## 3. 角色资产映射、身高标尺与朝向总表

> 基准参照：`PlayerZhiyong`（9 岁主角）在 `3024×1296` 世界画布上实测脚底到头顶高度为 **`282.4 px`**（门框高度约 `400 px`）。

| `npc_id` | 姓名 | `角色驻场/角色idle/` 源文件 | 原图朝向 (`idle_facing`) | 目标世界身高 (`world_height_px`) | 半身/头像修复策略 |
| :--- | :--- | :--- | :---: | :---: | :--- |
| `he_zhiyong` | 何智勇 | `01智勇_idle_斜侧面.png` | `left` | `282` | 从 idle 裁切重建 bust/avatar |
| `heyigang` | 何一刚 | `02何一刚_idle_斜侧面.png` | `right` | `368` | **保留原 bust/avatar** |
| `zhengxiuxiu` | 郑秀秀 | `03郑秀秀_idle_斜侧面.png` | `left` | `348` | **保留原 bust/avatar** |
| `gulin` | 顾琳 | `04顾琳_idle_斜侧面.png` | `left` | `282` | **保留原 bust/avatar** |
| `gulin_mother` | 顾琳母亲 | `05顾琳母_idle_斜侧面.png` | `right` | `348` | 从 idle 裁切重建 bust/avatar |
| `gulin_father` | 顾琳父亲 | `06顾琳父_idle_斜侧面.png` | `left` | `370` | 从 idle 裁切重建 bust/avatar |
| `wanqing` | 万青 | `07万青_idle_斜侧面.png` | `left` | `352` | **保留原 bust/avatar** |
| `xuya` | 许雅 | `08许雅_idle_斜侧面.png` | `left` | `282` | **保留原 bust/avatar** |
| `xuya_mother` | 许雅母亲 | `09许雅母_idle_斜侧面.png` | `right` | `348` | 从 idle 裁切重建 bust/avatar |
| `xuya_father` | 许雅父亲 | `10许雅父_idle_斜侧面.png` | `left` | `368` | 从 idle 裁切重建 bust/avatar |
| `doudou` | 豆豆 | `11豆豆_idle_斜侧面.png` | `right` | `240` | 从 idle 裁切重建 bust/avatar |
| `wangxiufang` | 王秀芳 | `12豆豆奶奶_idle_斜侧面.png` | `left` | `336` | **保留原 bust/avatar** |
| `zhao_dazhuang` | 赵大壮 | `13赵大壮_idle_斜侧面.png` | `right` | `286` | 从 idle 裁切重建 bust/avatar |
| `zhaojianguo` | 赵建国 | `14赵大壮爷爷_idle_斜侧面.png` | `left` | `356` | **保留原 bust/avatar** |
| `chen_xiaowen` | 陈小雯 | `15陈小雯_idle_斜侧面.png` | `right` | `282` | 从 idle 裁切重建 bust/avatar |
| `chen_mother` | 陈小雯母亲 | `16陈小雯母_idle_斜侧面.png` | `right` | `348` | 从 idle 裁切重建 bust/avatar |
| `chen_father` | 陈小雯父亲 | `17陈小雯父_idle_斜侧面.png` | `left` | `370` | 从 idle 裁切重建 bust/avatar |
| `zhou_qingqing` | 周青青 | `18周青青_idle_斜侧面.png` | `right` | `278` | 从 idle 裁切重建 bust/avatar |
| `zhou_mother` | 周青青母亲 | `19周青青母_idle_斜侧面.png` | `right` | `348` | 从 idle 裁切重建 bust/avatar |
| `zhou_father` | 周青青父亲 | `20周青青父_idle_斜侧面.png` | `right` | `368` | 从 idle 裁切重建 bust/avatar |
| `zhang_shifu` | 张师傅 | `21张师傅_idle_斜侧面.png` | `right` | `372` | 从 idle 裁切重建 bust/avatar |
| `cai_ayi` | 蔡阿姨 | `22蔡阿姨_idle_斜侧面.png` | `right` | `346` | 从 idle 裁切重建 bust/avatar |
| `lao_wu` | 居委会老吴 | `024居委会老吴_idle_斜侧面.png` | `right` | `366` | 从 idle 裁切重建 bust/avatar |
| `li_jingguan` | 李警官 | `25李警官_idle_斜侧面.png` | `left` | `374` | 从 idle 裁切重建 bust/avatar |
| `tram_driver` | 电车司机 | `26电车司机_idle_斜侧面.png` | `right` | `368` | 从 idle 裁切重建 bust/avatar |
| `tang_hui` | 唐蕙 | `27唐蕙_idle_斜侧面.png` | `left` | `350` | **保留神秘剪影 bust/avatar** |
| `gu_yiwei` | 顾一薇 | `顾一薇_idle_斜侧面.png` | `right` | `350` | 从 idle 裁切重建 bust/avatar |
| `chen_parents` | 陈小雯父母 | 合成：`17陈小雯父` + `16陈小雯母` | `right` | `368` | 双人并排重建 bust/avatar |
| `zhou_parents` | 周青青父母 | 合成：`20周青青父` + `19周青青母` | `right` | `368` | 双人并排重建 bust/avatar |
| `xuya_parents` | 许雅父母 | 合成：`10许雅父` + `09许雅母` | `left` | `368` | 双人并排重建 bust/avatar |
| `gulin_parents` | 顾琳父母 | 合成：`06顾琳父` + `05顾琳母` | `left` | `370` | 双人并排重建 bust/avatar |

---

## 4. 离线资产预处理与导出规范（PowerShell + `.NET System.Drawing`）

> **环境说明**：当前 Windows 工作区实测未安装 Python，请使用系统内置 **PowerShell 5.1 + `.NET System.Drawing`** 编写一次性预处理脚本（脚本可放在 `tests/.runtime/` 并在完成后清理，不留在正式源码目录）。

### 4.1 导出正式驻场立绘 `res://assets/characters/idle/<npc_id>_idle.png`（共 31 张）
1. **单人 27 张标准画幅**：统一输出 **`512×768`**（`Format32bppArgb` 透明 PNG）。
   - 计算原图非透明像素（`alpha > 10`）精确包围盒 `(minX, minY, maxX, maxY)`；
   - 按固定内容高度 **`716 px`**（对应 `y ∈ [32, 748]`，顶留白 `32 px`、底留白固定 **`20 px`**）等比缩放（`InterpolationMode.HighQualityBicubic`、`PixelOffsetMode.HighQuality`），水平居中绘制到 `512×768` 透明画布；
   - 这样对 `03郑秀秀_idle_斜侧面.png`（`348×1017`）与 `01智勇_idle_斜侧面.png`（`1664×2496`）均可实现**零拉伸等比对齐**，且全部 27 张立绘的脚底基线统一锁定在画布 **`y = 748`**（距离底边固定 `20 px`）！
2. **双人父母 4 张标准画幅**：统一输出 **`768×768`**（`Format32bppArgb` 透明 PNG）。
   - 父亲按内容高度 `716 px` 绘制在左侧（中心 `x ≈ 240`），母亲按性别身高比（`348 / 370 × 716 ≈ 673 px`）绘制在右侧（中心 `x ≈ 528`），两人脚底同时对齐画布 **`y = 748`**；
   - 若父母朝向不一致，可按需镜像其中一人使两人自然面向画面中心或同一侧。

### 4.2 修复 23 组破损半身立绘（`*_bust.png`）与头像（`*_avatar.png`）
利用 `角色驻场/角色idle/` 干净透明原图，仅对第 3 节标注需重建的 **23 个角色**重新生成：
1. **`*_bust.png`（`1024×1024` RGBA PNG）**：
   - **单人**：取原图非透明包围盒顶部 `minY` 至 `minY + charHeight * 0.46`（头顶到腰上/胸口），保持宽高比等比放大填充至高度 `940 px`（顶部留白 `84 px`，底边贴齐 `y = 1024`），水平居中绘制到 `1024×1024` 透明画布。
   - **双人父母**：分别裁取父/母上半身 `46%` 区域，按男女身高比左父右母并排底对齐绘制到 `1024×1024` 画布，无任何背景块或横线残留。
2. **`*_avatar.png`（`256×256` RGBA PNG）**：
   - **单人**：取原图非透明包围盒顶部 `minY` 至 `minY + charHeight * 0.24`（头肩特写，包含完整头部与衣领），按正方形居中裁剪并双三次缩放到 `256×256` 透明 PNG（四角绝对透明，不填充米黄色）。
   - **双人父母**：分别裁取父/母头部 `22%` 区域左右并排居中缩放至 `256×256`（垂直居中于画布中部偏上，彻底解决原 `*_parents_avatar.png` 头部缩在底边的问题）。

### 4.3 执行 Godot 无头资源导入
资产生成完毕后，**必须**先执行一次无头导入，生成全部 `.png.import` 与 `.godot/imported/` 缓存：
```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
```

---

## 5. 数据驱动配置改造（`data/npcs.json` & `data/config.json`）

### 5.1 `data/npcs.json` 字段扩展
为全部 31 个 NPC 条目保留现有字段不变，新增 3 个数据字段：
```json
{
  "id": "heyigang",
  "portrait_path": "res://assets/characters/portraits/heyigang_bust.png",
  "avatar_path": "res://assets/characters/avatars/heyigang_avatar.png",
  "idle_path": "res://assets/characters/idle/heyigang_idle.png",
  "world_height_px": 368,
  "idle_facing": "right"
}
```
- `idle_path`：对应 `res://assets/characters/idle/<id>_idle.png`；
- `world_height_px`：采用第 3 节校准表中的目标世界像素身高；
- `idle_facing`：`"left"` 或 `"right"`，用于自动面向玩家转向计算。

### 5.2 `data/config.json` 新增 `scene_npcs` 配置段
将场景站位坐标与常驻/时段驻场规则完全数据化，杜绝在脚本中硬编码 `650 + i * 400`：
```json
  "scene_npcs": {
    "positions": {
      "StreetResidentialA": {
        "lao_wu": [1030, 1105],
        "gulin": [1520, 1130],
        "zhou_parents": [1420, 1110],
        "zhao_dazhuang": [1840, 1125],
        "zhou_qingqing": [2020, 1115],
        "cai_ayi": [2320, 1110],
        "xuya": [2280, 1125],
        "chen_xiaowen": [2430, 1120],
        "wanqing": [2480, 1115],
        "zhaojianguo": [2580, 1115]
      },
      "StreetResidentialB": {
        "wangxiufang": [860, 1115],
        "zhang_shifu": [1140, 1110],
        "chen_parents": [1620, 1115],
        "chen_xiaowen": [1860, 1120],
        "zhaojianguo": [2150, 1115]
      },
      "ZhiyongHome": {
        "heyigang": [1010, 1095],
        "zhengxiuxiu": [2040, 1095]
      },
      "TramCrossing": {
        "li_jingguan": [1780, 1115],
        "tram_driver": [2260, 1115]
      },
      "GulinHome": {
        "gu_yiwei": [680, 1090],
        "gulin_mother": [1180, 1085],
        "gulin_father": [1420, 1085],
        "wanqing": [1720, 1090],
        "gulin": [2060, 1090]
      },
      "XuyaHome": {
        "xuya_mother": [1180, 1085],
        "xuya_father": [1760, 1085],
        "xuya": [2080, 1090]
      },
      "ZhangRepairShop": {
        "zhang_shifu": [1680, 1090]
      }
    },
    "fallback_slots": {
      "StreetResidentialA": [[1030, 1115], [1480, 1120], [1920, 1120], [2380, 1115]],
      "StreetResidentialB": [[860, 1115], [1620, 1115], [2020, 1115], [2420, 1115]],
      "ZhiyongHome": [[1010, 1095], [2040, 1095], [2280, 1095]],
      "TramCrossing": [[1560, 1115], [1780, 1115], [2260, 1115]],
      "GulinHome": [[1180, 1090], [1460, 1090], [1760, 1090], [2060, 1090]],
      "XuyaHome": [[1180, 1090], [1760, 1090], [2080, 1090]],
      "ZhangRepairShop": [[1680, 1090], [2260, 1090]],
      "StairwellA": [[720, 1090], [1120, 1090]],
      "StairwellB": [[720, 1090], [1420, 1090]]
    },
    "ambient_residents": {
      "ZhiyongHome": [
        {"npc_id": "heyigang", "action_kind": "visit", "title": "何一刚"},
        {"npc_id": "zhengxiuxiu", "action_kind": "visit", "title": "郑秀秀"}
      ],
      "StreetResidentialA": [
        {"npc_id": "gulin", "action_kind": "play_talk", "title": "顾琳", "requires_play_slot": true},
        {"npc_id": "xuya", "action_kind": "play_talk", "title": "许雅", "requires_play_slot": true},
        {"npc_id": "chen_xiaowen", "action_kind": "play_talk", "title": "陈小雯", "requires_play_slot": true},
        {"npc_id": "zhao_dazhuang", "action_kind": "play_talk", "title": "赵大壮", "requires_play_slot": true},
        {"npc_id": "zhou_qingqing", "action_kind": "play_talk", "title": "周青青", "requires_play_slot": true}
      ],
      "ZhangRepairShop": [
        {"npc_id": "zhang_shifu", "action_kind": "visit", "title": "张师傅", "hide_when_hospitalized": true}
      ],
      "GulinHome": [
        {"npc_id": "gulin", "action_kind": "visit", "title": "顾琳"},
        {"npc_id": "gulin_mother", "action_kind": "visit", "title": "顾琳母亲"},
        {"npc_id": "gulin_father", "action_kind": "visit", "title": "顾琳父亲"},
        {"npc_id": "wanqing", "action_kind": "visit", "title": "万青"},
        {"npc_id": "gu_yiwei", "action_kind": "visit", "title": "顾一薇", "day_min": 10}
      ],
      "XuyaHome": [
        {"npc_id": "xuya", "action_kind": "visit", "title": "许雅"},
        {"npc_id": "xuya_mother", "action_kind": "visit", "title": "许雅母亲"},
        {"npc_id": "xuya_father", "action_kind": "visit", "title": "许雅父亲"}
      ],
      "TramCrossing": [
        {"npc_id": "li_jingguan", "action_kind": "inquiry", "title": "李警官", "day_min": 10},
        {"npc_id": "tram_driver", "action_kind": "inquiry", "title": "电车司机", "day_min": 10}
      ]
    }
  }
```

> **防误抢 E 键原则**：`ZhiyongHome` 内 `heyigang`（`x=1010`）距柜台（`780`）`230 px`、距监控（`1240`）`230 px`；`zhengxiuxiu`（`x=2040`）距饭桌（`1720`）`320 px`、距床（`2480`）`440 px`，严格保证与 `InteractHotspot` 的 `E` 键最近距离判定互不干扰。

---

## 6. 核心场景与脚本改造设计

### 6.1 `scenes/entities/NpcAnchor.tscn` 与 `scripts/entities/NpcAnchor.gd`
1. **保留节点名称兼容**：继续使用 `$AvatarSprite`（`Sprite2D`）与 `$CollisionShape2D`（`RectangleShape2D`），避免破坏既有节点结构引用。
2. **加载全身立绘与精确脚底落地**：
   - 在 `NpcAnchor._ready()` 中优先读取 `npc.get("idle_path", "")`，校验 `ResourceLoader.exists()` 后加载；仅缺失时回退 `avatar_path` / `unknown_silhouette_256.png`。
   - **规范化缩放计算**：由于第 4.1 节已将所有 `*_idle.png` 的非透明人物高度统一规范为 `716 px`、脚底统一对齐画布 `y = 748`（距底边 `20 px`），在 `NpcAnchor` 中：
     - `var target_height: float = float(npc.get("world_height_px", 340.0))`
     - `var scale_factor: float = target_height / 716.0`
     - `avatar.scale = Vector2.ONE * scale_factor`
     - **脚底基线对齐**：`avatar.centered = true` 时，画布中心在 `y = 384`，脚底在 `y = 748`（相对中心 `+364 px`）。设脚底落地偏移为与 `PlayerZhiyong` 齐平的 `ground_offset_y = -24.0`，则：
       `avatar.position = Vector2(0.0, -24.0 - 364.0 * scale_factor)`
     - （若检测到加载的是回退图 `256×256` 等非 `768` 高资产，保持旧回退布局 `scale = 0.5, position.y = -100`。）
3. **碰撞盒与头顶提示避让**：
   - `CollisionShape2D.shape` 在 `_ready()` 按实体独享副本 `shape.duplicate()` 动态适配为 `Vector2(clampf(180.0 * scale_factor + 80.0, 160.0, 260.0), target_height + 24.0)`，中心 `position = Vector2(0.0, -24.0 - target_height * 0.5)`，点击立绘全身任意部位均可响应；
   - `caption_base_y = -24.0 - target_height - 76.0`（始终悬于头顶上方，不遮挡脸部）；`caption.position.y = caption_base_y`；
   - `prompt.position.y = 4.0`、`interaction_icon.position.y = 8.0`（落于脚底下方地面，不挡身体）；
   - 将 `caption` / `prompt` / `interaction_icon` 的 `z_index` 保持高于角色，确保提示清晰可见。
4. **朝向联动、悬停与昼夜色调**：
   - 记录 `base_facing: String = String(npc.get("idle_facing", "right"))`；在 `_process()` 中当玩家距离 `< INTERACTION_RADIUS * 1.35` 时，根据 `player.global_position.x > global_position.x` 自动调整 `avatar.flip_h`，让 NPC 面向走近的智勇；
   - 悬停高亮仅调制 `avatar.modulate` 或维持 `modulate` 渐亮，不发白刺眼；
   - 根据 `TimeSystem.is_night_slot()` / `is_rain_day()` 同步对 `avatar.modulate` 施加温和环境光色（白天 `Color.WHITE`、夜晚 `Color(0.76, 0.83, 0.96, 1.0)`、暴雨 `Color(0.84, 0.9, 0.96, 1.0)`），使人物融入环境。

### 6.2 `scripts/world/WorldSceneBase.gd`（站位调度与 Y-Sort）
1. **任务/事件优先占位 + 常驻角色补充**：
   - 先收集可完成的 `TaskManager.accepted_task_ids` 与 `TaskManager.get_available_events()`（逻辑保持与现有一致）；
   - 再读取 `GameConfig.config_data.get("scene_npcs", {}).get("ambient_residents", {}).get(world_kind, [])`：
     - 若对应 `npc_id` **已**出现在本场景任务/事件锚点中，则跳过（不重复生成同一个人在同一房间站两个）；
     - 校验条件：`requires_play_slot`（`TimeSystem.is_play_slot()`）、`day_min` / `day_max`、`hide_when_hospitalized`（张师傅住院即 `TimeSystem.current_day >= 3 and not bool(LoopSaveManager.get_flag("zhang_discharged", false))`）；
     - 命中时生成 `NpcAnchor`，`payload` 为 `{"kind": action_kind, "npc_id": npc_id}`。
2. **坐标解析与防重叠微错开**：
   - 优先取 `scene_npcs.positions[world_kind][npc_id]`；缺失则按顺序取 `scene_npcs.fallback_slots[world_kind]`；
   - 若同一坐标已被前一个锚点占用（例如同一 NPC 在同场景同时挂了 2 个可用事项），自动水平错开 `±150 px` 并钳制在 `WalkableBounds` 安全横坐标内；
   - 默认朝向：未指定或无玩家靠近时，朝向场景中心或面向玩家出生点方向。
3. **2.5D 深度 Y-Sort**：
   - 在 `WorldSceneBase._physics_process()` 中更新 `player.z_index = int(player.position.y)`，并在每次 `refresh_interactions()` 为每个 `NpcAnchor` 设置 `anchor.z_index = int(anchor.position.y)`（背景 `BackgroundDay`/`BackgroundNight`/`RainOverlay` 保持在默认负层或 `z_index = 0` 且开启世界内角色相对层级，或设 `Background` `z_index = -1000`、`SealOverlay` `z_index = 1500`、`Hotspots` `z_index = 500`）。注意：若设 `z_index = int(y)`，**务必将背景与 `RainOverlay` 设为 `z_index = -100`、`SealOverlay` 设为 `z_index = 2000`**，确保角色不会跌到背景后方！

### 6.3 `DialogueOverlay.gd` 与 `NpcSandboxPanel.gd` 兼容性核对
- `DialogueOverlay.gd` 仍通过 `npc["portrait_path"]` 加载 `1024×1024` 半身立绘；第 4.2 节修复 23 张破损图后，对话立绘即刻无白洞、无残余背景块，无需改动 `DialogueOverlay.gd` 的 UI 坐标与 `"无"` 硬约束。
- `NpcSandboxPanel.gd` 仍通过 `npc["avatar_path"]` 加载 `256×256` 头像；第 4.2 节修复 23 张破损头像后，圆形遮罩框内与右侧拍立得详情卡片自动呈现干净头像，尤其是 4 组父母头像不再缩在底部或出现米黄方块。

---

## 7. `tests/smoke_test.gd` 验收断言扩展

在**完全保留原有第 1–10 组测试不变**的基础上，在第 1 组或新增 `_test_character_idle_integration()` 中追加以下验证（严格使用 `res://tests/.runtime/smoke_loop.json` 隔离存档）：
1. **31 名 NPC 驻场资产全量校验**：
   - `npcs_by_id.size() == 31`；
   - 全部 31 个 NPC 均配置 `idle_path`（以 `res://assets/characters/idle/` 开头）、`world_height_px > 0`、`idle_facing in ["left", "right"]`；
   - `ResourceLoader.exists(idle_path)` 为 `true`，纹理尺寸单人等于 `(512, 768)`、双人父母等于 `(768, 768)`，且具备有效 Alpha 透明通道（`detect_alpha() != Image.ALPHA_NONE`），四角像素全透明（`alpha == 0`）。
2. **世界身高标尺校验**：
   - 儿童角色（`he_zhiyong`, `gulin`, `xuya`, `doudou`, `zhao_dazhuang`, `chen_xiaowen`, `zhou_qingqing`）`world_height_px <= 290`；
   - 成年角色（如 `heyigang`, `zhengxiuxiu`, `zhang_shifu`, `li_jingguan`）`world_height_px >= 335`。
3. **修复后半身立绘与头像质量校验**：
   - 全部 31 组 `portrait_path`（`1024×1024`）与 `avatar_path`（`256×256`）有效加载，且 23 组重建头像四角透明（不再出现旧米黄矩形边缘像素）。
4. **场景实体与 UI 交互回归**：
   - 在 `Main.tscn` 下切换至 `S1`（`ZhiyongHome`）、`S0`（`D1_5` 玩耍时段）、`S12`（`D1` 在岗 vs `D3` 住院隐藏张师傅）、`S9`（`D10` 警官与司机驻场），校验 `NpcAnchors` 节点成功加载 `idle_path` 贴图、`caption.position.y < -200`（位于头顶上方不挡脸）、且无任何脚本报错；
   - 原有 1–10 组测试全部通过。

---

## 8. 验收命令与交付标准

Codex 执行完成后，必须依次运行以下两条命令并确认全部通过（退出码 `0`）：

```powershell
# 1) 重新导入全部新建/重建的 PNG 资产
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import

# 2) 运行全量自动化验收测试
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

最终交付需汇报：
- 新增与修改文件清单；
- 资产规范化与破损头像/立绘修复统计（确认 7 名精绘角色与 `tang_hui` 剪影未被误覆盖）；
- 两条命令的实际输出与 `[SMOKE] ALL TESTS PASSED!` 断言结果。
