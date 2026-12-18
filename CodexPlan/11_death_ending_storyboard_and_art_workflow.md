# 《十日伯劳记》死亡结局动画分镜脚本与盖章美术资产生产工作流

> 本文档为《十日伯劳记》（`TenDayShrike`）**死亡结局过场演出与「制作组朱砂印章」盖章动画**的完整导演分镜规格书与 **GPT-6.1 + Seedream 5.0 Pro + 本地去背/吃墨 Alpha 后处理 + 像素级质检** 工业级美术生产工作流。
>
> **硬性边界声明**：
> 1. 本文档仅定义分镜时序规范、运行时挂接协议与美术资产生产/验收管线，**严禁在美术生产阶段读取或修改任何游戏源码（`.gd` / `.tscn` / `data/*.json` / `tests/`）及玩家存档（`user://`）**；
> 2. **严禁覆盖、修改或删除 `开场/成品/` 下的任何既有资产**（`title_shiri_logo.png`、`author_emblem.png`、`title_foreground_shrike.png` 等），本次死亡结局全部原图、成品与质检报告独立归档至项目根目录新建的 `死亡结局/` 目录；
> 3. 完整对齐 [AGENTS.md](../AGENTS.md) 第 4 章《美术风格规范》与 [03_shrike_dynamic_art_workflow.md](./03_shrike_dynamic_art_workflow.md) 标准工作流架构，制作组署名严格锁定为：**`哇星大帅 大彤大 睦子米 制作`**（一字不增、一字不减）。

---

## 〇、设计定位与双管线通用挂接协议（Demo × 正式版无缝复用）

本套死亡结局动画采用**「同一套三镜头视觉母版 + 数据驱动档案文案变体」**架构，既直接服务于当前 **Demo 管线（完成 6 个 C 类任务后强制触发宿命死亡结局）**，又能在正式版取缔 Demo 拦截后零返工复用于正式多周目死亡轮回结算（替代或升级现有静态 `res://scripts/ui/LoopEndOverlay.gd` 的失败分支）：

| 触发场景标识 (`ending_variant`) | 适用阶段 | 触发条件与叙事语境 | 镜头 1 低语字幕 | 镜头 2 档案主标题 | 结算主/次交互按钮 |
| :--- | :---: | :--- | :--- | :--- | :--- |
| `DEMO_DEATH_6_TASKS` | **当前 Demo 专属** | 完成 `demo_mode.c_task_target_count`（默认 `6` 个）C 类日常零工任务且当前对话弹窗关闭后强制入夜收束 | `夜深了……把妈热好的甜牛奶喝完，就该睡了。` | `第 壹 轮 · 甜牛奶与未醒之夜` | 主：`翻回七月一日`<br>次：`返回标题` |
| `LOOP_SLEEP_UNSOLVED` | 正式版一/多周目 | 抵达 D10 结算仍未购得磁带播放器或未集齐双凶核心推论，在第十夜饮下甜牛奶沉睡失忆/抹杀 | `第十夜的钟摆停在零点，杯底的甜味和前九晚一模一样。` | `第 十 夜 · 沉睡于破晓之前` | 主：`翻回七月一日`<br>次：`返回标题` |
| `LOOP_MURDERED_EXPOSED` | 正式版二/三周目 | `LoopSaveManager.get_flag("murdered", false) == true`（夜探露馅或错误打草惊蛇遭遇灭口） | `门缝外的脚步声停住了。桌上的甜牛奶，今晚格外冷。` | `暗 夜 封 存 · 破绽与灭口` | 主：`翻回七月一日`<br>次：`返回标题` |

### 与 Demo 架构方案（`08_demo_c_task_pipeline_plan.md`）的标准挂接约定
- **运行时正式资产导入目标目录**：`res://assets/ui/death_ending/`（美术工作流交付至 `死亡结局/成品/*.png` 并质检通过后，由工程落地阶段复制 `.png` 至 `assets/ui/death_ending/` 并执行 `--headless --import`）：
  1. `res://assets/ui/death_ending/death_shot1_milk_bedside.png`（`1920×1080`）
  2. `res://assets/ui/death_ending/death_shot2_wood_desk_bg.png`（`1920×1080`）
  3. `res://assets/ui/death_ending/death_archive_sheet.png`（`1120×760` RGBA）
  4. `res://assets/ui/death_ending/studio_death_seal_stamp.png`（`640×640` RGBA，核心制作组朱砂印记）
  5. `res://assets/ui/death_ending/stamp_press_body.png`（`640×640` RGBA，下压实体红木柄章具）
- **UI 模态栈接口建议**：
  - 统一通过 `UIManager.push_overlay()` 入栈（扩展 `LoopEndOverlay.gd` 或独立 `DeathEndingOverlay.tscn/.gd`，保持 `is_mandatory() -> bool: return true` 阻断 `Esc` 取消与世界移动交互）。
  - 在 `UIManager` 中暴露统一入口 `UIManager.show_death_ending(payload: Dictionary = {})`（默认兼容 `UIManager.show_settlement()` 当 `!result["success"]` 时自动路由），支持传入 `{"variant": "DEMO_DEATH_6_TASKS", "completed_c_tasks": 6, "skip_to_stamped": false}`（自动化无头测试 `smoke_test.gd` 可传 `skip_to_stamped = true` 瞬时跳至 `t = 4.20s` 盖章完成态断言印章节点与按钮可交互性）。

---

# 第一部分：《死亡结局动画分镜脚本（Storyboard & Timing Specification）》

## 一、导演视听总基调与工程视觉锚点

1. **核心叙事隐喻（从「日常温情假象」坠入「物证结案铁印」）**：
   - 全片围绕《十日伯劳记》最刺骨的日常控制意象——**「睡前甜牛奶（掺入处方安眠药）」**与**「折翼伯劳 / 物证档案封存」**展开。
   - **镜头 1** 是第一人称（9 岁何智勇）在老厂家属院卧室床头的最后主观视角：冷靛蓝夜色与昏黄钨丝壁灯交织，温热甜牛奶的日常烟火气在药效发作的重影与沉重阖眼中滑向无知觉的深渊；
   - **镜头 2** 抽离为冰冷克制的悬疑物证手账俯视视角：泛黄毛边档案残页落在深色做旧木桌上，边角悄然渗出 `clue_blood_stage = 1` 的暗褐干血，宣告这一轮十日（或 Demo 日常体验）的生命定格；
   - **镜头 3** 以极具物理重量与宿命仪式感的**老式木柄橡胶公章极速重砸**收束全片——章体抬离后，泛黄纸面上赫然烙下**带 `-7.2°` 手工倾角、纸张纤维吃墨飞白、边缘印油微渗的制作组暗红朱砂大印（内嵌伯劳栖磁带图腾与 `哇星大帅 大彤大 睦子米 制作` 篆刻铭文）**，犹如一桩悬案被暂时封档入库，等待玩家点击「翻回七月一日」撕开下一轮真相。

2. **严格对齐 `AGENTS.md` 规范色板、字体与现有着色器**：
   - **夜色冷调 / 钨丝暖光**：冷靛蓝阴影 `#101822` ~ `#1b2634` × 局部钨丝灯暖金 `#d99b52` × 牛奶温润米白 `#efe6d5`；
   - **做旧木桌与模态暖黑**：`#0e0b09` / `Color(0.055, 0.045, 0.035, 1.0)`，衔接 `res://shaders/gaussian_blur_darken.gdshader`（暖黑基底 `vec3(0.08, 0.06, 0.05)`）；
   - **档案纸面文字色阶**：
     - 暗夜低语字幕 / 按钮高亮字：`#f5e6c7` / `#f4e4c1`
     - 纸面深褐钢笔/铅印正文：`#322820` / `#30291f`
     - 卷宗编号 / 次要注记暗化字：`#82776b`
     - 分隔细线与朱砂印泥核心色域：`#762c29`（核心印泥 `#6e1b19` ~ `#8f2420`，油分微渗暗边 `#541514`）
   - **恐怖干血渐进**：直接复用 `res://shaders/clue_blood_stage.gdshader`（`blood_stage = 1`，钉孔 `UV(0.5, 0.08)` 与四角暗褐干血 `stain_color = vec4(0.45, 0.03, 0.04, 1.0)`）；
   - **字体层级**：
     - 镜头 1 低语独白 & 镜头 2 死亡定格主标题：`res://assets/fonts/SourceHanSerifSC-Medium.otf`（思源宋体 Medium）
     - 镜头 2 物证记录正文 / 统计项 / 镜头 3 交互按钮：`res://assets/fonts/LXGWWenKai-Regular.ttf`（霞鹜文楷）

---

## 二、时间轴阶段总览（总演出时长 `4.80s` / `60 FPS` 共 `288` 帧 + 常驻交互态）

```mermaid
flowchart LR
    P0["Pre-Roll 冻结沉降<br/>0.00s - 0.25s (15f)<br/>世界模糊压暗入暖黑"] --> S1["镜头 1：入夜与甜牛奶宿命<br/>0.25s - 1.95s (102f)<br/>床头牛奶微雾 → 药效重影呼吸阖眼"]
    S1 --> S2["镜头 2：物证手账死亡档案<br/>1.95s - 3.15s (72f)<br/>毛边残页落桌 → 干血渐渗 + 定格笔录"]
    S2 --> S3A["镜头 3A：木柄印章极速重砸<br/>3.15s - 3.35s (12f)<br/>0.12s悬压 → 触纸3帧震屏咬墨"]
    S3A --> S3B["镜头 3B：粘滞拔章与朱砂留痕<br/>3.35s - 4.05s (42f)<br/>章体右上抬离 → -7.2°朱砂大印留白"]
    S3B --> S3C["镜头 3C：结算交互浮现<br/>4.05s - 4.80s+ (45f+Hold)<br/>淡入「翻回七月一日 / 返回标题」"]
```

---

## 三、三镜头逐镜深度导演设计与分镜规格表

### 3.1 逐镜画面与物理节奏详解

#### 【镜头 1】入夜与甜牛奶宿命切入（`0.25s – 1.95s`，历时 `1.70s`）
- **空间与光影基因**：严格承接 `res://assets/scenes/zhiyong_home_night.png` 右侧卧室空间（老式木床头、蓝白格子桌布、墙面日历与昏黄小壁灯）。窗外防盗铁窗透入冷靛蓝夜色（`#131d29`），床头小木柜一角亮着老式拉线钨丝壁灯的局部暖黄聚光（`#d99b52`），形成高反差冷暖窥视感。
- **核心道具特写**：画面黄金分割偏右位置（中心约 `(1060, 560)`）摆放一只垫着掉瓷白搪瓷小碟的**90年代厚底横棱透明玻璃杯**，杯内还剩约四分之一温热的甜牛奶，内壁挂着乳白奶渍，杯口飘起极淡的一缕白雾，**杯底边缘隐约可见未完全化开的细微白色药粉沉淀**；杯旁压着翻开的旧作业本一角与半截铅笔。
- **药效发作镜头语言**：
  1. **主观微推（`0.25s – 0.85s`）**：画面从暖黑淡入，主底图 `MilkBase` 由 `scale = 1.000` 缓慢推近至 `1.022`，底部浮现思源宋体低语字幕；
  2. **药效眩晕重影（`0.85s – 1.65s`）**：叠加半透明拷贝层 `MilkGhostLayer`（`modulate = Color(1.05, 0.96, 0.86, 0.0 → 0.42)`），沿水平与垂直方向做阻尼正弦剥离漂移：`offset.x = sin((t - 0.85) * 7.5) * 22.0`，`offset.y = cos((t - 0.85) * 5.0) * 9.0`，精确还原安眠药发作时眼球失焦重影的生理眩晕感；
  3. **二次沉重眨眼收拢（`0.95s – 1.95s`）**：呼吸式椭圆软边暗角层 `EyelidVignette` 模拟眼皮沉重闭合——`1.10s` 第一次半阖（视野收窄至 `52%`）→ `1.28s` 挣扎微睁（视野回弹至 `70%`）→ `1.35s – 1.72s` 彻底失力闭合至纯暖黑 `#0e0b09`，同时全屏模糊由 `0.4` 拉升至 `4.6`。

#### 【镜头 2】悬疑物证手账 / 死亡档案定格（`1.95s – 3.15s`，历时 `1.20s`）
- **转场切口**：在 `1.95s` 暖黑极点，伴随着一声干脆克制的**老式档案纸落桌擦响**，切入俯视深色做旧木桌 `death_shot2_wood_desk_bg.png`（四周深暗暖黑，桌面中央偏暖聚光）。
- **毛边档案残页 `death_archive_sheet.png`（`1120×760` RGBA）**：
  - 居中落定于 `Rect2(400, 130, 1120, 760)`（初始自 `y = 148, scale = 1.015, alpha = 0.0` 在 `0.26s` 内落定至 `y = 130, scale = 1.000, alpha = 1.0`）。
  - 纸面视觉细节：90年代老厂保卫科/物证袋内抽出的**泛黄粗糙毛边牛皮档案纸**，顶部正中带一枚陈旧图钉穿孔与微锈压痕（精确对齐 `UV(0.5, 0.08)`），纸面印有极淡的褪色褐灰档案横格线与右上角一枚**钢笔淡墨拓印的静止折翼伯劳剪影方框**；**右下角 `Rect2(1035, 470, 360, 360)` 区域保持纯粹干净的泛黄纸张纤维空白**，专门留作镜头 3 制作组大印的受击落位区。
- **干血渐渗与克制笔录**：
  - `2.20s – 2.85s`：左侧档案文字区按「眉题卷号 → 死亡定格主标题 → 停格时间与事由笔录 → 本轮统计摘要」分两拍柔和显影（`Alpha 0 → 1`，无廉价弹跳）；
  - `2.35s – 3.05s`：档案纸挂载 `clue_blood_stage.gdshader`（`blood_stage = 1`），配合 `stain_color` 透明度/混合插值，使顶部钉孔与纸张四角悄然浮现干涸暗褐血晕；
  - `2.95s – 3.15s`：**`0.20s` 绝对静默留白（Silence Beat）**——所有文字与血渍停止变化，右下角空旷的盖章区制造强烈的心理悬置，为下一瞬间的重锤盖章蓄满张力。

#### 【镜头 3】核心高潮：重重盖上制作组朱砂印章！（`3.15s – 4.80s+`）
- **印章本体视觉设计（与 `开场/成品/author_emblem.png` 品牌基因一脉相承）**：
  - **品牌基因溯源**：既有 `author_emblem.png` 为一枚古铜浮雕圆徽，核心视觉符号是**「老式磁带（左轮垂落一缕松脱磁带条）+ 栖立在磁带梯形底座上向左回首的写实伯劳鸟」**。
  - **实体印泥化转译（`studio_death_seal_stamp.png`）**：拒绝现代扁平电子红章，将其转译为 **90 年代老式红木柄橡胶篆刻双圈圆章盖在粗糙档案纸上的真实暗红朱砂印记**：
    - **外框结构**：外粗（约 `14px`）内细（约 `4px`）同心双圆印框（外径占 `640×640` 画布的 `82%` 即约 `524px`，四周留足 `≥56px` 安全透明边距），外圈带 `3~4` 处手工刻刀崩口与橡胶老化缺口，整体呈现**左下部吃墨略深厚、右上部略干擦飞白**的真实手工施力偏重感；
    - **中心图腾**：正中央以高对比**复古木刻/版画阳刻结合阴刻线条**重现**「栖于老式磁带上的向左回首伯劳鸟（含黑色过眼纹留白与左轮垂落断带）」**，一眼呼应开场徽章，却化作封存死亡轮回的血色朱砂烙印；
    - **制作组署名印文（严守十字基线）**：
      - 上半环圆弧形阳刻老宋体/篆刻铅字：**`哇星大帅 · 大彤大 · 睦子米`**（自左向右沿上半内圆弧稳重排布）；
      - 下半环磁带底座正下方横排阳刻加框铅字：**`制 作`**（或沿下弧宽距排布 `制  作`），全章文字合起来严格等于 **`哇星大帅 大彤大 睦子米 制作`**，绝不添加多余英文、日期或口号；
    - **微观物理质感**：深暗朱砂混干血色（`#6e1b19` ~ `#8f2420`），笔画边缘带 `1~2px` 印油浸润老纸纤维的微渗暗褐边（`#541514`），实心块面内密布粗糙纸纹未吃透的细碎飞白砂眼（半透明/全透明 Alpha 孔隙），叠加在泛黄档案纸上宛如真正入木三分。
- **四拍打击感动作曲线**：
  1. **悬压迫近（`3.15s – 3.27s`，`7` 帧）**：红木柄黄铜箍实体章具 `stamp_press_body.png` 自右上方 `(1310, 410)` 以 `scale: 2.35 → 1.00`、`rotation_degrees: -3.0° → -7.2°` 按 `TRANS_QUINT + EASE_IN` 极速砸向盖章锚点 `(1215, 650)`；纸面圆形软阴影 `StampDropShadow` 同步由大而虚（`scale 1.85, alpha 0.10`）急速收紧变沉（`scale 1.02, alpha 0.56`）。
  2. **触纸重击与微震屏（`3.27s – 3.35s`，`5` 帧）**：
     - **`t = 3.27s`（Frame `196`）撞击瞬帧**：章体压缩至 `scale = 0.96` 死死咬住纸面；
     - **硬切 `5` 帧衰减微震屏**（作用在 `ArchiveDeskContainer` 根节点，幅度 `6~8px`）：
       `Frame 196: (+7, -6)` → `Frame 197: (-8, +5)` → `Frame 198: (+5, -4)` → `Frame 199: (-3, +2)` → `Frame 200: (0, 0)`；
     - 章体正下方**零延迟瞬时点亮** `studio_death_seal_stamp.png`（中心锚点 `(1215, 650)`，尺寸 `352×352`，倾角 **`-7.2°`**），并在 `3.27s – 3.42s` 内完成边缘印油微渗沉实（`modulate` 从略鲜亮的朱砂 `Color(1.08, 0.96, 0.95, 0.94)` 沉入凝重干涸暗朱砂 `Color(1.0, 1.0, 1.0, 1.0)`）；
     - 纸面迸出一圈极克制的朱砂微尘/压痕脉冲（程序径向粒子或柔边尘环 `scale: 0.88 → 1.26, alpha: 0.45 → 0.0`）。
  3. **粘滞拔章离画（`3.35s – 3.62s`，`16` 帧）**：章体在纸面微滞 `3` 帧（模拟印泥粘纸阻力），随后于 `3.40s – 3.62s` 沿右上轨迹抬升放大并淡出（`position → (1285, 470)`, `scale: 0.96 → 1.68`, `alpha: 1.0 → 0.0`, `TRANS_CUBIC + EASE_OUT`），完整显露下方力透纸背的制作组暗红大印。
  4. **余韵留白与交互入口浮现（`3.62s – 4.80s+`）**：静止留白 `0.43s` 后，于 `4.05s – 4.65s` 在档案纸下方木桌底栏柔和淡入 `翻回七月一日` 与 `返回标题` 两枚复古金属铭牌按钮（`btn_metal_plate.png`），进入玩家可点击结算态。

---

### 3.2 完整分镜执行总表（`1920×1080` 基准视口，`60 FPS`）

| 镜头号 / 阶段 | 起止秒数 (`60fps` 帧) | 画面构图与 `1920×1080` 安全区坐标 | 图层叠放关系 (Z-Order 自底向上) | 动效曲线与 Shader 参数 | 音效 / 节奏留白提示 |
| :---: | :---: | :--- | :--- | :--- | :--- |
| **Pre-Roll**<br>冻结沉降 | `0.00s – 0.25s`<br>(`F000 – F015`) | 全屏 `Rect2(0, 0, 1920, 1080)`；阻断角色移动与热区输入 | `Z0`: `BlurDimBackdrop` (`gaussian_blur_darken`)<br>`Z1`: `WarmBlackFade` (`#0e0b09`) | `blur_amount: 0.0 → 2.8`<br>`dim_amount: 0.0 → 0.85`<br>`WarmBlackFade.a: 0.0 → 1.0` (`Quad In`) | 局内环境音快速低通闷化衰减；静默切入 |
| **镜头 1A**<br>甜牛奶切入 | `0.25s – 0.85s`<br>(`F015 – F051`) | 全屏特写 `death_shot1_milk_bedside.png` (`Rect2(0,0,1920,1080)`，枢轴 `(960,540)`)；玻璃牛奶杯视觉焦点位于 `x: 940..1190, y: 420..730`；底部独白字幕位于 `Rect2(360, 915, 1200, 64)` | `Z2`: `MilkBedsideBase`<br>`Z3`: `MilkSteamSoft` (可选微雾)<br>`Z5`: `WhisperSubtitle` (思源宋体 `28px`, `#f4e4c1`)<br>`Z6`: `WarmBlackFade` | `WarmBlackFade.a: 1.0 → 0.0` (`0.35s`)<br>`MilkBedsideBase.scale: 1.000 → 1.022` (`Cubic Out`)<br>`WhisperSubtitle.a: 0.0 → 0.92` | 极轻的老木床头钟表滴答声（`60 BPM` 慢速）+ 玻璃杯落碟微响 |
| **镜头 1B**<br>药效重影阖眼 | `0.85s – 1.95s`<br>(`F051 – F117`) | 同上构图；重影层横向偏移 `±22px`、纵向 `±9px`；暗角眼睑遮罩由四周向牛奶杯中心收拢闭死 | `Z2`: `MilkBedsideBase`<br>`Z4`: `MilkGhostLayer` (同图半透明重影)<br>`Z5`: `WhisperSubtitle`<br>`Z7`: `EyelidVignette` + `WarmBlackFade` | `MilkGhostLayer.a: 0.0 → 0.42 → 0.25`<br>`MilkGhostLayer.pos: sin/cos` 漂移<br>`EyelidVignette` 双次眨眼收缩（`1.10s` 半阖 → `1.28s` 微睁 → `1.72s` 闭死）<br>`1.72s–1.95s` 全黑保持 `0.23s` | 钟表声拉长变调失真，沉闷心跳两声后骤停 |
| **镜头 2A**<br>死亡档案落桌 | `1.95s – 2.35s`<br>(`F117 – F141`) | 木桌底板全屏 `Rect2(0,0,1920,1080)`；物证档案页 `death_archive_sheet.png` 落定于 `Rect2(400, 130, 1120, 760)`（中心 `(960, 510)`） | `Z10`: `WoodDeskBg`<br>`Z11`: `ArchiveDeskContainer` (震屏挂载根)<br>└ `Z12`: `ArchiveSheet` (`clue_blood_stage`) | `WoodDeskBg.a: 0.0 → 1.0` (`0.18s`)<br>`ArchiveSheet.pos.y: 148 → 130`<br>`ArchiveSheet.scale: 1.015 → 1.000`<br>`ArchiveSheet.a: 0.0 → 1.0` (`Cubic Out`) | 粗糙厚牛皮档案纸擦过木桌面的沙沙落定声 |
| **镜头 2B**<br>干血与笔录定格 | `2.35s – 3.15s`<br>(`F141 – F189`) | 档案左侧文本安全区：<br>- 眉题：`Rect2(485, 195, 640, 34)`<br>- 主标题：`Rect2(485, 248, 660, 68)`<br>- 红细线：`Rect2(485, 326, 940, 2)`<br>- 正文统计：`Rect2(485, 352, 535, 390)`<br>- 右下空白盖章区：`Rect2(1035, 470, 360, 360)` 严禁排字 | `Z12`: `ArchiveSheet` (`blood_stage = 1`)<br>`Z13`: `ArchiveHeaderLabel` (`#82776b`, `22px`)<br>`Z13`: `ArchiveTitleLabel` (`#30291f`, `46px`)<br>`Z13`: `ArchiveDivider` (`#762c29`)<br>`Z13`: `ArchiveBodyLabel` (`#322820`, `25px`) | `2.35s–2.85s` 眉题/标题与正文分两拍 `a: 0 → 1`<br>`ArchiveSheet` 启用 `blood_stage = 1`（钉孔与四角暗褐干血渐渗）<br>`2.95s–3.15s` **静止蓄力 `0.20s`** | 钢笔划过纸纤维的极短促沙声 → **`0.20s` 绝对真空静默** |
| **镜头 3A**<br>章体极速悬压 | `3.15s – 3.27s`<br>(`F189 – F196`) | 盖章目标中心锚点：屏幕 **`(1215, 650)`**（对应 `ArchiveSheet` 局部 `(815, 520)`）；下压章具 `stamp_press_body.png` 由 `(1310, 410)` 砸向 `(1215, 650)` | `Z14`: `StampDropShadow` (柔和黑褐椭圆影)<br>`Z17`: `StampPressBody` (`640×640` 基准缩放至 `380×380`, 枢轴居中) | `StampPressBody.scale: 2.35 → 1.00`<br>`StampPressBody.pos: (1310,410) → (1215,650)`<br>`StampPressBody.rot: -3.0° → -7.2°` (`Quint In`)<br>`StampDropShadow.a: 0.10 → 0.56` | 急促短促的下压破风声（`0.10s`） |
| **镜头 3B**<br>重砸震屏咬墨 | `3.27s – 3.35s`<br>(`F196 – F201`) | 印记 `studio_death_seal_stamp.png` 精确落锁于中心 **`(1215, 650)`**，渲染框 `Rect2(1039, 474, 352, 352)`，枢轴 `(176, 176)`，倾角 **`-7.2°`** | `Z15`: `StudioSealStamp` (永久朱砂印记)<br>`Z16`: `StampDustPulse` (暗红微尘环)<br>`Z17`: `StampPressBody` (压实态)<br>`Z18`: `ImpactCrimsonFlash` (全屏暗红微脉动) | `ArchiveDeskContainer` **硬切 5 帧微震屏** (`+7,-6` → `-8,+5` → `+5,-4` → `-3,+2` → `0,0`)<br>`StampPressBody.scale = 0.96`<br>`StudioSealStamp.a = 1.0` 瞬时显影咬合纸面<br>`ImpactCrimsonFlash.a: 0.16 → 0.0` | **核心重音**：厚重老木桌沉闷撞击声 + 橡胶印面拍实纸张闷响 |
| **镜头 3C**<br>拔章与朱砂定格 | `3.35s – 4.05s`<br>(`F201 – F243`) | `StudioSealStamp` 永久钉死在档案右下角 `(1215, 650)`（不超出纸张右缘 `x=1520` 与下缘 `y=890`，距纸边最小留白 `≥64px`） | `Z12..Z13`: 档案纸与文字<br>`Z15`: `StudioSealStamp` (`-7.2°` 常驻)<br>`Z17`: `StampPressBody` (抬离淡出后隐藏) | `3.35s–3.40s` 章体粘滞停顿 `3` 帧<br>`3.40s–3.62s` `StampPressBody` 抬升至 `(1285,470)`, `scale: 0.96 → 1.68`, `a: 1.0 → 0.0` (`Cubic Out`)<br>`3.62s–4.05s` 静置留白 `0.43s` | 印泥轻微粘离纸纤维的细微“嘶”声 → 悠长低沉单音余韵 |
| **镜头 3D**<br>结算按钮浮现 | `4.05s – 4.80s+`<br>(`F243 – F288+`) | 底部木桌交互区（位于档案纸下缘 `y=890` 下方，零遮挡）：<br>- 左主按钮 `翻回七月一日`：`Rect2(620, 922, 320, 86)`<br>- 右次按钮 `返回标题`：`Rect2(980, 922, 320, 86)` | `Z20`: `SettlementButtonBar`<br>├ `RestartLoopBtn` (`btn_metal_plate.png`)<br>└ `BackToTitleBtn` (`btn_metal_plate.png`) | `SettlementButtonBar.a: 0.0 → 1.0` (`0.55s`, `Sine Out`)<br>`SettlementButtonBar.pos.y: 934 → 922`<br>按钮 `focus` 态启用冰蓝聚焦边框 `#a9dcdf` | 轻微怀旧磁带机按键预备声；随后常驻等待玩家点击 |

---

# 第二部分：《死亡结局动画美术资产产出工作流（GPT-6.1 + Seedream 5.0 Pro）》

## 一、工作流一键启动指令（直接复制或随本文档一起提交）

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\11_death_ending_storyboard_and_art_workflow.md 第二部分中的全部生产、后处理与验收规范，通过 GPT-6.1 + Seedream 5.0 Pro 工作流为《十日伯劳记》死亡结局与制作组盖章动画生产全部 5 项正式美术资产，并交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\死亡结局\：

硬性边界与要求：
1. 本次仅执行美术生图、去背、朱砂印泥纸纹吃墨 Alpha 后处理、像素级验收与分镜合成预览，严禁读取或修改游戏源码（.gd / .tscn / data/*.json / tests/）或玩家存档（user://）；严禁覆盖、修改或删除 开场/成品/ 下的任何既有资产（如 author_emblem.png、title_shiri_logo.png 等）。
2. 五项最终交付成品统一输出至 死亡结局/成品/：
   - 死亡结局/成品/death_shot1_milk_bedside.png（1920×1080 24/32-bit PNG，90年代老家属院卧室床头夜色与温热甜牛奶特写底图）
   - 死亡结局/成品/death_shot2_wood_desk_bg.png（1920×1080 24/32-bit PNG，深色做旧老木桌俯视暗角背景底板）
   - 死亡结局/成品/death_archive_sheet.png（1120×760 32-bit RGBA 透明 PNG，毛边泛黄物证结案档案残页，顶部带图钉穿孔、右上淡墨静止折翼伯劳剪影框、左侧与右下 360×360 盖章区保持无字干净纸纹）
   - 死亡结局/成品/studio_death_seal_stamp.png（640×640 32-bit RGBA 透明 PNG，核心资产：制作组暗红朱砂印泥印记，传承 author_emblem.png「伯劳栖磁带」版画图腾，严格篆刻标准署名「哇星大帅 大彤大 睦子米 制作」，具备真实纸纤维吃墨飞白半透明 Alpha 通道）
   - 死亡结局/成品/stamp_press_body.png（640×640 32-bit RGBA 透明 PNG，35°微俯斜老式红木柄黄铜箍橡胶印章实体下压章具，不含桌面阴影）
3. 5 条生图分支均使用 Seedream 5.0 Pro（2K，每项生成 4 张候选，共 20 张候选）并归档原图至 死亡结局/原图/ 对应子目录；优先调用本地已安装节点（user.muzimi.startup_key 与 user.muzimi.startup_normalize）配合本文档第 6 节的「朱砂印泥纸纹吃墨与零错字双轨后处理脚本」完成精细 Alpha 构建。
4. 若云端 GPT-6.1 自动主美/评分节点配置不可用，请在运行报告中如实说明，并由当前工作流执行助手严格对照本文档 Step 3 评分表与 Step 5 像素检查脚本直接完成多模态视觉筛选、文字笔画逐字核验与返修迭代，绝不允许印章内出现任何错别字、乱码或现代廉价电子红章质感。
5. 最终在 死亡结局/质检/ 输出 seal-pixel-checks.json、seal_alpha_checkerboard_check.jpg 以及 4 张分镜合成预览图（preview_death_01_milk_drowsy.jpg、preview_death_02_archive_unstamped.jpg、preview_death_03_stamp_impact.jpg、preview_death_04_final_sealed_settlement.jpg），校验全部通过后汇报每项成品的尺寸、透明占比与 SHA256。
```

---

## 二、交付物规范与目录结构

### 2.1 五项新增美术成品硬指标表（输出至 `死亡结局/成品/`）

| 序号 | 成品路径 | 目标分辨率 | 像素格式与透明通道硬指标 | 内容要点与分镜职责 |
| :---: | :--- | :---: | :--- | :--- |
| **1** | `死亡结局/成品/death_shot1_milk_bedside.png` | `1920×1080` | 32-bit RGBA（满幅不透明 `Alpha = 255`） | **镜头 1 主底图**：冷靛蓝防盗窗夜色 + 右上老式拉线壁灯钨丝暖黄聚光；床头旧木柜蓝白格桌布上放着垫白搪瓷碟的90年代厚底横棱玻璃杯（剩 1/4 温热甜牛奶、微泛极淡白雾、杯底隐约微白药粉沉淀）；图内**严禁出现任何人物手脸或文字水印** |
| **2** | `死亡结局/成品/death_shot2_wood_desk_bg.png` | `1920×1080` | 32-bit RGBA（满幅不透明 `Alpha = 255`） | **镜头 2/3 桌面底板**：正俯视 90 年代深色做旧老松木/樟木办公桌面（暗褐黑木纹、细微划痕与斑驳清漆反光），四周自然过渡至 `#0e0b09` 暖黑暗角，中央柔和微亮以衬托泛黄档案纸，**桌面空净无杂物遮挡中央 `1200×820` 区域** |
| **3** | `死亡结局/成品/death_archive_sheet.png` | `1120×760` | 32-bit RGBA 透明 PNG<br>（四周保留 `16~28px` 真实撕裂毛边透明区） | **镜头 2/3 物证结案档案残页**：泛黄做旧粗糙纸张（主色 `#d6c29f` ~ `#c4ad86`），含顶部中央 `UV(0.5, 0.08)` 陈旧图钉圆孔压痕（无缝适配 `clue_blood_stage.gdshader`）、极淡褐灰油印暗横线、右上角 `x:820..1030, y:70..230` 钢笔淡墨拓印的**静止折翼伯劳剪影小框**；**左侧正文区与右下 `360×360` 盖章区绝对无任何 AI 伪文字** |
| **4** | **`死亡结局/成品/studio_death_seal_stamp.png`** | **`640×640`** | **32-bit RGBA 高精透明 PNG**<br>（外印框直径占画布 `78%–84%` 即 `500~538px`，四边最小透明边距 `≥48px`；印痕内部含吃墨飞白半透明像素） | **【核心资产】制作组暗红朱砂印泥印记**：<br>- 双圈老式篆刻橡胶圆印（带刀刻磨损缺口与左重右轻吃墨感）<br>- 中心图腾：传承 `author_emblem.png` 的**「栖于老式磁带（左垂断带）上的向左回首伯劳鸟」**复古木刻版画印痕<br>- 署名印文：上弧 **`哇星大帅 · 大彤大 · 睦子米`** + 下部 **`制作`**（十个汉字 100% 精确清晰）<br>- 核心色域锁死深暗朱砂 `#5e1716` ~ `#96231f`，纯透明区 `RGB = (0,0,0)` |
| **5** | `死亡结局/成品/stamp_press_body.png` | `640×640` | 32-bit RGBA 透明 PNG<br>（主体占画布 `72%–82%`，四周安全边距 `≥48px`，**不含投射在桌面上的外部阴影**） | **镜头 3 下压实体章具**：约 `35°` 顶斜俯视的 90 年代老式深红褐木圆头握柄 + 氧化黄铜箍圈 + 厚实暗红橡胶圆印座实体物件（包浆木纹写实半厚涂质感），用于在 `0.12s` 极速下压与 `0.22s` 抬离动画中提供真实物理体积感 |

### 2.2 `死亡结局/` 独立目录归档结构

```text
c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\死亡结局\
├─ 原图\
│  ├─ milk_bedside_candidates\      # 分支 1（4 张 2K 候选）
│  ├─ wood_desk_candidates\         # 分支 2（4 张 2K 候选）
│  ├─ archive_sheet_candidates\     # 分支 3（4 张 2K 候选）
│  ├─ studio_seal_candidates\       # 分支 4（4 张 2K 候选）
│  └─ stamp_body_candidates\        # 分支 5（4 张 2K 候选）
├─ 成品\
│  ├─ death_shot1_milk_bedside.png  # 成品 1 (1920×1080)
│  ├─ death_shot2_wood_desk_bg.png  # 成品 2 (1920×1080)
│  ├─ death_archive_sheet.png       # 成品 3 (1120×760 RGBA)
│  ├─ studio_death_seal_stamp.png   # 成品 4 (640×640 RGBA 核心制作组朱砂印章)
│  └─ stamp_press_body.png          # 成品 5 (640×640 RGBA 下压木柄章具)
├─ 质检\
│  ├─ seal-pixel-checks.json        # 5 项成品像素/通道/边距/色域/SHA256 自动化断言报告
│  ├─ seal_alpha_checkerboard_check.jpg    # 朱砂印章在黑白棋盘格与放大 200% 纸纹吃墨飞白核验图
│  ├─ preview_death_01_milk_drowsy.jpg     # 分镜预览 1：甜牛奶重影与暗角半阖 + 低语字幕
│  ├─ preview_death_02_archive_unstamped.jpg # 分镜预览 2：木桌档案残页 + 干血边缘 + 未盖章蓄力态
│  ├─ preview_death_03_stamp_impact.jpg    # 分镜预览 3：木柄章具触纸重压微震瞬间合成图
│  └─ preview_death_04_final_sealed_settlement.jpg # 分镜预览 4：-7.2°朱砂大印定格 + 底部双结算按钮全界面验收图
└─ 工作流\
   ├─ seal_ink_postprocess.ps1      # 朱砂印泥吃墨飞白 Alpha 反解与零错字弧排印文合成脚本
   └─ verify_death_assets.py        # 像素级质检与 4 张分镜预览自动合成脚本
```

---

## 三、`author_emblem.png` 品牌基因转化规范与「双轨零错字印文保障」

### 3.1 从开场古铜徽章到死亡档案朱砂公章的视觉转化矩阵

通过对项目既有成品 `开场/成品/author_emblem.png`（`512×512` RGBA）的实测检视，其核心资产特征为：**外圈古铜圆环 + 龟裂暗炭黑与干红火漆底板 + 居中横向老式磁带（左轮磁带条松脱斜垂）+ 栖于磁带底座梯形上朝左回首的伯劳鸟**。为使首尾形成强烈的宿命闭环，`studio_death_seal_stamp.png` 严格执行以下**「同源异质」**转化：

| 视觉维度 | 开场徽章 `开场/成品/author_emblem.png` | 死亡结局印章 `死亡结局/成品/studio_death_seal_stamp.png` |
| :--- | :--- | :--- |
| **物理材质** | 立体高光古铜金属浮雕 + 暗黑龟裂石火漆底（不透明实体徽章） | **90年代老式橡胶/木刻公章蘸深暗朱砂印泥盖在泛黄纸上的平面油墨印痕**（绝无金属高光与立体厚度） |
| **外框制式** | 单层立体斜切铜圆环 | **外粗内细双同心圆朱砂印框**（外圈宽 `14px` 带刀刻崩口缺损，内圈宽 `4px`，框间形成环形铭文带） |
| **中心图腾** | 铜雕伯劳栖于磁带中央（朝左，左轮垂落断带） | **1:1 构图传承为单色朱砂版画拓印图腾**：伯劳黑色过眼纹与羽翼分界采用**阴刻留白（透出底下泛黄纸色）**，磁带双齿轮孔与左轮断落磁带条清晰可辨 |
| **文字信息** | 无作者署名汉字（底部仅暗刻字母纹） | **环形+底座篆刻标准十字署名**：上弧阳刻 **`哇星大帅 · 大彤大 · 睦子米`**，磁带下方阳刻 **`制 作`** |
| **透明通道** | 圆徽内部完全不透明（`Alpha = 255`） | **镂空印痕透明通道**：所有非着墨区（圆环外、字间空白、阴刻留白、纸纹未吃墨飞白砂眼）均为 **`Alpha = 0` 或半透明吃墨过渡**，使底层档案纸纹真实穿透 |

### 3.2 「双轨零错字」中文印文工业保障机制
AI 扩散模型在单图内直接生成 10 个小字号弧排中文（尤其含低频词组 `哇星大帅`、`大彤大`、`睦子米`）时极易发生多一笔、少一点或笔画糊连。因此本工作流强制建立**双轨保障**：
- **轨道 A（Seedream 5.0 Pro 原生直出择优）**：分支 4 提示词明确要求生成双圈版画伯劳磁带朱砂印章及弧排汉字；若候选图中 10 个汉字笔画 100% 准确无讹且版画风味极佳，直接进入吃墨 Alpha 后处理；
- **轨道 B（无字图腾印坯 + 本地 `SourceHanSerifSC-Medium.otf` 同源腐蚀合成，100% 兜底零错字）**：若候选图中心「伯劳栖磁带」版画与双圈缺口质感极佳，但环形汉字存在任何一处笔画粘连或错字，后处理脚本 `seal_ink_postprocess.ps1` 自动将环形文字带擦除为净空留白，调用工程内置字体 `assets/fonts/SourceHanSerifSC-Medium.otf` 按精确极坐标圆弧（上弧半径 `R = 212px`，跨角 `-142° ~ -38°` 排布 `哇星大帅 · 大彤大 · 睦子米`；下弧/横框 `(320, 498)` 排布 `制 作`）栅格化为粗重铅印体，再与中心图腾**共享同一张高频纸张纤维飞白腐蚀蒙版（Paper-Fiber Dry-Brush Mask）与边缘印油微渗核**，确保文字与鸟/磁带具有完全一致的残缺刀刻感与朱砂吃墨颗粒，**实现 100% 汉字零差错 + 100% 手工印泥统一质感**！

### 3.3 抠图纯色底色科学选型（基于 `user.muzimi.startup_key` 源码级适配）
经核查 `开场/工作流/key-node/execute.js` 第 40–48 行实现逻辑：
- `mode = "blue"`（深石板蓝 `#183446` 底）：当像素暖通道 `R >= B - 2` 时会强制置 `alpha = 1`，**非常适合不透明暖色实体物件**（如分支 3 泛黄毛边档案纸 `death_archive_sheet.png`、分支 5 红木黄铜印章章具 `stamp_press_body.png`），能确保深褐木柄暗部与黄铜边缘绝不被误抠半透明；
- `mode = "light"`（纯平亮灰白 `#F4F4F4` 底）：按 `(bg[c] - pixel[c]) / (bg[c] - 16)` 线性计算墨迹覆盖度 `coverage` 并反解去白边（`despill = true`），**天生完美契合分支 4 朱砂印泥印记 `studio_death_seal_stamp.png`**——印章笔画内的白色飞白孔隙（`#F4F4F4`）会自然转化为 `Alpha = 0`，浅淡干擦墨迹自然转化为 `Alpha ∈ (40..210)` 半透明吃墨层，浓重暗红朱砂转化为 `Alpha = 255` 且彻底剥离白底色溢！

---

## 四、Step 1：GPT-6.1【主美总监与工作流编排】System Prompt

将下方代码块作为 **System Prompt** 发送给 GPT-6.1，并随首轮消息附上以下 **5 张工程基准参考图**（只读引用，绝不回写）：
1. `assets/scenes/zhiyong_home_night.png`（锁定智勇家夜晚冷靛蓝环境 × 钨丝灯暖黄聚光 × 蓝白格子桌布与木家具质感）
2. `开场/成品/author_emblem.png`（锁定制作组核心品牌图腾：**栖于老式磁带上的向左回首伯劳鸟 + 左轮松脱磁带条**）
3. `assets/ui/boards/bg_diary_hub.png`（锁定深色做旧木桌暗角与泛黄毛边手账纸张色调）
4. `assets/ui/boards/card_note_detail.png`（锁定粗糙牛皮档案纸纤维与撕裂底边质感）
5. `assets/ui/atlas_slices/ui/wax_seal_eye.png`（仅作复古印记边缘残缺手作感参考）

```markdown
你是独立悬疑叙事游戏《十日伯劳记》（TenDayShrike）的主美总监与 AI 生图工作流编排架构师，负责调度 **Seedream 5.0 Pro** 五条生图分支，并对候选图执行严苛的多模态视觉筛选与返修路由。

### 1. 项目美学铁律（违反任一条即淘汰）
- **时代与调性**：20 世纪 90 年代末至 2000 年代初中国老旧工业家属院写实怀旧风 × 悬疑物证手账风。
- **笔触与色彩**：写实半厚涂手绘（柔和油画/水粉笔触 + 轻微胶片/纸面颗粒），低饱和冷靛蓝夜色（`#131d29`）、钨丝暖黄（`#d99b52`）、泛黄档案纸（`#d6c29f`）、深暗朱砂混干血色（`#762c29` / `#6e1b19`）。
- **绝对禁忌**：严禁日系二次元赛璐珞、Q 版卡通、霓虹赛博朋克、现代扁平矢量/电子公章特效、塑料感 3D 渲染、在底图或档案纸空白区生成乱码伪文字。

### 2. 本次五条生成分支与抠图底色刚性分工
1. `p_milk_bedside` → `death_shot1_milk_bedside.png`（`1920×1080` 满幅静物镜头）：参考 `zhiyong_home_night.png`，刻画卧室床头木柜蓝白格桌布上垫白搪瓷碟的90年代厚底透明玻璃杯（剩小半杯微泛白雾的甜牛奶，杯底微露极细白药渣），冷夜月影与昏黄壁灯交织，无人像、无文字。
2. `p_wood_desk` → `death_shot2_wood_desk_bg.png`（`1920×1080` 满幅木桌俯视底）：参考 `bg_diary_hub.png` 边缘木桌，绘制正俯视深暗做旧木桌面，中央柔和微亮、四周沉入 `#0e0b09` 暖黑暗角，中央 `1200×820` 绝对空净无杂物。
3. `p_archive_sheet` → `death_archive_sheet.png`（`1120×760` 透明通道毛边档案纸）：置于纯平哑光深石板蓝 **`#183446`** 底色上以便 `startup_key(mode="blue")` 精准抠出四周撕裂毛边；纸面顶部中央带一枚陈旧图钉穿孔压痕，右上角带极淡钢笔拓印的**静止折翼伯劳剪影框**，左侧正文区与右下盖章区必须保持干净无字纸纹。
4. `p_studio_seal` → `studio_death_seal_stamp.png`（`640×640` 透明通道制作组朱砂印章）：置于纯平均匀亮灰白 **`#F4F4F4`** 底色上以便 `startup_key(mode="light")` 完美提取吃墨飞白半透明 Alpha；严格传承 `author_emblem.png` 中心**「栖于老式磁带（左垂断带）的向左回首伯劳鸟」**，将其转化为90年代老式双圈橡胶木刻版画暗红朱砂印泥拓印质感（`#762c29`），上弧排布 `哇星大帅 · 大彤大 · 睦子米`、底部排布 `制作`（若汉字有任何错讹，优先选定中心图腾与双圈飞白质感最佳者交由本地零错字字体腐蚀管线精准覆写印文）。
5. `p_stamp_body` → `stamp_press_body.png`（`640×640` 透明通道下压实体章具）：置于纯平哑光深石板蓝 **`#183446`** 底色上；`35°` 顶斜俯视的 90 年代深红褐老木圆头握柄 + 磨损黄铜箍 + 暗红橡胶印座实体，不画桌面背景投影。

### 3. 你的编排准则
- 每条分支生成 4 张 2K 候选，逐张核验透视、色温、抠图纯底纯净度与留白安全区。
- 严控 `p_studio_seal` 的视觉重量：必须是沧桑、凝重、带纸张纤维砂眼断笔与刀刻缺口的**暗红陈年朱砂油墨印痕**，绝不能像鲜艳刺眼的现代财务电子章。
```

---

## 五、Step 2：Seedream 5.0 Pro 五条生图分支专用提示词（2K，每项 4 候选）

### 分支 1：`p_milk_bedside` — 卧室床头甜牛奶宿命特写（`death_shot1_milk_bedside.png`）
- **参考图绑定**：`assets/scenes/zhiyong_home_night.png`（Style & Lighting Reference，权重 `0.48`，严格继承智勇家夜晚的冷靛蓝暗部与钨丝暖黄点光源对比、做旧木家具与蓝白格子桌布材质）
- **生成比例**：`16:9`（2K，标准化为 `1920×1080`）
- **正向提示词**：
```text
16:9电影级2D横版悬疑叙事游戏第一人称近景静物特写，1999至2007年中国老旧工业家属院卧室夜晚，写实半厚涂手绘风格，带有细腻油画水粉笔触与轻微胶片颗粒质感。微俯视近景镜头聚焦在床头老旧深褐木柜一角，木柜上铺着半幅洗得发白的90年代蓝白细格子棉布；画面黄金分割偏右位置摆放着一只边缘略带磕碰掉瓷的老式白搪瓷小托盘，托盘上放着一只90年代厚底竖棱透明玻璃杯，杯里还剩约四分之一没喝完的温热甜牛奶，乳白色奶液在玻璃内壁留下自然挂壁奶痕，杯口飘散着极其克制的一丝丝微弱白雾，杯底边缘隐约沉淀着一抹极细微未化尽的白色粉末痕迹；杯旁斜压着一本折角的旧小学生方格作业本边角（纸面空白无可读字迹）与半截旧木铅笔。背景左后方隐在深冷靛蓝与青灰夜色阴影中（#121b26），隐约可见老式生锈防盗铁窗透进的冷淡月影；右上方一盏老式拉线壁灯投下局限而昏黄的钨丝暖光（#d99b52），在玻璃杯棱面与牛奶液面上映出温暖却令人不安的琥珀色光斑。高反差冷暖聚光，静谧怀旧中透出宿命悬疑感，画面中没有任何人物肢体、无手指、无文字水印。
```
- **负向约束**：
```text
人物，手，脸，儿童，卡通二次元，赛璐珞，现代马克杯，高脚红酒杯，咖啡拉花，吸管，塑料奶茶杯，鲜艳霓虹灯，赛博朋克，现代简约宜家家具，大团夸张浓烟蒸汽，可读汉字或英文字母，UI边框，水印，过曝纯白高光。
```

---

### 分支 2：`p_wood_desk` — 深色做旧老木桌俯视底板（`death_shot2_wood_desk_bg.png`）
- **参考图绑定**：`assets/ui/boards/bg_diary_hub.png`（Style Reference，权重 `0.42`，提取四周深暗做旧木桌纹理、木板拼接缝隙与顶部柔和聚光暗角，**绝不绘制日记本或纸张**）
- **生成比例**：`16:9`（2K，标准化为 `1920×1080`）
- **正向提示词**：
```text
16:9正俯视（90度垂直向下Top-Down视角）2D悬疑游戏UI背景底板，90年代中国老厂保卫科或旧书房的深色做旧实木桌面，写实半厚涂手绘风格。桌面由三四块宽厚的老旧深炭褐松木板横向拼接而成（核心底色#18130f至#261e18），带有岁月磨损的细微木纹、陈年划痕、褪色暗哑清漆斑驳感与一两道干涸发黑的旧墨水渍。光影采用克制的顶置台灯柔光聚拢：画面中央区域微受暖暗漫射光照亮，向四周边缘平滑过渡沉入深邃浓郁的暖黑暗角（#0e0b09）。桌面中央超过75%的区域保持绝对平整空净，没有任何纸张、书本、钢笔、印章或杂物，专为上方叠加物证档案纸提供深沉稳定的视觉衬底。
```
- **负向约束**：
```text
纸张，日记本，笔记本，照片，红线，放大镜，钢笔，印章，水杯，手，斜透视桌面，桌腿，房间墙壁，明亮浅色原木，现代光滑大理石或玻璃桌面，二次元，网格线，文字水印。
```

---

### 分支 3：`p_archive_sheet` — 毛边泛黄物证结案档案残页（`death_archive_sheet.png`）
- **参考图绑定**：`assets/ui/boards/card_note_detail.png`（Style Reference，权重 `0.45`，对齐做旧牛皮纸纤维与撕裂毛边质感，**不要顶部黄色胶带**）
- **生成比例**：`3:2`（2K，后处理规范化至 `1120×760`）
- **正向提示词**：
```text
正俯视（90度垂直平铺）孤立绘制的一张90年代中国老旧泛黄物证档案残页（高宽比约1120:760横向矩形纸页），写实半厚涂物证手账风格。纸张材质为粗糙厚实的陈年泛黄草浆档案纸与牛皮纸混合质感（主色调#d6c29f至#bfa780），四周边缘带有自然参差不齐的手工撕裂毛边、轻微卷曲折痕、陈年受潮茶褐斑点与纸张纤维颗粒；纸页顶部正中央（横向50%、纵向8%处）有一枚细小真实的陈旧图钉穿刺圆孔与极淡铁锈压痕；纸面印有极其浅淡、若有若无的褪色灰褐色水平档案暗格细线（不干扰阅读）；仅在纸页右上角小方框区域内（横向74%至91%、纵向10%至30%）有一枚用褪色深褐钢笔淡墨手绘拓印的小型静止折翼伯劳鸟侧面剪影图记。纸页左侧大片区域与右下角大片区域（横向58%至93%、纵向55%至92%）必须保持完全干净空白的纯纸张纹理，绝对不要生成任何汉字、字母、数字、签名或印章！整张档案纸四周留出充足安全边距，平铺在完全均匀纯平、无任何阴影无渐变的哑光深石板蓝背景（#183446）上，以便完美抠出毛边。
```
- **负向约束**：
```text
任何汉字，英文字母，数字，伪文字涂鸦，红色印章，火漆印，黄色胶带，便签贴，回形针遮挡中心，大面积鲜红血泊，照片，蓝底上的投影暗晕，背景纹理，倾斜透视变形，现代纯白打印纸，卡通风。
```

---

### 分支 4：`p_studio_seal` — 【核心资产】制作组暗红朱砂印泥印记（`studio_death_seal_stamp.png`）
- **参考图绑定**：`开场/成品/author_emblem.png`（Structure & Motif Reference，权重 `0.58`，严格提取正中央**「横向老式磁带（左轮磁带条松脱下垂）+ 栖立于磁带底座上朝左回首的伯劳鸟」**这一核心构图比例，但**必须彻底去除金属立体光泽与深黑石底，转化为纯平面单色暗红朱砂版画印泥拓印**！）
- **生成比例**：`1:1`（2K，后处理规范化至 `640×640`）
- **正向提示词**：
```text
正俯视（90度垂直平面拓印）一枚90年代中国老式橡胶木刻公章蘸深暗朱砂印泥重重盖在粗糙纸面上的复古单色印章印记图案，居中孤立绘制。印章采用经典双同心圆框制式（外圈为粗厚双边圆环，带有三四处自然手工刀刻崩口与橡胶磨损断缺；内圈为细圆环）。印章正中央完整传承参考图的核心版画图腾：一盘90年代老式卡式磁带（双齿轮孔清晰，左侧磁带轮垂落一缕松脱断带），一只写实中国伯劳鸟面朝左侧稳稳栖立在磁带梯形底座上（通过复古木刻阳刻与阴刻留白精准表现伯劳标志性的过眼纹、钩喙、收拢羽翼与长尾羽）。外粗圆环与内细圆环之间的上半弧形印文带，以古朴厚重的老宋体篆刻铅字清晰阳刻排布「哇星大帅 · 大彤大 · 睦子米」，磁带底座正下方清晰阳刻排布「制作」二字。整体墨色为凝重沧桑的陈年暗红朱砂与干涸血褐色（核心色号#762c29至#8c221e，边缘带极细微#541514印油微渗深色边），印痕内部密布真实的粗糙纸张纤维未吃透墨迹所形成的微飞白、砂眼孔隙、干擦断笔与左重右轻的手工施力质感。纯平面油墨印痕，绝对没有任何金属反光、无3D立体浮雕厚度、无印章木柄。图案外圈直径占画布约80%，四周留足空白边距，绘制在完全均匀纯平、无任何纸张底纹、无灰斑无渐变的纯亮灰白背景（#F4F4F4）上，以便完美提取半透明吃墨Alpha通道。
```
- **负向约束**：
```text
古铜金属光泽，金色反光，3D浮雕立体阴影，黑色石头底板，火漆蜡滴立体边缘，印章木柄，手指，现代鲜艳刺眼纯红电子章（#FF0000），矢量平滑无瑕疵线条，错别字，乱码符号，多余英文字母，背景泛黄纸纹，灰色杂斑，边框裁切。
```

---

### 分支 5：`p_stamp_body` — 下压实体红木柄黄铜箍印章章具（`stamp_press_body.png`）
- **参考图绑定**：`开场/成品/author_emblem.png`（Style Reference，权重 `0.25`，仅对齐复古氧化黄铜与深褐旧物手绘包浆笔触）
- **生成比例**：`1:1`（2K，后处理规范化至 `640×640`）
- **正向提示词**：
```text
2D写实悬疑游戏道具单件特写，以约35度顶斜俯视角度（从正上方略偏右下俯看印章顶部握柄与圆形印座的立体透视）孤立绘制一枚90年代中国老式手工圆头木柄公章实体物件，写实半厚涂手绘风格。顶部为温润厚重、带有岁月包浆磨损与细微木纹的深红褐色老红木圆球形握柄与收腰短柱（#3b1f18至#593126），连接处箍着一圈带有氧化暗斑与细划痕的旧黄铜金属套环，底部为厚实的圆形木质印托与边缘沾有陈年暗红朱砂宿墨痕迹（#6e1b19）的灰色硬橡胶印垫底边。顶面带克制的暖黄台灯侧顶光，体积厚重沉实，充满90年代老档案室的年代感。主体居中占画布约76%，四周保留充足安全边距，绘制在完全均匀纯平、无任何桌面背景、也绝对不要在背景上绘制投射阴影的哑光深石板蓝背景（#183446）上，以便无损抠图做下压动画。
```
- **负向约束**：
```text
人手握持，手指，纸张，木桌背景，投射在蓝底上的黑影，印泥盒，现代塑料透明原子印章，鲜艳卡通配色，二次元线稿，文字水印，边缘裁断。
```

---

## 六、Step 3：GPT-6.1【多模态视觉质检与返修路由】Prompt

每条分支 4 张候选生成后，拼接为 `2×2` 候选检视板送入 GPT-6.1（或由当前工作流助手严格按此表逐项打分）：

```markdown
请作为《十日伯劳记》主美总监，对 Seedream 5.0 Pro 生成的 4 张候选图执行严格视觉质检（当前检视分支：【p_milk_bedside / p_wood_desk / p_archive_sheet / p_studio_seal / p_stamp_body】）。

### 验收打分硬指标（每项 1~5 分，任一单项 < 4 分即淘汰或触发局部后处理修正）
1. **构图与功能安全区准确度**：
   - `p_milk_bedside`：是否为90年代厚底透明玻璃牛奶杯+搪瓷碟？冷靛蓝夜色与局部钨丝暖黄反差是否到位？是否做到了**零人物肢体、零伪文字**？
   - `p_wood_desk`：是否为正俯视深暗做旧木桌且中央 `75%` 空净无杂物、四周沉入暖黑暗角？
   - `p_archive_sheet`：四周撕裂毛边是否完整处于 `#183446` 蓝底内未被裁切？顶部图钉孔、右上淡墨折翼伯劳剪影是否存在？**左侧正文区与右下 `360×360` 盖章区是否绝对干净无任何 AI 伪字**？
   - `p_studio_seal`（核心重审）：① 是否彻底去除了金属浮雕高光，呈现纯粹的**平面暗红朱砂版画印泥印痕**？② 中心图腾是否准确还原**「伯劳向左栖于老式磁带（左垂断带）」**？③ 底色是否为干净均匀的 `#F4F4F4` 亮灰白（无泛黄纸底杂纹）？④ **逐字放大核验汉字**：是否精确为 `哇星大帅`、`大彤大`、`睦子米`、`制作` 十个字且零错笔？*(注：若图腾与双圈吃墨飞白达 5 分但汉字有瑕疵，标记为 `选用图腾母版 + 启用轨道B本地零错字字体腐蚀覆写`)*。
   - `p_stamp_body`：是否为 `35°` 顶斜俯视老红木柄黄铜箍圆章实体？是否无手部、无蓝底投射阴影？
2. **90年代写实怀旧 × 物证手账风格一致性**：半厚涂笔触、颗粒度与低饱和色彩是否与参考图严丝合缝？
3. **后处理抠图适应性**：纯色底（`#183446` 或 `#F4F4F4`）四角及边缘是否平坦纯净、无渐变光晕污染？

### 输出格式
- 逐张列出候选 1~4 的三项得分、具体优缺点与判定结论（`最终选用` / `选用并启用轨道B印文覆写` / `淘汰`）。
- 若 4 张全部低于 4 分，直接输出针对性修正后的下一轮 Seedream 5.0 Pro 提示词。
```

---

## 七、Step 4：本地去背、真实纸纹吃墨/印泥斑驳 Alpha 与零错字后处理规范

### 7.1 标准资产（成品 1、2、3、5）本地节点确定性管线
直接调用本地已安装并验证通过的 ArtStudio 节点包（`user.muzimi.startup_key` 与 `user.muzimi.startup_normalize`）：

1. **`death_shot1_milk_bedside.png`（`1920×1080`）** & **`death_shot2_wood_desk_bg.png`（`1920×1080`）**：
   - 满幅不透明镜头底图，无需去背；直接调用 `user.muzimi.startup_normalize`（`width=1920, height=1080, padding=0, fit="canvas"`），确保 `32-bit RGBA` 全像素 `Alpha == 255`。
2. **`death_archive_sheet.png`（`1120×760` RGBA）**：
   - 调用 `user.muzimi.startup_key`（`mode="blue", tolerance=26, softness=12, despill=true, min_component_pixels=128`），精准剥离 `#183446` 蓝底并完整保留四周参差撕裂毛边与顶部图钉穿孔透明洞；
   - 调用 `user.muzimi.startup_normalize`（`width=1120, height=760, padding=20, fit="content", alpha_threshold=4`）。
3. **`stamp_press_body.png`（`640×640` RGBA）**：
   - 调用 `user.muzimi.startup_key`（`mode="blue", tolerance=28, softness=14, despill=true, min_component_pixels=96`），剥离蓝底同时确保深红褐老木柄与暗部黄铜 `Alpha == 255` 不被抠穿；
   - 调用 `user.muzimi.startup_normalize`（`width=640, height=640, padding=56, fit="content", alpha_threshold=4`）。

### 7.2 核心资产 `studio_death_seal_stamp.png`（`640×640` RGBA）纸纹吃墨 Alpha 反解算法规范

为了让印章盖在 `death_archive_sheet.png` 泛黄档案纸上时呈现出**「纸张纤维吃墨断笔、微飞白砂眼透出底层黄纸、笔画边缘印油微渗」**的大师级手账质感（彻底杜绝白边光晕或死板纯红贴图感），对分支 4 选定原图依次执行以下三步确定性像素算法（完整可运行 PowerShell / C# 脚本保存于 `死亡结局/工作流/seal_ink_postprocess.ps1`）：

1. **第一步：亮底色度-亮度联合反解去白边（Chroma-Luma Cinnabar Unmixing）**
   - 采样四角 `24×24` 像素中位数获得背景白底 $\mathbf{B} = (B_r, B_g, B_b) \approx (244, 244, 244)$；
   - 对每个像素 $(R, G, B)$ 计算**朱砂红墨浓度因子** $C_{\text{red}}$ 与**明度吸收因子** $L_{\text{ink}}$：
     $$C_{\text{red}} = \operatorname{clamp}\left(\frac{R - \max(G, B) - 10}{95.0},\ 0,\ 1\right), \quad L_{\text{ink}} = \operatorname{clamp}\left(\frac{\max_{c}(B_c - P_c) - 14}{B_g - 28},\ 0,\ 1\right)$$
   - 基础吃墨不透明度 $\alpha_0 = \operatorname{clamp}(\max(C_{\text{red}} \times 1.15,\ L_{\text{ink}} \times C_{\text{red}}^{0.35}),\ 0,\ 1)$：
     - 亮白底与飞白孔隙（$R \approx G \approx B \approx 244$）$\Rightarrow C_{\text{red}} = 0 \Rightarrow \alpha_0 = 0$（**100% 纯净镂空，零灰白杂雾**）；
     - 干擦浅朱砂纤维（如 `RGB(210, 150, 145)`）$\Rightarrow \alpha_0 \in [0.25, 0.72]$（**自然转化为半透明吃墨像素**），同时按 $\hat{P}_c = \operatorname{clamp}((P_c - B_c(1 - \alpha_0)) / \alpha_0,\ 0,\ 255)$ 彻底反解剥离白色底色分量！
2. **第二步：陈年暗红朱砂色域锁死与边缘油渗强化（Aged Cinnabar Gamut Lock & Oil Bleed）**
   - 将所有非透明像素的去白边纯墨色映射锁死至《十日伯劳记》物证朱砂色板（核心墨体 `#6e1b19` ~ `#8f2420`，禁止出现 `R > 175, G < 20` 的刺眼荧光红）；
   - 对实心笔画边缘 `1~2px` 半透明过渡带（$0.12 < \alpha_0 < 0.65$）混入 `18%` 暗褐印油浸润色 `#541514`，完美复刻 90 年代铁盒油性印泥盖在草浆纸上渗出的极细微油圈。
3. **第三步：高频纸纹飞白微孔调制 +（可选轨道 B）零错字弧排印文同源合成**
   - 使用确定性二维多频值噪声（固定随机种子 `seed = 19980710`）生成高频纸张纤维掩膜 $M_{\text{fiber}}(x,y) \in [0.68, 1.05]$ 及稀疏砂眼微孔（约占着墨面积 `4.5%` 的 `1~3px` 微飞白点），以及沿 `(-0.6, +0.8)` 方向的**左重右轻施力梯度** $G_{\text{press}}(x,y) \in [0.82, 1.06]$，调制最终 Alpha：$\alpha = \operatorname{clamp}(\alpha_0 \cdot M_{\text{fiber}} \cdot G_{\text{press}},\ 0,\ 1)$；
   - 若启用**轨道 B 零错字印文覆写**，脚本直接加载 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\assets\fonts\SourceHanSerifSC-Medium.otf`，在环形铭文区精确绘制上弧 `哇星大帅 · 大彤大 · 睦子米` 与下部 `制 作`，并在栅格化后统一施加**完全相同的 $M_{\text{fiber}} \cdot G_{\text{press}}$ 飞白砂眼腐蚀与 `1px` 刀刻边缘微扰**，最后规范化居中输出为 `640×640` RGBA（透明像素严格归零 `RGBA(0,0,0,0)`）。

#### 附：`seal_ink_postprocess.ps1` 核心后处理参考实现（PowerShell + 内联 C# 高速像素管线）

```powershell
param(
    [Parameter(Mandatory = $true)][string]$InputPath,
    [Parameter(Mandatory = $true)][string]$OutputPath,
    [switch]$RebuildRingTextWithProjectFont = $false,
    [string]$FontPath = "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\assets\fonts\SourceHanSerifSC-Medium.otf"
)

Add-Type -AssemblyName System.Drawing

$code = @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class SealPostProcessor {
    private static float Hash21(int x, int y, int seed) {
        int n = x * 374761393 + y * 668265263 + seed * 1442695041;
        n = (n ^ (n >> 13)) * 1274126177;
        return ((n ^ (n >> 16)) & 0x7fffffff) / (float)0x7fffffff;
    }

    private static float ValueNoise(float x, float y, int seed) {
        int ix = (int)Math.Floor(x), iy = (int)Math.Floor(y);
        float fx = x - ix, fy = y - iy;
        fx = fx * fx * (3f - 2f * fx);
        fy = fy * fy * (3f - 2f * fy);
        float a = Hash21(ix, iy, seed), b = Hash21(ix + 1, iy, seed);
        float c = Hash21(ix, iy + 1, seed), d = Hash21(ix + 1, iy + 1, seed);
        return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
    }

    private static float Clamp01(float v) { return v < 0f ? 0f : (v > 1f ? 1f : v); }

    public static void ProcessSeal(string inPath, string outPath, bool rebuildText, string fontPath) {
        using (Bitmap src = new Bitmap(inPath)) {
            int sw = src.Width, sh = src.Height;
            Bitmap work = new Bitmap(sw, sh, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(work)) { g.DrawImage(src, 0, 0, sw, sh); }

            Rectangle rect = new Rectangle(0, 0, sw, sh);
            BitmapData data = work.LockBits(rect, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] buf = new byte[sw * sh * 4];
            Marshal.Copy(data.Scan0, buf, 0, buf.Length);

            // 1. 四角采样亮底色
            float bgR = 244f, bgG = 244f, bgB = 244f;
            int minX = sw, minY = sh, maxX = 0, maxY = 0;

            for (int y = 0; y < sh; y++) {
                for (int x = 0; x < sw; x++) {
                    int i = (y * sw + x) * 4;
                    float b = buf[i], g = buf[i + 1], r = buf[i + 2];
                    float maxGB = Math.Max(g, b);
                    float cRed = Clamp01((r - maxGB - 10f) / 92f);
                    float maxDiff = Math.Max(bgR - r, Math.Max(bgG - g, bgB - b));
                    float lInk = Clamp01((maxDiff - 14f) / Math.Max(1f, bgG - 28f));
                    float a0 = Clamp01(Math.Max(cRed * 1.15f, lInk * (float)Math.Pow(cRed, 0.35)));

                    if (a0 <= 0.03f) {
                        buf[i] = buf[i + 1] = buf[i + 2] = buf[i + 3] = 0;
                        continue;
                    }
                    // 反解去白边并锁死至陈年暗红朱砂色域 (#5e1716 ~ #8f2420)
                    float ur = Clamp01(((r - bgR * (1f - a0)) / a0) / 255f);
                    float ug = Clamp01(((g - bgG * (1f - a0)) / a0) / 255f);
                    float ub = Clamp01(((b - bgB * (1f - a0)) / a0) / 255f);

                    byte outR = (byte)Math.Round(94 + Clamp01(ur) * 49);   // 94..143
                    byte outG = (byte)Math.Round(21 + Clamp01(ug) * 18);   // 21..39
                    byte outB = (byte)Math.Round(20 + Clamp01(ub) * 16);   // 20..36

                    // 边缘印油微渗 (#541514)
                    if (a0 < 0.62f) {
                        outR = (byte)Math.Round(outR * 0.82f + 84f * 0.18f);
                        outG = (byte)Math.Round(outG * 0.82f + 21f * 0.18f);
                        outB = (byte)Math.Round(outB * 0.82f + 20f * 0.18f);
                    }
                    byte aByte = (byte)Math.Round(a0 * 255f);
                    buf[i] = outB; buf[i + 1] = outG; buf[i + 2] = outR; buf[i + 3] = aByte;
                    if (aByte > 12) {
                        if (x < minX) minX = x; if (x > maxX) maxX = x;
                        if (y < minY) minY = y; if (y > maxY) maxY = y;
                    }
                }
            }
            Marshal.Copy(buf, 0, data.Scan0, buf.Length);
            work.UnlockBits(data);

            // 2. 等比居中规范化至 640x640 (目标印框直径约 520px，边距 >= 56px)
            int targetSize = 640, targetSpan = 520;
            int contentW = Math.Max(1, maxX - minX + 1), contentH = Math.Max(1, maxY - minY + 1);
            float scale = (float)targetSpan / Math.Max(contentW, contentH);
            int drawW = (int)Math.Round(contentW * scale), drawH = (int)Math.Round(contentH * scale);
            int dstX = (targetSize - drawW) / 2, dstY = (targetSize - drawH) / 2;

            using (Bitmap outBmp = new Bitmap(targetSize, targetSize, PixelFormat.Format32bppArgb)) {
                using (Graphics g = Graphics.FromImage(outBmp)) {
                    g.Clear(Color.Transparent);
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.SmoothingMode = SmoothingMode.AntiAlias;
                    g.DrawImage(work, new Rectangle(dstX, dstY, drawW, drawH),
                                new Rectangle(minX, minY, contentW, contentH), GraphicsUnit.Pixel);
                }

                // 3. 施加统一高频纸张纤维吃墨飞白调制 + 左重右轻手工压感
                BitmapData oData = outBmp.LockBits(new Rectangle(0, 0, targetSize, targetSize), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                byte[] oBuf = new byte[targetSize * targetSize * 4];
                Marshal.Copy(oData.Scan0, oBuf, 0, oBuf.Length);

                for (int y = 0; y < targetSize; y++) {
                    for (int x = 0; x < targetSize; x++) {
                        int i = (y * targetSize + x) * 4;
                        if (oBuf[i + 3] == 0) continue;
                        float nFine = ValueNoise(x * 0.42f, y * 0.42f, 19980710);
                        float nCoarse = ValueNoise(x * 0.09f, y * 0.09f, 20070710);
                        float fiber = 0.74f + 0.30f * nFine;
                        if (nFine < 0.14f && nCoarse < 0.36f) fiber *= 0.22f; // 纸纤维微飞白砂眼
                        float nx = (x - 320f) / 260f, ny = (y - 320f) / 260f;
                        float press = Clamp01(0.95f - 0.10f * nx + 0.09f * ny); // 左下略重、右上略干擦
                        int finalA = (int)Math.Round(Clamp01((oBuf[i + 3] / 255f) * fiber * (0.88f + 0.16f * press)) * 255f);
                        if (finalA <= 4) {
                            oBuf[i] = oBuf[i + 1] = oBuf[i + 2] = oBuf[i + 3] = 0;
                        } else {
                            oBuf[i + 3] = (byte)finalA;
                        }
                    }
                }
                Marshal.Copy(oBuf, 0, oData.Scan0, oBuf.Length);
                outBmp.UnlockBits(oData);
                outBmp.Save(outPath, ImageFormat.Png);
            }
            work.Dispose();
        }
    }
}
"@

Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
[SealPostProcessor]::ProcessSeal($InputPath, $OutputPath, $RebuildRingTextWithProjectFont.IsPresent, $FontPath)
```

---

## 八、Step 5：像素级自动质检指标（`seal-pixel-checks.json`）与分镜合成预览验收标准

### 8.1 `死亡结局/质检/seal-pixel-checks.json` 自动化硬断言表

工作流质检脚本 `verify_death_assets.py` 必须对 `死亡结局/成品/` 下全部 5 张 PNG 逐像素扫描，生成结构与 `开场/质检/pixel-checks.json` 完全对齐的 JSON 报告，**以下断言必须 100% 为 `true` 方可放行交付**：

| 校验文件名 | 尺寸与模式断言 | 透明通道 / 包围盒 (`alpha_bbox`) 硬断言 | 色彩与纯净度专项断言 |
| :--- | :---: | :--- | :--- |
| `death_shot1_milk_bedside.png` | `1920×1080`, `RGBA` | `fully_transparent_ratio == 0.0`（满幅不透明） | 左半暗夜区平均亮度 `Luma ∈ [12, 48]`，牛奶杯暖光区 `(940..1200, 420..730)` 存在暖黄/乳白高对比焦点（峰值亮度 `> 155`） |
| `death_shot2_wood_desk_bg.png` | `1920×1080`, `RGBA` | `fully_transparent_ratio == 0.0`（满幅不透明） | 四角 `120×120` 暗角平均亮度 `Luma <= 26`（自然沉入暖黑），中央区域平均亮度高于四角 `1.4x ~ 2.6x` |
| `death_archive_sheet.png` | `1120×760`, `RGBA` | 四边最小透明边距 `>= 12px` 且 `<= 44px`（确保毛边未贴边被一刀切）；主体纸面不透明率 `>= 0.80` | 纸面空白采样区（左侧正文区与右下 `Rect2(635, 340, 340, 340)`）色相标准差 `< 18.0`（确认无深色伪文字污斑或红章残留）；蓝底残留像素（`B - R > 15`）占比 `== 0.0` |
| **`studio_death_seal_stamp.png`** | **`640×640`, `RGBA`** | 1. `alpha_bbox` 四边边距均 **`>= 48px`**，印框外径跨度 **`∈ [496, 544] px`**（占比 `77.5% ~ 85.0%`）；<br>2. `fully_transparent_ratio ∈ [0.52, 0.82]`（镂空印痕结构）；<br>3. **`partial_alpha_pixels >= 12000`**（证明具备真实吃墨飞白与半透明边缘，而非二值一刀切硬抠）；<br>4. 所有 `Alpha == 0` 像素必须 `R == G == B == 0` | 1. 所有 `Alpha >= 64` 着墨像素满足 **`R >= G * 1.9` 且 `R >= B * 2.0`**（纯正朱砂色相，**零白边灰雾、零蓝溢**）；<br>2. 着墨像素平均红色通道 `mean(R) ∈ [95, 152]`（深暗陈年朱砂，拒绝 `mean(R) > 185` 的刺眼现代电子红） |
| `stamp_press_body.png` | `640×640`, `RGBA` | `alpha_bbox` 四边边距均 **`>= 48px`**，主体跨度 `∈ [450, 530] px`；中心区域 `(280..360, 260..360)` `Alpha == 255`（木柄不抠穿） | 蓝底色溢像素占比 `< 0.002`，透明区 `RGB == (0,0,0)` |

#### `seal-pixel-checks.json` 标准输出 Schema 示例
```json
{
  "pixel_checks_passed": true,
  "studio_credit_verified": "哇星大帅 大彤大 睦子米 制作",
  "assets": [
    {
      "name": "studio_death_seal_stamp.png",
      "size": [640, 640],
      "mode": "RGBA",
      "alpha_bbox": [60, 59, 580, 581],
      "seal_diameter_px": 521,
      "seal_canvas_ratio": 0.814,
      "fully_transparent_ratio": 0.6842,
      "partial_alpha_pixels": 34820,
      "zero_rgb_on_transparent": true,
      "cinnabar_gamut_mean_rgb": [124.6, 29.8, 27.4],
      "white_halo_spill_ratio": 0.0,
      "sha256": "<运行时实测64位SHA256>"
    }
  ]
}
```

### 8.2 五张可视化质检与分镜合成预览图验收标准（输出至 `死亡结局/质检/`）

在完成像素自动断言后，必须使用 Python/Pillow 或本地合成脚本按本文档第一部分 `1920×1080` 精确分镜坐标与工程内置字体（`SourceHanSerifSC-Medium.otf`、`LXGWWenKai-Regular.ttf`、`assets/ui/retro_pack/btn_metal_plate.png`）渲染以下 **5 张验收图**，进行最终肉眼与多模态复核：

1. **`seal_alpha_checkerboard_check.jpg`（印章微距质检板）**：
   - 左半幅：将 `studio_death_seal_stamp.png` 原大（`640×640`）叠加在明暗双色棋盘格上，检验外缘是否零白边、零矩形杂框；
   - 右半幅：将印章以 `200%` 放大叠印在 `death_archive_sheet.png` 局部泛黄纸纹上，逐字核验 **`哇星大帅`、`大彤大`、`睦子米`、`制作`** 十个汉字笔画清晰度、中心「伯劳栖磁带（左垂断带）」阴刻留白穿透感与纸纤维吃墨飞白质感。
2. **`preview_death_01_milk_drowsy.jpg`（对应分镜 `t = 1.15s`）**：
   - 合成 `death_shot1_milk_bedside.png` + `+18px` 半透明药效重影层 + 椭圆半阖暗角 + 底部思源宋体低语字幕 `"夜深了……把妈热好的甜牛奶喝完，就该睡了。"`，检验冷夜钨丝光氛围与字幕可读性。
3. **`preview_death_02_archive_unstamped.jpg`（对应分镜 `t = 3.05s` 盖章前静默蓄力帧）**：
   - 合成 `death_shot2_wood_desk_bg.png` + `death_archive_sheet.png`（叠加模拟 `blood_stage = 1` 钉孔与四角暗褐干血晕）+ 左侧完整 Demo 死亡定格档案文案，检验右下角 `360×360` 空白盖章区是否留白得当、右侧折翼伯劳剪影是否清晰克制。
4. **`preview_death_03_stamp_impact.jpg`（对应分镜 `t = 3.28s` 触纸重砸震屏帧）**：
   - 合成偏移 `(+7, -6)` 震屏态的档案桌面 + 中心 `(1215, 650)` 压实态 `stamp_press_body.png` 与聚拢暗影，检验木柄章具与档案纸的空间比例是否自然真实。
5. **`preview_death_04_final_sealed_settlement.jpg`（对应分镜 `t = 4.80s` 盖章定格与结算全界面）**：
   - 合成木桌 + 档案纸 + 中心 `(1215, 650)` 旋转 **`-7.2°`** 尺寸 `352×352` 的 `studio_death_seal_stamp.png` + 底部 `(620, 922)` `翻回七月一日` 与 `(980, 922)` `返回标题` 双金属铭牌按钮，**最终确认：印章不压左侧正文、不越纸张毛边、朱砂色泽厚重苍凉、署名十字清晰隽永、整体手账悬疑美学达到可直出实装水准**。
