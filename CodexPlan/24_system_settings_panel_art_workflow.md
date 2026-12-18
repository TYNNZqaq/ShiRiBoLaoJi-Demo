# 《十日伯劳记》局内设置面板与通用弹窗背景重做 — 美术资产工作流规范与执行提示词

> **文档定位**：针对用户上传示意图（旧版 `panel_confirm_popup.png` 以 `2.5×` 九宫格拉伸导致的糊纸、胶带发虚、底部灰绿断层与高清铜铭牌按钮精度割裂问题）及新增 **局内 `Esc` 系统设置面板**，制定 **100% 复用既有按钮/开关/标尺部件 + 仅重做 2 张 1:1 免拉伸高清写实复古背景底板** 的美术生产规范与一键执行提示词。
> **工作流兼容**：完全沿用 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md) 与 [23_opening_cutscene_storyboard_and_art_workflow.md](./23_opening_cutscene_storyboard_and_art_workflow.md) 的 **GPT-6.1 主美编排 + Seedream 5.0 Pro（2K，每分支 4 候选）+ 本地节点 `user.muzimi.startup_key` / `user.muzimi.startup_normalize` + Python 逐像素硬断言** 架构，落盘于新生产目录 `设置界面/`（含空 `.gdignore` 隔离）。同时提供独立的单图正向/负向 Prompt，方便在任意生图工具中直接执行。
> **工程衔接**：配套 Codex 工程落地方案见 [25_system_settings_panel_codex_plan.md](./25_system_settings_panel_codex_plan.md)。

---

## 一、示意图背景视觉痛点诊断与重做设计方案

### 1.1 原示意图（`ConfirmResetModal`）问题剖析
1. **分辨率与材质断层**：原图底板调用的是早期低分辨率像素风资源 `res://assets/ui/retro_pack/panel_confirm_popup.png` 并放大 `2.5` 倍拉伸至 `1040×610`；而上方叠加的按钮已升级为高清写实铜铆钉铭牌 `btn_metal_plate_hd.png`（`340×92`），形成严重的**“高清写实黄铜按钮 vs 模糊马赛克黄纸绿框”**割裂感。
2. **构图比例失调**：原九宫格拉伸后，顶部压纸胶带横向糊成色块，底部多出一块既非木桌又非金属的扁平灰绿空边，按钮被迫跨压在纸张下沿与灰绿边交界处。
3. **不适配多层级设置面板**：新需求包含 **一级功能键（`设置` / `存档` / `读档`）** 与 **设置次级选项（`音量`［主音量、音效音量］ / `画面`［全屏、窗口］）**，需要清晰的**“左侧主功能装订栏 + 右侧次级页签与参数纸面”**双区视觉承载。

### 1.2 重做后的 UI 视觉结构（1920×1080 视口，底板 1:1 免拉伸）

```text
┌─────────────────────────── 1920×1080 高斯模糊暖黑压暗背景 (BlurDimBackdrop) ───────────────────────────┐
│                                                                                                        │
│      (280, 130) ┏━━━━━━━━━━━━━━━━━━━ [顶部做旧黄铜档案夹 / 暗红刻度压条] ━━━━━━━━━━━━━━━━━━━ [×关闭] ┓ │
│                 ┃  ┌─── 左侧深胡桃木/墨绿漆铁装订栏 ───┐  ┌──── 右侧泛黄毛边物证档案纸页区 ────────┐ ┃ │
│                 ┃  │                                   │  │  [ 音量 (牛皮纸活动签) ] [ 画面 (闲置签)]│ ┃ │
│                 ┃  │   [ 设  置 ] (高清铜铭牌·当前激活)│  │  ────────────────────────────────────── │ ┃ │
│                 ┃  │                                   │  │   主音量     [-] [═══●═════] [+]   80%  │ ┃ │
│                 ┃  │   [ 存  档 ] (高清铜铭牌·暂不接入)│  │              (复用暗色铜刻度尺+图钉滑块)│ ┃ │
│                 ┃  │                                   │  │   音效音量   [-] [═════●═══] [+]  100%  │ ┃ │
│                 ┃  │   [ 读  档 ] (高清铜铭牌·暂不接入)│  │                                         │ ┃ │
│                 ┃  │                                   │  │   （切至[画面]页签时显示：）            │ ┃ │
│                 ┃  │  ───────────────────────────────  │  │   显示模式   [● 窗口模式]  [○ 全屏模式] │ ┃ │
│                 ┃  │   [ 返回游戏 ] (Esc)              │  │              (复用铜铭牌+铜拨动开关指示)│ ┃ │
│                 ┃  └───────────────────────────────────┘  └─────────────────────────────────────────┘ ┃ │
│                 ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛ │
│                                                    1360 × 820                                          │
└────────────────────────────────────────────────────────────────────────────────────────────────────────┘
```

### 1.3 新增美术资产清单（仅 2 张背景底板，其余按键 100% 复用已有资产）

| 资产 ID | 分支 ID (`branch_id`) | 成品输出路径（`设置界面/成品/…`，镜像 `res://assets/`） | 目标尺寸 | 拉伸模式 | 透明通道与核心视觉硬指标 |
| :-: | :--- | :--- | :-: | :-: | :--- |
| **`SET_BG_01`** | `bg_system_settings_board` | `ui/system_settings/bg_system_settings_board.png` | **`1360×820`** | **1:1 原尺寸**<br>（免九宫格变形） | **32-bit RGBA**（外缘 16–24px 自然圆角/包角透明边 + 柔和投影，`Alpha==0` 处 `RGB=(0,0,0)`）：<br>1999 年老厂家属院做旧深胡桃木与氧化墨绿铁皮包边**双栏档案夹板**。<br>• **左栏**（`x=48..360`）：深沉哑光胡桃木/暗墨绿皮革装订底面，带竖向黄铜压条与铆钉分隔线，稳托 4 枚铜铭牌按钮；<br>• **右栏**（`x=376..1304, y=68..760`）：夹在板上的整张微卷毛边泛黄牛皮档案纸（纸面中心亮度均匀 `#dfd0b4`~`#d4c19e`，无黑斑污渍遮字，确保 `#322820` 墨水字高对比度），顶部中右带做旧黄铜宽弹簧夹，右上角别一枚生锈黄铜回形针；<br>• **严禁任何文字、数字、图标或按钮烘焙在底图上**。 |
| **`SET_BG_02`** | `panel_modal_confirm_hd` | `ui/system_settings/panel_modal_confirm_hd.png` | **`1040×610`** | **1:1 原尺寸**<br>（直接对标示意图画幅） | **32-bit RGBA**（外缘 12–20px 透明边，`Alpha==0` 处 `RGB=(0,0,0)`）：<br>直接重做上传示意图的高清写实版**通用确认弹窗底板**。<br>• 外框为 90 年代国营老厂褪色深灰绿氧化烤漆铁盒框 + 细黄铜内嵌线与四角微锈小铜钉（**消除原示意图底部多余的宽灰绿空条**，让纸张向下充分延展覆盖按钮承载区）；<br>• 内层铺满自然撕边做旧暖米黄物证纸（`#e2d2b2`），顶部正中贴一条半透明皱褶米黄美纹胶带（呼应原示意图顶部胶带造型，但具真实纸纤维质感且**绝对无字**）。 |

---

## 二、硬性边界声明（防破坏既有 `smoke_test.gd` 哈希锁）

1. **既有资产 100% SHA256 只读锁死**：`assets/**`、`前端升级/**`、`开场/**`、`开场动画/**`、`死亡结局/**`、`美术/**`、`场景/**`、`CodexPlan/01..23` 及 `CodexPlan/README.md` 全部只读，严禁覆写 `assets/ui/retro_pack/panel_confirm_popup.png` 或 `assets/ui/atlas_manifest.json`。
2. **独立隔离生产目录**：所有原图、脚本、质检与成品统一写入 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\设置界面\`，并在首步创建 **0 字节空文件 `设置界面/.gdignore`**，防止候选大图触发 Godot 自动导入。
3. **零文字铁律**：两张底板画面内**严禁出现任何汉字、英文字母、阿拉伯数字、刻度数字、印章字样或伪随机符号**，所有标题（“系统设置”、“开始新游戏”等）与按钮文字均由 Godot 运行时 `LXGWWenKai-Regular.ttf` / `SourceHanSerifSC-Medium.otf` 渲染。
4. **美学禁忌对齐 `AGENTS.md` 4.1**：写实半厚涂手绘 × 90 年代末老厂物证手账风；严禁二次元赛璐珞、Q 版卡通、科幻霓虹发光边框或现代扁平 Material UI。

---

## 三、美术工作流一键执行提示词（GPT-6.1 + Seedream 5.0 Pro 工作流版）

> 将以下完整指令直接复制给具备生图与本地后处理工作流权限的 Agent 执行：

```text
请严格遵循项目根目录 AGENTS.md 第 4 章美术风格规范与 CodexPlan/24_system_settings_panel_art_workflow.md，启动 GPT-6.1 + Seedream 5.0 Pro（2K，每分支 4 张候选）+ 本地去背规范化工作流，为《十日伯劳记》生产 2 张 1:1 免拉伸高清写实复古 UI 背景底板，并交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\设置界面\：

一、目录初始化与只读边界保护
1. 创建目录结构：
   - 设置界面/.gdignore（必须为 0 字节空文件）
   - 设置界面/原图/bg_system_settings_board_candidates/
   - 设置界面/原图/panel_modal_confirm_hd_candidates/
   - 设置界面/工作流/
   - 设置界面/成品/ui/system_settings/
   - 设置界面/质检/
2. 严禁修改任何既有 assets/**、前端升级/**、开场动画/**、CodexPlan/01..23、CodexPlan/README.md、scripts/、scenes/、data/ 或 project.godot；交付前后校验 开场动画/质检/boundary-before.json 中全部受保护文件 SHA256 零变动。

二、两分支生图规格与 Seedream 5.0 Pro 提示词（每分支生成 4 张 2K 候选图）

【分支 1：SET_BG_01 — 局内系统设置双栏档案夹主底板】
- branch_id: bg_system_settings_board
- 成品路径: 设置界面/成品/ui/system_settings/bg_system_settings_board.png
- 成品尺寸: 1360×820（32-bit RGBA，四周保留 14~22px 干净透明边距，外框之外全透明，框内 100% 不透明）
- 构图与材质要求：
  正俯视 2D 游戏 UI 底板（orthographic top-down flat lay game UI board），纯色高对比抠图底（#00FF00 或纯黑 #000000 供精确去背，严禁绿边溢色）。主体是一块 1990 年代末中国老国营工厂办公室使用的横版做旧深胡桃木与暗墨绿氧化烤漆金属包角双栏档案夹板（长宽比约 1.66:1）：
  1) 左侧约占总宽 26%（x=48..360）为深胡桃木与暗褐皮革装订侧栏，带一条细窄竖向做旧黄铜压条与两颗小铜铆钉作为左右分界，表面平整低噪点，用于后续在引擎中叠放“设置/存档/读档/返回”铜铭牌按钮；
  2) 右侧约占总宽 70%（x=376..1304, y=68..760）固定着一整张厚实的微卷毛边泛黄牛皮档案纸（暖米羊皮纸色调 #DDD0B4 ~ #D2BE9A，纸面中央 85% 区域纹理柔和均匀、无深色污渍或折痕黑线，保证深褐墨水字 #322820 清晰可读）；
  3) 右侧纸页顶边偏中处夹着一枚写实氧化黄铜宽扁弹簧夹（高度控制在顶部 58px 内，不遮挡下方页签区），纸张右上角别一枚微锈黄铜回形针；四角有磨损古铜包角；
  4) 写实半厚涂手绘笔触与真实纸木颗粒质感，严禁出现任何文字、数字、字母、印章字、伪刻度字、按钮或滑条图标。

【分支 2：SET_BG_02 — 示意图重做高清写实确认弹窗底板】
- branch_id: panel_modal_confirm_hd
- 成品路径: 设置界面/成品/ui/system_settings/panel_modal_confirm_hd.png
- 成品尺寸: 1040×610（32-bit RGBA，四周保留 12~18px 干净透明边距，外框之外全透明，框内 100% 不透明）
- 构图与材质要求：
  正俯视 2D 游戏弹窗背景板（orthographic top-down retro archive modal frame），重构原粗糙拉伸示意图为高清写实材质：
  1) 外层为 1990 年代老旧工业灰墨绿色（#3A433B ~ #2B322C）哑光斑驳烤漆铁框与细微磨损古铜内缘线，四角各有一颗微小氧化铜铆钉；铁框四边窄而匀称（边框厚度约 28~36px，严禁在底部留出过宽的灰绿空白断层）；
  2) 框内完整铺满一张手工撕边、四角微翘的泛黄老旧档案纸（覆盖框内直达底边上方 36px 处，纸色温暖柔和 #E3D3B3 ~ #D5C19C，中心大面积干净均匀留白供排布标题、正文与底部双按钮）；
  3) 档案纸顶边正中央贴着一段半透明泛黄皱褶美纹纸胶带（宽约 260px、高约 44px，将纸张压贴在顶框上，完全空白无字）；
  4) 写实半厚涂手绘物证手账质感，与游戏内高清铜铭牌按钮 btn_metal_plate_hd.png 光影色温一致；严禁出现任何文字、数字、按钮或水印。

三、后处理、选图与逐像素硬断言质检
1. 生成 2×2 缩略候选检视板（≤1600px）输出至 设置界面/质检/candidates_<branch_id>.jpg 进行多模态三维评分筛选（时代材质契合度 / 左右分区与留白可读性 / 边缘干净无文字乱码，单项 ≥4/5）。
2. 调用 user.muzimi.startup_key 与 user.muzimi.startup_normalize（或等效预乘 Alpha Lanczos3 去背去溢色管线）裁切缩放至精确目标尺寸（1360×820 与 1040×610），强制清理边缘半透明杂色并确保所有 Alpha==0 像素的 RGB 严格为 (0,0,0)。
3. 编写并运行 设置界面/工作流/verify_settings_assets.py 执行硬断言：
   - 尺寸精确等于 1360×820 与 1040×610，格式为 32-bit RGBA PNG；
   - 四周最外 4px 边框透明率 ≥ 98%（无贴边裁切伪影），中心主体安全区（SET_BG_01 的 [100..1260, 90..730]；SET_BG_02 的 [80..960, 70..540]）不透明率 == 100%（无内部误抠破洞）；
   - 右侧/中央纸面文字安全区平均明度 L ∈ [0.68, 0.88]，标准差 ≤ 0.08（确保 #322820 深褐正文对比度 ≥ 7:1，无黑斑压字）；
   - 输出合成预览图 设置界面/质检/preview_settings_panel_mockup.jpg（将既有只读资产 btn_metal_plate_hd.png、tab_bookmark_kraft_active.png、tab_bookmark_kraft_idle.png、btn_close.png、ruler_dark.png 只读叠合到新底板上检验比例与色温协调度）及增量清单补丁 设置界面/成品/atlas_manifest_patch.json。
4. 全部通过后汇报 2 张成品 PNG 的尺寸、纸面明度指标与 SHA256。
```

---

## 四、单图直出备用 Prompt（可直接粘贴至 Seedream / Midjourney / Flux / ComfyUI）

若使用独立生图界面手动抽卡，可直接使用以下中英双语提示词：

### 4.1 局内系统设置主底板（`bg_system_settings_board.png`，比例 `17:10`，裁切缩放到 `1360×820`）
- **正向提示词（Prompt）**：
  > Orthographic top-down flat-lay 2D game UI background board, late 1990s Chinese old factory residential archive aesthetic, realistic semi-impasto gouache and oil hand-painted texture, subtle film grain. A weathered horizontal dark walnut wood and oxidized dark olive-iron cornered clipboard dossier (aspect ratio 17:10) isolated on solid pure black background. Two distinct regions: on the left 26% width is a dark aged wood and worn dark leather binding sidebar column with a thin vertical antique brass divider strip and tiny rivets, clean flat surface reserved for UI buttons; on the right 72% width is a large single sheet of aged yellowing deckle-edged kraft ledger paper (#DDD0B4 warm parchment tone, smooth low-contrast clean blank center area for text readability) clipped at the top edge by a flat oxidized brass spring clip and a small rusty brass paperclip on the top-right corner. Soft warm desk lighting, authentic vintage tactile materiality, completely blank paper and wood, NO text, NO letters, NO numbers, NO icons, NO buttons.
- **负向提示词（Negative Prompt）**：
  > text, Chinese characters, letters, numbers, watermark, signature, UI buttons, sliders, icons, anime, cel shading, chibi, cyberpunk, neon glow, modern minimalist flat UI, perspective tilt, 3D angled view, dark ink blots in center paper, torn holes inside paper.

### 4.2 示意图重做高清确认弹窗底板（`panel_modal_confirm_hd.png`，比例 `17:10`，裁切缩放到 `1040×610`）
- **正向提示词（Prompt）**：
  > Orthographic top-down flat-lay 2D game confirmation modal panel background, late 1990s Chinese nostalgic suspense evidence notebook style, realistic semi-impasto hand-painted texture. A rectangular vintage muted dark greyish-olive painted metal and aged brass-trimmed frame with four tiny oxidized copper corner rivets, uniform narrow border (32px) around all four sides, isolated on solid pure black background. Inside the frame, a full-size handmade torn-edge aged warm yellowish parchment note sheet (#E2D2B2, clean smooth blank center, extending evenly near the bottom border without empty green gap at bottom) is taped at the top center by a single horizontal strip of wrinkled semi-transparent cream masking tape. Completely blank surface, high resolution crisp edges, NO text, NO characters, NO numbers, NO buttons, NO icons.
- **负向提示词（Negative Prompt）**：
  > text, words, Chinese characters, numbers, buttons, icons, blurry pixel art, stretched nine-patch artifact, wide empty bottom bar, anime, sci-fi, neon, modern flat material design, angled perspective, watermark.
