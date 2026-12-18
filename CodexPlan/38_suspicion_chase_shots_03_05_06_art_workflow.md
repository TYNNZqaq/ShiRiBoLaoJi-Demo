# 38 — 《十日伯劳记》追杀死亡结局（镜头三、五、六）动画精修 — 美术工作流搭建方案（供 Astra 执行）

> **文档定位**：本规格书为 [37_suspicion_chase_animation_shots_03_05_06.md](./37_suspicion_chase_animation_shots_03_05_06.md) 动画优化需求的前置 **阶段一 · 独立增量美术资产生产工作流规范（含一键执行提示词）**，供具备 ArtStudio 画布（`format_version: 3`）、**Seedream 5.0 Pro（`2K`，每分支 4 候选）** 与本地 Python 像素处理能力的 **Astra** 直接搭建并执行。  
> **管线兼容**：100% 沿用 [33_suspicion_chase_cutscene_art_workflow.md](./33_suspicion_chase_cutscene_art_workflow.md) 的标准工业管线架构，全部脚本、候选原图、5 件增量/派生正式 PNG 成品与 4 张 `1920×1080` 专项对位核验图独立落盘于全新目录 **`怀疑追击镜头优化/`**（含 0 字节 `.gdignore` 隔离），对历史 `怀疑追击过场/` 与 `assets/` 保持 **0 字节触碰**。  
> **阶段切分**：本方案**仅负责美术工作流搭建、生图/母版像素提取、去背清洗、逐像素硬断言与离线合成预览交付**；Godot 运行时代码、Shader、JSON 配置与 `smoke_test.gd` 接入由配套方案 [39_suspicion_chase_shots_03_05_06_integration_plan.md](./39_suspicion_chase_shots_03_05_06_integration_plan.md) 独立执行。

---

## 〇、硬性只读边界与隔离铁律（违反任一条即整批作废）

1. **历史资产、既有追击包与历史文档 100% SHA256 只读锁死**：
   - 既有 `怀疑追击过场/**`（尤其是受 `smoke_test.gd` `CHASE 02/08` 三方 SHA256 锁定的 `怀疑追击过场/成品/**` 与 `怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json` 共 17 项基线）**绝对只读，严禁写入、覆盖或追加任何文件**；
   - `开场动画/质检/boundary-before.json`（625 项）、`二手商店/质检/boundary-before.json`（3,504 项）、`怀疑追击过场/质检/boundary-before.json`（4,237 项）、既有 `assets/**`（含 `assets/ui/atlas_manifest.json` 及 `assets/ui/suspicion_chase/**` 既有 26 张 PNG）、全部历史美术目录以及 `CodexPlan/01..37`、`CodexPlan/README.md` 全部 **100% 只读零改动**，仅允许作为生图参考或像素配准母版只读读取。
2. **全新隔离目录与无 `patch` 命名规范**：
   - 本次工作流全部文件统一落盘于 `c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\怀疑追击镜头优化\`，开工首步必须创建 **严格为 0 字节的空文件 `怀疑追击镜头优化\.gdignore`**；
   - 5 件正式 PNG 成品统一输出至 `怀疑追击镜头优化/成品/ui/suspicion_chase/{door,climax}/*.png`（镜像未来 `res://assets/ui/suspicion_chase/{door,climax}/*.png`），与既有 26 张追击 PNG 零重名；**任何 PNG 路径与文件名中严禁包含 `patch` 字样**（仅增量清单 `怀疑追击镜头优化/成品/atlas_manifest_patch.json` 除外）。
3. **美术阶段严禁触碰 Godot 工程与存档**：
   - 执行本方案期间严禁修改 `scripts/`、`scenes/`、`data/`、`shaders/`、`tests/`、`project.godot` 或 `user://` 存档；开工生图前先运行 `python 怀疑追击镜头优化/工作流/capture_boundary.py` 固化只读 SHA256 锁，交付前运行 `python 怀疑追击镜头优化/工作流/capture_boundary.py --verify`，出现任意 1 字节漂移立即 `exit 1` 阻断。
4. **多模态审图纪律与全画零文字铁律**：
   - 生图分支调用 **Seedream 5.0 Pro（`seedream-image-v5.0-pro`，`2K`，`count: 4`）**，通过 `candidate_boards.py` 生成 **`≤ 1600px` 的 `2×2` 缩略检视板**审图（严禁将 2K 原图逐张塞入上下文；若云端 `gpt-6.1` 主美节点不可用，在 `README.md` 与 `final-delivery-receipt.json` 如实记录并由 Astra 多模态人工按三维 5 分制评分筛选）；
   - 全部 5 件 PNG 画面内严禁出现任何汉字、字母、数字、伪字涂鸦或水印。

---

## 一、5 件增量/派生美术资产解决的动画痛点与图层架构

针对镜头三、五、六依靠纯代码变换无法根治的 4 项物理遮挡与造型缺陷，精准补齐 **5 件** 32-bit RGBA 资产：

```text
【痛点 1：镜 3 (5.56–6.08s) 平摊推门手无法包住门闩拨柄】
  └─ 产出同袖口、同腕轴 (456, 220) 的 9 岁智勇右手半握双层夹心组：
     Z_Bolt_1: SC_OPT_02 sc_child_hand_right_grip_back.png  (960×600, 掌心暗部与拇指虎口后衬层)
     Z_Bolt_2: [既有]    sc_iron_bolt_handle.png            (金属扁铁拨柄本体：横推 +56px → 下扣 76°)
     Z_Bolt_3: SC_OPT_01 sc_child_hand_right_grip_front.png (960×600, 弯曲四指与泛白指节前包握层)

【痛点 2：镜 5A (11.85–12.12s) 与镜 6 破洞内死黑一片、缺乏 4.5cm 实木门板断面厚度】
  └─ 产出基于 sc_bedroom_door_cracked_fg.png 裂口轮廓向洞内延伸的实木劈裂内壁层：
     Z_Hole_1: [既有]    zhiyong_home_night.png             (冷灰蓝走廊虚化远景)
     Z_Hole_2: SC_OPT_03 sc_door_crack_inner_wall_bg.png    (2048×1152, 暗褐 4.5cm 门厚内壁，左受微弱暖漫反射/右冷暗)
     Z_Hole_3: [既有]    sc_bedroom_door_cracked_fg.png     (2048×1152, 门面与暖色翻卷断木外沿)

【痛点 3：镜 6 (14.55–17.25s) 父亲扒门手掌根左侧直切断边无法同时实现“断木压腕根 + 手指压门面”】
  └─ 从只读母版 sc_bedroom_door_cracked_fg.png 1:1 原像素提取裂口右缘翻卷尖木刺盖片：
     Z_Hand_1: [既有]    sc_bedroom_door_cracked_fg.png     (底层完整破损门板)
     Z_Hand_2: [既有]    sc_father_hand_pull_axe.png        (左移 18–24px 入洞的父亲扒门大手，掌指扣在右侧门面上)
     Z_Hand_3: SC_OPT_04 sc_door_crack_right_splinter_mask_fg.png (2048×1152, 仅含裂口右壁翻卷尖木刺，0色差压住腕根截断线！)

【痛点 4：镜 6 (14.55–17.25s) 眼窝贴图在眼袋下方骤断入纯黑，眼睛像悬浮在黑洞上】
  └─ 产出与 MotherEyeRig (1024×768) 1:1 同坐标系的极暗鼻梁/右侧颧骨幽微转折衔接层：
     Z_Eye_1:  SC_OPT_05 sc_father_peep_lower_face_bridge.png (1024×768, 仅 y∈[448,748] 极弱鼻梁与面颊暗影转折 L∈[5,22])
     Z_Eye_2:  [既有]    sc_mother_eye_socket_peep.png + 双 18 顶点眼裂独立瞳孔蒙版
```

---

## 二、5 件正式 PNG 硬指标总表与标准目录结构

### 2.1 5 件 32-bit RGBA PNG 硬指标总表

> **全局像素铁律**：全部 5 件成品必须为 **32-bit RGBA PNG（8-bit/channel，`color_type = 6`）**；**`Alpha == 0` 处 `RGB` 严格清零为 `RGBA(0, 0, 0, 0)`**；半透明过渡带亮白光晕像素（`11 <= A <= 229` 且 `luma > 200`）占比 **`< 3.5%`**。

| 资产 ID | 分支 ID (`branch_id`) | 生产模式 | 成品相对路径（`怀疑追击镜头优化/成品/…`） | 目标尺寸 | 对齐母版与逐像素硬断言指标 |
| :-: | :--- | :-: | :--- | :-: | :--- |
| **`SC_OPT_01`** | `sc_child_hand_right_grip_front` | Seedream 2K×4<br>`#0000FF` 底 + 配准 | `ui/suspicion_chase/door/sc_child_hand_right_grip_front.png` | **`960×600`** | **指前包握层**：锚定 `sc_child_hands_door_fg.png` 右半幅 `Rect(960,0,960,600)`；底边 `y = 599` 处条纹袖口水平接触区间与母版右袖口中心偏差 **`≤ 8px`**，袖口内部透明穿孔数 **`== 0`**；手背朝向镜头，弯曲四指位于 `(370..560, 120..280)` 握柄锚区，顶部 `y < 36` 全透明，**严禁画出金属门闩或木门**。 |
| **`SC_OPT_02`** | `sc_child_hand_right_grip_back` | Seedream 同源 /<br>确定性分层派生 | `ui/suspicion_chase/door/sc_child_hand_right_grip_back.png` | **`960×600`** | **掌后虎口衬层**：与 `SC_OPT_01` 严格 `1:1` 像素配准；仅保留拨柄后方的掌心暗影凹窝与大拇指内侧虎口托底结构（`y ∈ [145, 340]`、`x ∈ [355, 545]`），明度较 `SC_OPT_01` 手背压暗 `28%–42%`（模拟贴门背光），叠于 `sc_iron_bolt_handle.png` 下方时无外溢杂边。 |
| **`SC_OPT_03`** | `sc_door_crack_inner_wall_bg` | Seedream 2K×4 纹理 +<br>母版洞腔几何裁剪 | `ui/suspicion_chase/door/sc_door_crack_inner_wall_bg.png` | **`2048×1152`** | **门厚内壁层**：严格对齐 `sc_bedroom_door_cracked_fg.png`（`2048×1152`）；在母版不透明门面区（距洞缘 `> 4px` 处）**100% 透明 `Alpha == 0`**；仅在母版透明裂口内侧形成宽 `14–34px` 的三维斜切厚木断面环，且裂口正中央保留 **`≥ 52%` 原洞口面积** 完全透明（`Alpha == 0`）供走廊与眼睛透出；左壁平均暖度 `R > B`，右壁冷暗 `L ∈ [8, 34]`。 |
| **`SC_OPT_04`** | `sc_door_crack_right_splinter_mask_fg` | **100% 母版原像素提取**<br>（确定性零色差） | `ui/suspicion_chase/door/sc_door_crack_right_splinter_mask_fg.png` | **`2048×1152`** | **裂口右缘尖木刺前景遮罩**：直接从只读 `sc_bedroom_door_cracked_fg.png` 1:1 提取裂口右缘（`x ∈ [1010, 1185], y ∈ [340, 770]`）向洞口突出的翻卷尖木刺带（宽 `18–42px`，右侧向平坦深棕门板在 `5px` 内平滑羽化至 `Alpha = 0`）；**凡 `Alpha == 255` 的像素与母版同坐标 RGB 绝对差值必须 `== 0`**（确保叠回门面 100% 隐形无接缝），母版透明洞腔内 `Alpha == 0`。 |
| **`SC_OPT_05`** | `sc_father_peep_lower_face_bridge` | Seedream 2K×4 +<br>`1024×768` 暗调融合 | `ui/suspicion_chase/climax/sc_father_peep_lower_face_bridge.png` | **`1024×768`** | **眼下面颊/鼻梁幽微衔接层**：与 `sc_mother_eye_socket_peep.png` 共享 `1024×768` `MotherEyeRig` 空间；**上段 `y < 440` 必须 100% 透明 `Alpha == 0`**（零干扰既有双 18 顶点眼裂蒙版）；有效内容位于 `x ∈ [300, 740], y ∈ [445, 745]`，刻画极暗鼻梁下段与右侧颧骨法令纹冷暖微弱转折，非透明像素平均明度 **`L ∈ [5.0, 22.0]`**、峰值明度 **`≤ 46`**（严禁过亮抢走眼睛焦点），四周 `≥ 36px` 边距柔和归零。 |

### 2.2 `怀疑追击镜头优化/` 标准目录结构

```text
c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\怀疑追击镜头优化\
├─ .gdignore                                      # 严格 0 字节空文件：隔离 Godot 资源扫描
├─ README.md                                      # 生产摘要、GPT-6.1 状态、三维评分、成品 SHA256 与边界锁结论
├─ 原图\
│  ├─ sc_child_hand_right_grip_front_candidates\  # 4 张 2K 候选
│  ├─ sc_child_hand_right_grip_back_candidates\   # 4 张 2K 候选（或同源派生母图）
│  ├─ sc_door_crack_inner_wall_bg_candidates\     # 4 张 2K 候选
│  └─ sc_father_peep_lower_face_bridge_candidates\# 4 张 2K 候选
├─ 工作流\
│  ├─ common.py                                   # 路径常量、SHA256 与只读越界护栏 guard()
│  ├─ capture_boundary.py                         # 锁定既有 assets/、怀疑追击过场/、CodexPlan/01..37（支持 --verify）
│  ├─ basemap_sha256_lock.json                    # 只读基线锁快照
│  ├─ generation-briefs-chase-opt.json            # 分支定义、只读参考母版、Prompt 与像素断言阈值
│  ├─ build_artflow.py                            # 生成并校验 suspicion-chase-opt.artflow.json (format_version: 3)
│  ├─ suspicion-chase-opt.artflow.json            # ArtStudio 原生 6 顶层键画布文件
│  ├─ candidate_boards.py                         # 生成 ≤1600px 2×2 候选缩略检视板
│  ├─ postprocess_chase_opt.py                    # 蓝幕去背、条纹袖口填洞、腕轴配准、内壁几何裁剪、右缘木刺1:1无损提取、RGB归零（支持 --self-test）
│  ├─ verify_chase_opt_assets.py                  # 5 件成品逐像素硬断言（支持 --self-test）
│  ├─ composite_opt_previews.py                   # 只读合成 4 张 1920×1080 前后对比与图层咬合核验图
│  └─ final-delivery-receipt.json                 # 交付回执、选中候选、三维评分与权威 SHA256
├─ 成品\
│  ├─ ui\suspicion_chase\door\
│  │  ├─ sc_child_hand_right_grip_front.png       # SC_OPT_01 (960×600 RGBA)
│  │  ├─ sc_child_hand_right_grip_back.png        # SC_OPT_02 (960×600 RGBA)
│  │  ├─ sc_door_crack_inner_wall_bg.png          # SC_OPT_03 (2048×1152 RGBA)
│  │  └─ sc_door_crack_right_splinter_mask_fg.png # SC_OPT_04 (2048×1152 RGBA)
│  ├─ ui\suspicion_chase\climax\
│  │  └─ sc_father_peep_lower_face_bridge.png     # SC_OPT_05 (1024×768 RGBA)
│  └─ atlas_manifest_patch.json                   # 5 件增量清单（严禁拷入 assets/）
└─ 质检\
   ├─ boundary-before.json / boundary-checks.json
   ├─ candidates_<branch_id>.jpg                  # ≤1600px 2×2 候选检视板
   ├─ chase-opt-pixel-checks-ALL.json             # 5 件逐像素质检报告
   ├─ check_01_shot3_bolt_grip_sandwich.jpg       # 1920×1080：镜3横推(5.82s)与下扣(6.08s)三层握柄咬合核验
   ├─ check_02_shot5a_hole_three_layer_depth.jpg  # 1920×1080：镜5A拔斧空洞(11.95s)外沿/内壁/远景三层厚度核验
   ├─ check_03_shot6_wrist_splinter_occlusion.jpg # 1920×1080：镜6(16.40s)左移入洞+尖木刺压腕根前后对比核验
   └─ check_04_shot6_peep_lower_face_bridge.jpg   # 1920×1080：镜6(16.40s)眼下鼻梁/面颊转折消除悬浮黑洞核验
```

---

## 三、生图提示词规范与四大关键后处理算法

### 3.1 全局风格锁（复用 `CodexPlan/33` `S0 / N0`）
- **正向风格锁 `S0`**：`20世纪90年代末（1999年夏）中国老旧国营工厂家属院暗夜悬疑写实半厚涂手绘风格，柔和细腻的油画与水粉交织笔触，轻微胶片颗粒肌理；真实中国成年人与9岁儿童自然写实骨相与皮肤肌理，低饱和暖灰自然肤色；冷靛蓝暗影（#121b26）对比左侧老式钨丝壁灯局域暖黄斜光（#d99b52）。`
- **负向风格锁 `N0`**：`日系二次元，动漫赛璐珞，Q版卡通，塑料3D渲染，成年人粗壮手腕（针对儿童手），夸张鲜红血迹，金属门闩（针对纯手图层），木门背景（针对纯手图层），发光白边，背景投影，背景渐变，可读文字，字母，数字，水印。`

### 3.2 分支 Prompt 与只读参考锚定
1. **`SC_OPT_01`（`sc_child_hand_right_grip_front`）**：
   - **只读参考**：裁切只读副本 `assets/ui/suspicion_chase/door/sc_child_hands_door_fg.png` 右半幅 `Rect(960, 0, 960, 600)`（锁死 9 岁细瘦腕部、米灰 `#dfd3be` × 灰蓝 `#5d6975` 宽横条纹短袖袖口与左暖右冷打光）。
   - **正向 Prompt**：`[S0] 纯平高饱和纯蓝色背景（#0000FF）上的孤立前景道具手势图层。画面下方底边伸出与参考图完全一致的9岁中国小男孩瘦小右前臂与米灰×灰蓝宽横条纹圆领短袖T恤袖口（袖口无缝贴合画布最底边出血）；右手手背朝向镜头，呈紧张用力向下半握、四指弯曲扣住一根看不见的竖向扁铁拨柄的抓握姿态——食指至小指指节弯曲向下包拢、指背骨节因用力微微泛白，左侧腕背受卧室壁灯微弱暖黄掠光，右侧沉入冷靛蓝暗部。关键铁律：手中绝对不要画任何金属门闩、插销或木块，背景为100%均匀纯平#0000FF纯蓝无任何阴影渐变。`
2. **`SC_OPT_02`（`sc_child_hand_right_grip_back`）**：
   - **只读参考**：已选定的 `SC_OPT_01` 原图。
   - **生成/派生方式**：支持以 `SC_OPT_01` 为母版生成同位大拇指虎口内侧与掌心窝暗影衬底，或由 `postprocess_chase_opt.py` 基于 `SC_OPT_01` 的掌根-虎口蒙版向指缝内侧扩展并压暗生成冷暗掌窝底衬，确保与 `SC_OPT_01` 腕部外轮廓零溢出。
3. **`SC_OPT_03`（`sc_door_crack_inner_wall_bg`）**：
   - **只读参考**：`assets/ui/suspicion_chase/door/sc_bedroom_door_cracked_fg.png`。
   - **正向 Prompt / 几何合成**：`[S0] 16:9局部特写，1999年深棕色老旧实木门被利斧劈穿后的4.5厘米厚实木板材劈裂内壁断面纹理，粗糙纵裂的暗褐色陈年松木纤维与参差木茬截面，左侧断面受室内暖黄钨丝壁灯微弱漫反射呈暗暖赭褐色（#3a2314），右侧断面背光沉入深冷暗褐（#161215），中央为深邃纯蓝（#0000FF）镂空通孔。` 随后在 `postprocess_chase_opt.py` 中严格用 `sc_bedroom_door_cracked_fg.png` 的洞腔距离场（Distance Transform）裁剪为紧贴洞缘内侧 `14–34px` 的斜切立体木壁环，保证外圈与原破门 `0px` 溢边、内圈通透露出远景。
4. **`SC_OPT_04`（`sc_door_crack_right_splinter_mask_fg`）**：
   - **确定性母版无损提取算法（不走随机重绘，确保 `0` 色差）**：
     1. 只读载入 `assets/ui/suspicion_chase/door/sc_bedroom_door_cracked_fg.png`（`2048×1152` RGBA），定位中央透明洞腔（`A < 16`）在每一行 `y ∈ [340, 770]` 的右侧洞缘列坐标 `x_rim_right(y)`；
     2. 在 `[x_rim_right(y), x_rim_right(y) + 42]` 区间内，结合木刺高对比暖亮色特征与距洞缘欧氏距离 `d_hole <= 26px`（尖刺突出部放宽至 `42px`）构建右缘翻卷木刺软蒙版 `M(x, y)`：洞缘侧 `100%` 保留母版原 Alpha 与原 RGB，向右侧平坦暗木门板在 `5px` 内 `smoothstep` 衰减至 `0`；
     3. 输出 `RGBA = (mother.R, mother.G, mother.B, round(mother.A * M))`，并对 `A == 0` 强制清零 RGB。由此保证叠在 `CrackedDoorFg` 上时木纹、色温、颗粒 **100% 零接缝**，同时精准遮挡穿洞而出的父亲手腕截断线！
5. **`SC_OPT_05`（`sc_father_peep_lower_face_bridge`）**：
   - **只读参考**：`assets/ui/suspicion_chase/climax/sc_mother_eye_socket_peep.png`（当前正式窥视眼窝母版）、`assets/characters/portraits/heyigang_bust_stern.png`（何一刚鼻梁、法令纹与颧骨骨相）。
   - **正向 Prompt**：`[S0] 纯黑到深暗阴影过渡的4:3超暗调局部面部结构补片（对应门缝后方窥视的中年男人何一刚眼袋以下区域）：上半部分沉入纯黑暗影，中下半部分隐约浮现极其微弱、极低明度的38岁中国男性坚硬鼻梁中下段、右侧颧骨与法令纹的冷暗皮肤体积转折，左侧鼻梁侧缘仅带一丝丝几乎不可见的裂口暖灰微弱反光，绝大部分沉在深冷夜影（#0b0e13）中，绝不喧宾夺主，不包含亮眼珠、无文字。` 后处理将 `y < 440` 全部软裁至 `Alpha = 0`，并将中下段明度线性钳制在 `L ∈ [5, 22]`，外缘平滑羽化透明。

---

## 四、ArtStudio `format_version: 3` 校验与一键启动提示词（直接发给 Astra）

> 复制下方完整指令块发送给 **Astra** 执行阶段一美术工作流搭建与资产交付：

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\38_suspicion_chase_shots_03_05_06_art_workflow.md（并对照根目录 AGENTS.md 与历史基线 CodexPlan/33_suspicion_chase_cutscene_art_workflow.md），在全新独立隔离目录 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\怀疑追击镜头优化\ 中搭建 ArtStudio (format_version: 3) + Seedream 5.0 Pro（2K，每分支 4 候选）+ 本地确定性像素提取与清洗工作流，生产并验收镜头三、五、六动画精修所需的全部 5 件 32-bit RGBA PNG 成品与 4 张 1920×1080 专项咬合核验图。

【硬性边界（违反任一条即失败）】
1. 首步创建 怀疑追击镜头优化\ 及严格为 0 字节的空文件 怀疑追击镜头优化\.gdignore。
2. 绝对只读红线：既有 怀疑追击过场/**（含全部 17 项已锁成品与质检 JSON）、assets/**（含 assets/ui/atlas_manifest.json 与 assets/ui/suspicion_chase/** 既有 26 张 PNG）、开场动画/**、二手商店/**、前端升级/** 等全部历史美术目录以及 CodexPlan/01..37、CodexPlan/README.md 必须 100% 只读零改动！本阶段仅做美术生产，严禁修改 scripts/、scenes/、data/、shaders/、tests/、project.godot 或 user:// 存档。
3. 开工生图前先编写并运行 python 怀疑追击镜头优化/工作流/capture_boundary.py 固化上述全部只读目录与文件的 SHA256 基线；交付前必须运行 python 怀疑追击镜头优化/工作流/capture_boundary.py --verify 确认 0 字节漂移。
4. 任何 PNG 文件名与路径中严禁出现 patch 字样（增量清单 怀疑追击镜头优化/成品/atlas_manifest_patch.json 除外）；全部 5 件 PNG 画内零文字、Alpha==0 处 RGB 严格归零 RGBA(0,0,0,0)、半透明亮白晕边占比 < 3.5%。

【执行步骤】
1. 搭建 怀疑追击镜头优化/工作流/ 全套脚本与画布：
   - common.py、capture_boundary.py、generation-briefs-chase-opt.json、build_artflow.py（产出 6 顶层键 format_version: 3 的 suspicion-chase-opt.artflow.json，透明件标准挂载 5 键 user.muzimi.startup_key 与 5 键 user.muzimi.startup_normalize）、candidate_boards.py、postprocess_chase_opt.py、verify_chase_opt_assets.py、composite_opt_previews.py，先跑通全部 --self-test 并固化 boundary-before.json。
2. 生产并精修 5 件 32-bit RGBA 成品至 怀疑追击镜头优化/成品/ui/suspicion_chase/{door,climax}/：
   - SC_OPT_01 sc_child_hand_right_grip_front.png（960×600，door/）：锚定 sc_child_hands_door_fg.png 右半幅，Seedream 2K×4 #0000FF 纯蓝底生成 9 岁智勇同款米灰×灰蓝条纹短袖右手半握弯曲四指前层（无金属闩柄，底边 y=599 袖口位置与母版偏差 ≤8px，袖口内部 0 透明穿孔，枢轴对齐 (456,220)）；
   - SC_OPT_02 sc_child_hand_right_grip_back.png（960×600，door/）：与 SC_OPT_01 1:1 对齐的掌心暗窝与大拇指虎口后衬层，与 sc_iron_bolt_handle.png 及 SC_OPT_01 构成「掌后 < 金属拨柄 < 指前」三层真实夹心；
   - SC_OPT_03 sc_door_crack_inner_wall_bg.png（2048×1152，door/）：对齐 sc_bedroom_door_cracked_fg.png，仅在裂口内侧生成宽 14–34px 的 4.5cm 暗褐实木劈裂内壁厚度环（左微暖漫反射、右深冷褐，外围不透明门面区 100% Alpha==0，中央保留 ≥52% 洞腔通透）；
   - SC_OPT_04 sc_door_crack_right_splinter_mask_fg.png（2048×1152，door/）：直接从只读母版 sc_bedroom_door_cracked_fg.png 1:1 原像素无损提取裂口右缘（y∈[340,770]）向外突出的翻卷尖木刺盖片（Alpha==255 处与母版 RGB 差值严格 == 0，右侧向门板 5px 内柔化归零，洞腔内 Alpha==0）；
   - SC_OPT_05 sc_father_peep_lower_face_bridge.png（1024×768，climax/）：对齐 MotherEyeRig 空间与 heyigang_bust_stern.png，y<440 严格全透明，y∈[445,745] 补齐极低明度（平均 L∈[5,22]，峰值 ≤46）的鼻梁下段与右侧颧骨幽微转折，消除眼窝下方断入纯黑的悬浮感。
3. 评审、质检与合成预览验收：
   - 运行 candidate_boards.py 生成 ≤1600px 2×2 缩略板完成三维 5 分制选图（单项 ≥4）；
   - 运行 postprocess_chase_opt.py 与 verify_chase_opt_assets.py（必须 exit 0，产出 chase-opt-pixel-checks-ALL.json 与 atlas_manifest_patch.json）；
   - 运行 composite_opt_previews.py 在 怀疑追击镜头优化/质检/ 输出 4 张 1920×1080 核验图（check_01_shot3_bolt_grip_sandwich.jpg 至 check_04_shot6_peep_lower_face_bridge.jpg）并亲自多模态读图复核；
   - 运行 capture_boundary.py --verify 确认既有工程与历史资产 0 字节变化，写入 README.md 与 final-delivery-receipt.json 后汇报 5 件成品的尺寸、透明占比、评分与 SHA256。
```
