# 《十日伯劳记》日升二手商店（`S8` 独立物理场景化）— 美术资产生产工作流规范与执行提示词

> **文档定位**：依据用户审定的「日升二手商店（SINCE 1987 · 西四 27）」21:9 概念图（已只读归档于 `二手商店/原图/concept_ref/risheng_secondhand_shop_concept.jpg`），将原本暂借轻轨道口（`TramCrossing`）热区弹窗代替的策划场景 **`S8`（二手商店）** 升级为第 10 个正式 2D 横版物理场景 **`SecondhandShop`**，生产配套 **昼夜全景空镜底图、沿街近景视差层、柜台 50 元磁带播放器「待售 / 已售」双态贴片，以及白发店主（孙爷爷）柜台驻场微动序列、对话半身立绘与圆形头像**。
>
> **工作流兼容**：100% 沿用 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md)、[23_opening_cutscene_storyboard_and_art_workflow.md](./23_opening_cutscene_storyboard_and_art_workflow.md) 与 [24_system_settings_panel_art_workflow.md](./24_system_settings_panel_art_workflow.md) 的 **GPT-6.1 主美编排 + Seedream 5.0 Pro（2K，每分支 4 候选）+ 本地节点 `user.muzimi.startup_key` / `user.muzimi.startup_normalize` + Python 逐像素硬断言 + `1920×1080` 实机合成预览** 原生架构，独立落盘于 `二手商店/`（含 0 字节 `.gdignore` 隔离）。
>
> **工程衔接**：配套 Codex 工程接入实施方案见 [27_secondhand_shop_codex_plan.md](./27_secondhand_shop_codex_plan.md)；双阶段一键启动提示词汇总见 [28_secondhand_shop_prompts.md](./28_secondhand_shop_prompts.md)。

---

## 〇、硬性边界声明（防破坏既有 `smoke_test.gd` SHA256 边界锁）

1. **既有资产与历史文档 100% SHA256 只读锁死**：
   - 16 张既有世界场景底图 `assets/scenes/{building_a,building_b,lightrail,stairwell_unit,zhiyong_home,xuya_home,gulin_home,zhang_repair_shop}_{day,night}.png`（`3024×1296`）**绝对只读**；
   - 全部既有 `assets/**`（尤其 **`assets/ui/atlas_manifest.json`** 已被 `开场动画/质检/boundary-before.json` 锁定 SHA256，严禁修改！）、`前端升级/**`、`开场/**`、`开场动画/**`、`死亡结局/**`、`设置界面/**`、`美术/**`、`场景/**`、`角色基础形象/**`、`角色驻场/**`、`智勇Sprite_Sheet/**` 以及 **`CodexPlan/01..25`、`CodexPlan/README.md`** 全部只读，0 字节改动。
2. **独立隔离生产目录与全新命名空间**：
   - 美术工作流阶段所有候选图、工作流回执、质检报告与成品统一写入 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\二手商店\`，首步保持 `二手商店/.gdignore` 为 **0 字节空文件**；
   - 成品统一输出至 `二手商店/成品/<去掉 res://assets/ 前缀的镜像路径>`，全部位于全新独立子目录 **`scenes/secondhand_shop/…`** 与 **`characters/secondhand_shop/…`**，与既有 `assets/` 零同名冲突，路径中严禁出现 `patch`（`atlas_manifest_patch.json` 除外）。
3. **美术生产阶段工程文件零触碰**：
   - 美术工作流执行期间严禁修改 `scripts/`、`scenes/`、`data/`、`shaders/`、`tests/`、`project.godot` 或 `user://` 存档（由 `python 二手商店/工作流/capture_boundary.py --verify` 强制校验文件元数据与 SHA256，任何改动即 `exit 1`）。
4. **概念图「人景分离 + 物态分离」核心原则**：
   - 概念图中站在玻璃柜台后的**白发老爷爷店主**与柜台台面的 **50 元磁带播放器主推展品** **严禁直接烘焙进 `3024×1296` 静态背景底图**！背景底图必须为“柜台后空无一人、露出完整第三列木货架”的纯净空镜，使运行时能够动态驱动老板 4 帧呼吸打量动画、夜间/剧情显隐以及购得随身听后柜面从「待售 `50.00 元`」切换为「空托架 `已售出`」。

---

## 一、概念图视觉拆解与空间图层架构（`3024×1296` 21:9 基准画幅）

```text
┌────────────────────────────── 3024 × 1296 (21:9 世界全景画幅，SceneCamera zoom=0.833333) ──────────────────────────────┐
│ [顶部做旧米黄墨绿边门头大招牌 y=18..275]  左:旧货买卖/家具家电 │ 中: 日升二手商店 SINCE 1987 │ 右:杂货百货/光盘书籍     │
│ ┌──────┬───────────────────────────────────────────────────────────────────────────────────────────────┬────────────┐ │
│ │西四27│  [门楣木梁 + 3盏暖钨丝吊灯: (1295,368) / (1812,368) / 裸泡(2032,552)]                         │  收音机    │ │
│ │      │  ┌───────────┬─────────────┬─────────────────┬─────────────────┬───────────────────────────┐  │  维修·配件 │ │
│ │ 高价 │  │ 第1列木架 │  第2列木架  │   第3列中轴木架 │   第4列木架     │  第5列木架 + 右矮柜       │  │  [古董风扇]│ │
│ │ 回收 │  │ 地球仪    │ 14寸CRT电视 │  圆挂钟/功放机  │  暖水瓶/旧收音机│  搪瓷杯/彩色玻璃瓶        │  │  电视扇    │ │
│ │ 旧家电  │ 收音机/钟 │ 双卡收录机  │  ┌───────────┐  │  磁带卡座       │  黄铜大喇叭古董留声机     │  │  各类家电  │ │
│ │ 旧家具  │ 纸箱堆    │ 老相机      │  │ 白发孙爷爷│←─┼── SH_CH_01 (4帧柜台驻场微动层, 不焊死在底图)│  │  收购出售  │ │
│ │ 旧书籍  │           │             │  └─────┬─────┘  │                 │  + 暖光小台灯(2326,796)   │  │            │ │
│ │      │  │           │      ┏━━━━━━┷━━━━━━━━┷━━━━━━━━┷━━━━━━┓          │                           │  │ [绿植陶罐] │ │
│ │[旧木 │  │           │      ┃ [SH_ST_01/02 50元随身听双态层]┃          │                           │  │            │ │
│ │ 电视]│  │           │      ┃ 中央木框玻璃陈列柜台 (x=1140..2060)      │                           │  │            │ │
│ └──────┴──┴───────────┴──────┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛──────────┴───────────────────────────┴──┴────────────┘ │
│  ══════════════════════════ 门前连续平整青灰水泥人行道行走带 (Walkable Pavement: y=1110..1296) ═════════════════════  │
│     ← 返回轻轨道口(240,1040)     旧家电架查看(940,940)   日升老板·选购磁带机(1560,930)   古董留声机查看(2360,940)     │
└───────────────────────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

---

## 二、三批次 9 件交付物硬指标总表（输出至 `二手商店/成品/`，镜像 `res://assets/`）

| 批次 | 资产 ID | 分支 ID (`branch_id`) | 优先级 | 成品相对路径（`二手商店/成品/…`） | 目标尺寸 | 网格 / 抠图底 | 透明通道与核心视觉硬指标 |
| :-: | :-: | :--- | :-: | :--- | :-: | :-: | :--- |
| **SCENE** | `SH_SC_01` | `secondhand_shop_day` | **P0** | `scenes/secondhand_shop/secondhand_shop_day.png` | **`3024×1296`** | 21:9 满幅<br>不透明 | **`Alpha == 255`**：1:1 还原概念图「日升二手商店」午后斜阳全景；**柜台后严格空无一人**，台面中央留净，底部 `y=1100..1296` 为连续平整青灰水泥人行道；平均明度 `L ∈ [48, 175]`，`std ≥ 24`。 |
| **SCENE** | `SH_SC_02` | `secondhand_shop_night` | **P0** | `scenes/secondhand_shop/secondhand_shop_night.png` | **`3024×1296`** | 21:9 满幅<br>不透明 | **`Alpha == 255`**：与日间版 1:1 建筑/货架/柜台像素配准；外街与招牌笼罩冷靛蓝夜影（`#182232~#263344`），店堂内 3 盏钨丝吊灯与留声机小灯散发高反差暖橘聚光并溢出至门前地面；**无人物**；平均明度 `≤ 日间 × 0.82`。 |
| **SCENE** | `SH_SC_03` | `fg_secondhand_shop_day` | **P1** | `scenes/secondhand_shop/fg_secondhand_shop_day.png` | **`3400×1296`** | 1:1 视差<br>`#0000FF` 蓝底 | **32-bit RGBA**（`Alpha==0` 处 `RGB=(0,0,0)`）：最左 9% 水泥电杆暗影、顶边 11% 架空黑电线、右上梧桐透光枝叶、右下老单车车把剪影；**中央核心走廊 `Rect(340..3060, 180..1220)` 透明率 `≥ 96%`**。 |
| **SCENE** | `SH_SC_04` | `fg_secondhand_shop_night` | **P1** | `scenes/secondhand_shop/fg_secondhand_shop_night.png` | **`3400×1296`** | 1:1 视差<br>`#0000FF` 蓝底 | **32-bit RGBA**：与日间视差层 Alpha 剪影完全同构（`IoU ≥ 0.95`），压暗为冷靛青黑夜剪影，内侧叶缘带微弱暖钨丝逆光边。 |
| **STATE** | `SH_ST_01` | `shop_counter_showcase_available` | **P0** | `scenes/secondhand_shop/states/shop_counter_showcase_available.png` | **`640×320`** | 独立贴片<br>`#0000FF` 蓝底 | **32-bit RGBA**（四边边距 `≥ 14px`）：未购入态；小木托上斜放 **1:1 对齐 `item_cassette_player.png` 的银灰三红三铜键随身听 + 黑耳塞**、旁附透明盒原声磁带与手写红字牛皮折角价签 **`50.00 元`**（支持 `--stamp-price` 零错字兜底）。 |
| **STATE** | `SH_ST_02` | `shop_counter_showcase_sold` | **P0** | `scenes/secondhand_shop/states/shop_counter_showcase_sold.png` | **`640×320`** | 独立贴片<br>`#0000FF` 蓝底 | **32-bit RGBA**（四边边距 `≥ 14px`）：已购入态；同机位空木托（留浅防尘印，**无随身听与磁带**）+ 牛皮折角小立牌 **`已售出`**（画内空白由 `--stamp-sold` 本地霞鹜文楷零错字压印）+ 擦机麂皮布角。 |
| **CHR** | `SH_CH_01` | `shopkeeper_risheng_counter_idle` | **P0** | `characters/secondhand_shop/shopkeeper_risheng_counter_idle.png` | **`1024×512`** | `4列×1行` 单格 `256×512`<br>`#0000FF` 蓝底 | **32-bit RGBA**：严格还原概念图约 68 岁银白短发慈祥老店主（白棉背心 + 敞领米白亚麻短袖衬衫 `#dfd5c3`）；腰部以上正面微倾、双手小臂搭隐形台沿的 4 帧呼吸/微笑/眨眼打量循环，**不画木柜台**，4 帧底边漂移 `≤ 4px`。 |
| **CHR** | `SH_CH_02` | `shopkeeper_risheng_bust` | **P0** | `characters/secondhand_shop/shopkeeper_risheng_bust.png` | **`1024×1024`** | 1:1 立绘<br>`#0000FF` 蓝底 | **32-bit RGBA**：符合 `AGENTS.md` 4.3 正式对话半身立绘规格；头顶透明留白 `y ≥ 64px`，四角 `16×16` 纯透明，写实半厚涂手绘笔触对齐 `zhaojianguo_bust.png`。 |
| **CHR** | `SH_CH_03` | `shopkeeper_risheng_avatar` | **P0** | `characters/secondhand_shop/shopkeeper_risheng_avatar.png` | **`256×256`** | 1:1 头像<br>`#0000FF` 蓝底 | **32-bit RGBA**：符合 `AGENTS.md` 4.3 圆形裁剪用头像规格；肩颈以上特写，四边透明留白 `≥ 6px`，四角 `10×10` 纯透明，**不自带金属圆框**。 |

> **附清单交付物**：`二手商店/成品/atlas_manifest_patch.json`（由 `postprocess_secondhand_shop.py` 自动写入全部 9 件成品的尺寸、透明属性与真实 SHA256，绝不直接改写受锁文件 `assets/ui/atlas_manifest.json`）。

---

## 三、多模态选图三维 5 分制评分表（单项 `< 4` 分淘汰重抽）

每次生图后必须运行 `python 二手商店/工作流/candidate_boards.py` 生成 `≤ 1600px` 的 `2×2` 缩略检视板（`二手商店/质检/candidates_<branch_id>.jpg`，**严禁将 2K 原图逐张直接塞入对话上下文**），按以下三项打分：

1. **概念母版与时代材质还原度（`1–5` 分，须 `≥ 4`）**：
   - `SH_SC_01/02` 门头招牌「日升二手商店」、左墙「西四 27 / 高价回收」、右柱「收音机维修 / 古董风扇」、四列深胡桃木旧货架、三盏钨丝灯、右侧黄铜喇叭留声机与中央玻璃陈列柜台构图须高度忠实于概念图；写实半厚涂水粉/油画笔触统一，无二次元、无 3D 塑料感、无现代违和物。
2. **图层分离、透视接地与留白纪律（`1–5` 分，须 `≥ 4`）**：
   - `SH_SC_01/02` 柜台后**绝对无人**，底部 `y=1100..1296` 人行道连续平整可供何智勇走动；`SH_SC_03/04` 中央铺面区完全无遮挡；`SH_CH_01` 4 帧人物间距清晰、无粘连、未把木柜台画进角色图；`SH_ST_01` 随身听造型严格对齐 `item_cassette_player.png`（银灰面板 + 左三暗红键 + 右三黄铜键）。
3. **抠图边缘干净度与双轨零错字（`1–5` 分，须 `≥ 4`）**：
   - 纯蓝 `#0000FF` 去背后轮廓无蓝边色溢、内部无误抠破洞（白背心与银白发丝完整保留不透明）；招牌大字「日升二手商店」笔画端正无伪汉字乱码，柜台小立牌通过 `--stamp-price` / `--stamp-sold` 保证 `50.00 元` 与 `已售出` 100% 零错字。

---

## 四、工作流一键启动提示词（GPT-6.1 + Seedream 5.0 Pro 工作流版）

### 4.1 全量三批一键启动提示词（`Batch SCENE → Batch STATE → Batch CHR`，共 9 件一次推进交付）

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\26_secondhand_shop_art_workflow.md 与 二手商店/工作流/generation-briefs-secondhand-shop.json 中的全部生产、后处理与逐像素质检规范，通过 GPT-6.1 + Seedream 5.0 Pro（2K，每分支 4 张候选）+ 本地去背规范化工作流，依据只读概念母版 二手商店/原图/concept_ref/risheng_secondhand_shop_concept.jpg 为《十日伯劳记》策划场景 S8（日升二手商店 SecondhandShop）生产全部 9 件纯美术 PNG 资产，按 Batch SCENE → Batch STATE → Batch CHR 的顺序推进，并交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\二手商店\：

硬性边界与要求：
1. 确认 二手商店/.gdignore 为 0 字节空文件；开工前先运行 python 二手商店/工作流/build_artflow.py 与 python 二手商店/工作流/capture_boundary.py 固化 SHA256 只读基线；每批交付前必须运行 python 二手商店/工作流/capture_boundary.py --verify，若失败（exit 1）立即停止交付并报告。
2. 16 张既有世界底图 assets/scenes/*_{day,night}.png、受锁清单 assets/ui/atlas_manifest.json、全部既有 assets/**、前端升级/**、开场/**、开场动画/**、死亡结局/**、设置界面/**、美术/** 及 CodexPlan/01..25、CodexPlan/README.md 100% 只读零改动；在美术工作流阶段严禁修改 scripts/、scenes/、data/、shaders/、tests/、project.godot 或 user:// 存档。
3. 每条生图分支以 二手商店/原图/concept_ref/risheng_secondhand_shop_concept.jpg 及对应工程只读母版为参考锚点，使用 Seedream 5.0 Pro（2K，每分支 4 张候选）归档原图至 二手商店/原图/<branch_id>_candidates/：
   - Batch SCENE（4 件）：secondhand_shop_day.png（3024×1296 午后斜阳全景空镜，柜台后严禁烘焙老板，底部保留连续水泥人行道）、secondhand_shop_night.png（3024×1296 冷靛蓝夜街+店内三盏暖钨丝吊灯聚光，与日间 1:1 建筑货架配准且无人物）、fg_secondhand_shop_day.png 与 fg_secondhand_shop_night.png（3400×1296 近景视差层，中央核心走廊 Rect(340..3060, 180..1220) 透明率 ≥96%）；
   - Batch STATE（2 件）：shop_counter_showcase_available.png（640×320，1:1 对齐 item_cassette_player.png 银灰三红三铜键随身听+原声磁带+50.00 元价签）与 shop_counter_showcase_sold.png（640×320，售出后空木托架+已售出小立牌）；
   - Batch CHR（3 件）：还原概念图约 68 岁银白短发、白背心搭敞领米白亚麻短袖衬衫的慈祥店主（孙爷爷）——shopkeeper_risheng_counter_idle.png（1024×512，4×1 单格 256×512 柜台后半身呼吸打量微动序列，不画木柜台）、shopkeeper_risheng_bust.png（1024×1024 正式对话半身立绘，头顶留白 ≥64px）、shopkeeper_risheng_avatar.png（256×256 圆形裁剪用头像，不自带圆框）。
4. 选图与后处理：运行 python 二手商店/工作流/candidate_boards.py --batch ALL 生成 ≤1600px 的 2×2 缩略检视板（严禁把 2K 原图直接塞入上下文），对照 CodexPlan/26 第三节三维 5 分制评分表选出最优候选（若云端 GPT-6.1 节点不可用，在 README.md 与 final-delivery-receipt.json 如实记录并人工多模态审图）；优先调用本地节点 user.muzimi.startup_key / user.muzimi.startup_normalize 并运行 python 二手商店/工作流/postprocess_secondhand_shop.py --batch ALL --stamp-price --stamp-sold 完成蓝底去背消溢色、视差中央走廊镂空、4 帧基线对齐、双轨零错字牌面压印、Alpha==0 像素 RGB 严格归零 RGBA(0,0,0,0) 及 二手商店/成品/atlas_manifest_patch.json 生成。
5. 逐像素硬断言与预览验收：依次运行 python 二手商店/工作流/verify_secondhand_shop_assets.py --batch SCENE / STATE / CHR / ALL（确保全部 exit 0），再运行 python 二手商店/工作流/composite_previews.py 在 二手商店/质检/ 输出 3 张 1920×1080 实机验收合成预览图（日间街景态 / 夜间钨丝灯已售态 / 老板对话买磁带机 UI 叠合态），最后执行 python 二手商店/工作流/capture_boundary.py --verify 复核零越界篡改，并汇总汇报 9 件成品 PNG 的尺寸、透明占比与 SHA256。
```

### 4.2 分批独立启动替换子句（按需单批跑图时替换首段推进范围）

- **仅跑 `Batch SCENE`**：`仅生产 Batch SCENE（日升二手商店 3024×1296 昼夜全景空镜底图 2 件 + 3400×1296 昼夜沿街近景视差层 2 件）并运行 verify_secondhand_shop_assets.py --batch SCENE`
- **仅跑 `Batch STATE`**：`仅生产 Batch STATE（玻璃柜台 640×320 随身听陈列双态贴片 2 件：待售 50.00 元态 + 已售空托架态）并运行 verify_secondhand_shop_assets.py --batch STATE`
- **仅跑 `Batch CHR`**：`仅生产 Batch CHR（日升白发老板孙爷爷角色资产 3 件：1024×512 柜台驻场 4 帧序列 + 1024×1024 对话半身立绘 + 256×256 头像）并运行 verify_secondhand_shop_assets.py --batch CHR`

---

## 五、单图直出备用 Prompt（可直接粘贴至 Seedream / Flux / Midjourney / ComfyUI）

> 完整逐分支中英双语提示词与参数已同步固化于 [`二手商店/工作流/generation-briefs-secondhand-shop.json`](../二手商店/工作流/generation-briefs-secondhand-shop.json) 与 [`二手商店/工作流/secondhand-shop.artflow.json`](../二手商店/工作流/secondhand-shop.artflow.json)。手动抽卡时核心分支可直接复制：

1. **日间全景空镜底图（`secondhand_shop_day.png`，`21:9` → `3024×1296`，附概念图做高权重参考）**：
   - **Prompt**：`2D side-scrolling adventure game street-front shop panoramic empty background plate, 21:9 ultrawide orthographic elevation view, late 1990s Chinese factory neighborhood nostalgic realistic semi-impasto gouache and oil hand-painted style, subtle film grain. Faithfully recreating '日升二手商店' (SINCE 1987): weathered cream-beige fascia signboard with faded teal border across top and brick-red vintage Chinese characters '日升二手商店'; left grey cement wall with green street plate '西四 27', faded blue wooden board '高价回收 旧家电 旧家具 旧书籍', and old wooden CRT TV on ground; right wooden post with vintage painted radio/fan repair sign and sunlit potted plant with ceramic jar; open wooden shopfront revealing four floor-to-ceiling dark walnut shelving bays packed with 90s vintage globe, 14-inch CRT TV, silver dual-cassette boombox, clocks, thermos flasks, three glowing warm tungsten pendant bulbs, brass-horn gramophone on right stand, and central wood-framed glass display counter; bottom 16% height is a continuous flat grey concrete street sidewalk for 2D character walking. CRITICAL: ZERO people in the scene, empty behind the central glass counter exposing the wooden shelves behind it, warm late-afternoon diagonal golden sunlight.`
   - **Negative**：`people, elderly man, shopkeeper, customers, person behind counter, cars, anime, cel shading, neon cyberpunk, modern LCD TV, QR code, fisheye distortion, broken sidewalk.`
2. **夜间钨丝灯全景空镜底图（`secondhand_shop_night.png`，`21:9` → `3024×1296`，以选定日间成图为图生图/结构参考）**：
   - **Prompt**：`Exact same 21:9 orthographic architecture, signage, four walnut shelving bays, gramophone, and central glass counter geometry as the daytime '日升二手商店' plate, transformed into 1999 summer night (8:00 PM). Exterior cement walls, top signboard, side boards, and outer sidewalk ends shrouded in deep cool indigo-slate night shadows (#182232); inside the open shopfront, three hanging tungsten bulbs and a small warm lamp beside the brass-horn gramophone cast rich warm amber-orange tungsten light (#ffb866) across the vintage appliances and glass counter, spilling a soft warm trapezoidal light pool onto the center concrete sidewalk. High-contrast warm-vs-cool suspense nostalgia, ZERO people.`
3. **白发老板对话半身立绘（`shopkeeper_risheng_bust.png`，`1:1` → `1024×1024`）**：
   - **Prompt**：`Official 1:1 square 2D game dialogue bust portrait isolated on solid flat pure blue #0000FF chroma background, late 1990s Chinese nostalgic realistic semi-impasto gouache and oil hand-painted brushwork, at least 8% headroom above head. Kindly ~68-year-old silver-white short-haired Chinese secondhand shopkeeper grandfather from 1999: weathered warm face with gentle crow's-feet wrinkles and compassionate nostalgic smile, soft washed white cotton crew-neck undershirt beneath an unbuttoned cream-beige coarse linen short-sleeve collared shirt (#dfd5c3) with vintage reading glasses in chest pocket, waist-up front view, warm indoor tungsten key light, clean crisp silhouette, NO background shelves, NO frame, NO text.`
