# 《十日伯劳记》开场动画分镜脚本与 P0+P1 美术资产生产工作流

> 本文档是可直接启动 **GPT-6.1 主美编排 + Seedream 5.0 Pro（2K，每分支 4 候选）+ 本地节点 `user.muzimi.startup_key` / `user.muzimi.startup_normalize` + 序列帧校准拼表 + 逐像素硬断言 + 分镜合成预览** 工作流的完整指令书，完全沿用 [03_shrike_dynamic_art_workflow.md](./03_shrike_dynamic_art_workflow.md)、[11_death_ending_storyboard_and_art_workflow.md](./11_death_ending_storyboard_and_art_workflow.md) 与 [16_frontend_upgrade_art_workflow.md](./16_frontend_upgrade_art_workflow.md) 的结构与铁律，落地目录严格沿用 `开场/`、`死亡结局/`、`前端升级/` 原生范式（`.gdignore` + `README.md` + `原图/<branch_id>_candidates/` + `工作流/` + `成品/` + `质检/`）。
>
> **生产范围（用户已审核确认决策）** = 开场动画方案中 **`P0`（11 件）+ `P1`（6 件）全部 17 件新增纯美术 PNG 资产四批同步推进**：
>
> | 批次标识 (`--batch`) | 批次内容 | P0 件数 | P1 件数 | 成品合计 |
> | :--- | :--- | :---: | :---: | :---: |
> | **`Batch POV`** (`POV`) | 第一人称主观视角（POV）窗景/床头桌分层 CG 3 + 隔夜未洗牛奶杯碟独立层 1 + 孩童伸手拿杯 4 帧序列 1 | 5 | 0 | **5** |
> | **`Batch FB`** (`FB`) | 昨日二手店“前因后果”闪回画心 3（橱窗驻足 / 磁带机与 `50.00 元` 价签特写 / 翻空裤兜攥宣传单）+ 记忆毛边相纸遮罩框 1 | 3 | 1 | **4** |
> | **`Batch CHR`** (`CHR`) | 主角何智勇 2D 横版端未洗牛奶杯待机/行走精灵表 1 + 床沿起身 6 帧序列 1 + 一家三口对话半身立绘情绪差分 3 | 1 | 4 | **5** |
> | **`Batch UI`** (`UI`) | 隔夜未洗牛奶杯正式道具图标 1 + 手账钢笔淡墨音符贴片 1 + 主线目标开启手账牛皮纸横幅 1 | 2 | 1 | **3** |
> | **全量合计 (`ALL`)** | **四批同步生产，交付至 `开场动画/成品/<镜像 res://assets/ 相对路径>` + `atlas_manifest_patch.json`** | **11** | **6** | **17** |
>
> **非本工作流范围声明（严格遵循用户确认决策）**：对白文本微调（决策 2）、音频资产生产（决策 4）、着色器代码（`.gdshader`）、二周目宿命惊醒简版策略实装（决策 3，待后续接入游戏观察实际效果后再议）以及 Godot 节点/存档/场景代码接入均**不在本文档生产范围**；本工作流只交付 `开场动画/成品/` 中通过像素级硬断言的纯净 PNG 成品与增量补丁清单。

---

## 〇、硬性边界声明（任何一条违反即整批作废）

1. **底图与既有资产 100% SHA256 只读锁死**：16 张世界底图 `assets/scenes/{building_a,building_b,lightrail,stairwell_unit,zhiyong_home,xuya_home,gulin_home,zhang_repair_shop}_{day,night}.png`（`3024×1296`）以及全部既有 `assets/**`、`开场/**`、`死亡结局/**`、`前端升级/**`、`美术/**`、`场景/**`、`角色基础形象/**`、`角色驻场/**`、`智勇Sprite_Sheet/**` 文件**绝对只读**：不修复、不重绘、不涂改、不同名覆盖、不删除、不移动，仅可作为生图参考母版或合成预览底图被**只读加载**。
2. **只生产新图层、只输出至 `开场动画/成品/` 镜像路径**：全部 17 件成品统一落盘在 `开场动画/成品/<去掉 res://assets/ 前缀的相对路径>`；映射到 `res://assets/` 后**不得与任何既有文件同名冲突**，路径中严禁出现 `patch` 等底图修补违规字样（由 `capture_boundary.py --verify` 与 `verify_opening_assets.py` 双重拦截）。
3. **工程代码与数据表零改动**：在美术生产阶段，严禁读取或修改 `scripts/`、`scenes/`、`data/`、`shaders/`、`tests/`、`project.godot`、`assets/ui/atlas_manifest.json`、`CodexPlan/01..22`、`CodexPlan/README.md` 及玩家存档（`user://`）。`OP_UI_01`（`item_milk_cup_unwashed.png`）在 `ui6_items_sheet` `(1184, 1760, 512, 512)` 空槽及开场独立叠层的登记信息，仅以增量补丁 **`开场动画/成品/atlas_manifest_patch.json`** 交付，后续接入阶段再由 Codex 合入。
4. **双重边界门禁**：开工前运行 `python 开场动画/工作流/capture_boundary.py` 固化基线（输出 `开场动画/质检/boundary-before.json` 与 `开场动画/工作流/basemap_sha256_lock.json`）；每批交付前必须运行 `python 开场动画/工作流/capture_boundary.py --verify`，出现任何 1 字节篡改、同名覆盖或违规路径立即 `exit 1` 阻断交付。
5. **GPT-6.1 + Seedream 5.0 Pro + 本地节点如实记录原则**：每条生图分支使用 **Seedream 5.0 Pro（2K，每分支 4 张候选）** 归档原图至 `开场动画/原图/<branch_id>_candidates/`；优先调用本地已安装 ArtStudio 节点 **`user.muzimi.startup_key`** 与 **`user.muzimi.startup_normalize`**（预乘透明度 Lanczos3，透明像素 `RGB` 严格归零 `RGBA(0,0,0,0)`）配合 `postprocess_opening.py`。若云端 **GPT-6.1** 自动主美/评分节点配置不可用，必须在 `开场动画/工作流/final-delivery-receipt.json` 与 `开场动画/README.md` 中如实注明，并由执行助手严格对照第二部分第 6 节三维 5 分制评分表与第 7 节像素断言脚本完成多模态筛选与返修迭代，不得静默跳过筛选；未实际运行 Seedream 的分支不得声称已生成。
6. **零文字与「双轨零错字」铁律**：本工作流不改写任何游戏对白配置；除 `op_fb_cassette_pricetag_closeup`（`OP_FB_02`）中硬卡纸手写价签 **`50.00 元`** 执行第 4.5 节「双轨零错字」本地字体覆写兜底外，其余 16 件资产画内禁止出现可读汉字、字母、数字或 AI 乱码（`ui_main_quest_banner` 中央 `960×120` 文本区必须保持干净浅羊皮纸无字留白，交由 Godot `Label` 渲染）。
7. **上下文与体积纪律**：严禁将 2K 候选原图逐张直接塞入对话上下文；多模态视觉选图一律使用 `python 开场动画/工作流/candidate_boards.py` 生成的 `≤1600px` `2×2` 缩略检视板（`开场动画/质检/candidates_<branch_id>.jpg`），像素指标交由自动化脚本硬断言。

---

# 第一部分：开场动画导演分镜与运行时挂接规格概要

## 一、核心设定绑定与视角转换设计意图

1. **工程真相源严格对齐（`AGENTS.md` / `data/*.json` / `ZhiyongHome.tscn`）**：
   - **主角**：**何智勇**（`he_zhiyong`，男，9 岁，`world_height_px = 282`；清爽短寸黑发、米灰与灰蓝宽横条纹短袖 T 恤、深藏青双白条运动短裤、白帆布球鞋；笔记：*“睡前习惯喝牛奶，最近总觉得很困”*）。
   - **父亲**：**何一刚**（`heyigang`，男，38 岁，小卖部老板，`world_height_px = 368`；背头短黑发、深眼窝重眼袋、浅卡其粗麻暗纹翻领短袖衬衫、深炭灰西裤）。
   - **母亲**：**郑秀秀**（`zhengxiuxiu`，女，36 岁，小卖部老板娘，`world_height_px = 348`；齐肩微卷黑发、米色底淡橙蓝碎花白翻领连衣裙）。
   - **核心道具与经济目标**：**磁带播放器**（`item_cassette_player`，售价 **`50.00` 元**，`tape_target_price = 50.0`）、**二手店磁带宣传单**（`item_cassette_flyer`，位于 `initial_inventory[0]`）、**睡前温牛奶 / 隔夜未洗牛奶杯**（`item_milk_cup` 器型母版：90 年代八角竖棱厚底透明玻璃杯 + 掉瓷白底蓝边老搪瓷小圆碟，与死亡结局首镜 `death_shot1_milk_bedside.png` 形成昼夜同机位宿命镜像）。
   - **空间剖面与动线**：`ZhiyongHome`（`zhiyong_home_day.png`，`3024×1296`）自右向左依次为：**右侧卧室睡眠区**（木窗 `[2669, 423, 174, 363]`、木床 `(2480, 920)`）→ **中右 `S2` 里屋餐厅**（蓝白格桌布方饭桌 `(1720, 920)`）→ **混凝土承重隔墙** → **左侧 `S1` 烟酒副食小卖部**（柜台 `(780, 880)`、外门 `(320, 1060)`）。开场第三幕智勇端着未洗牛奶杯自床边 **`(2380.0, 1098.0)`** 向左稳步走至饭桌前 **`(1880.0, 1098.0)`**。
2. **「第一人称 POV → 2D 建筑横切面」镜头语法**：
   - 第一幕与第三幕前半采用 **9 岁孩童第一人称主观视角（POV）**，逆向调用死亡结局同款 `res://shaders/eyelid_vignette.gdshader`（`openness: 0.0 → 0.36 → 0.14 → 1.0`）惺忪睁眼，透过生锈防盗铁窗凝视架空电线上停驻起飞的红尾伯劳（复用 `shrike_anim_sheet.png`），在日常晨光中暗埋轮回意识伏笔；
   - 第二幕以智勇迎着晨光轻哼旋律作为听觉转场锚点，切入三幅嵌于泛黄毛边相纸框内的二手店闪回画卷，清晰交代**“昨日放学路过铁道口二手店被歌声吸引 → 看清随身听赠磁带一口价 `50.00 元` → 翻空短裤口袋仅剩硬糖分币、攥紧粉红宣传单归家”**的前因后果；
   - 第三幕在第一人称右手端起未洗牛奶杯向上提起的动作中点（`t = 34.3s`），通过 **Match Cut（动作匹配剪辑）** 无缝切入 `ZhiyongHome` `3024×1296` 2D 横切面，端杯走入里屋触发第四幕父母关于“没洗杯子、拒绝白给五十块、诉说老厂与小卖部一毛两毛赚钱不易、约定十天靠自己做零工攒钱”的自动对话，最终在第五幕弹出主线手账横幅、点亮左上 50 格铜尺，不耗格无缝移交 `D1_1`（`07:00-09:00`）自由移动控制权。

---

## 二、五幕 15 镜分镜时间轴与资产挂载总表（基准视口 `1920×1080`，`60 FPS`）

```mermaid
flowchart LR
    A1["第一幕 (0.0s–11.5s)<br/>伴乐惺忪眨眼苏醒 &<br/>第一人称看铁窗外晨景伯劳"] --> A2["第二幕 (11.5s–29.0s)<br/>轻哼旋律转场 &<br/>昨日二手店50元磁带三连闪回"]
    A2 --> A3["第三幕 (29.0s–39.5s)<br/>POV端起隔夜未洗牛奶杯 &<br/>Match Cut切2D横版走入里屋"]
    A3 --> A4["第四幕 (39.5s–55.5s)<br/>父母自动对话：挨训没洗杯<br/>提买磁带遭拒·大人赚钱不易"]
    A4 --> A5["第五幕 (55.5s–60.5s)<br/>主线目标手账横幅确立 &<br/>50元铜尺激活·移交D1_1控制"]
```

| 镜号 | 幕次 | 时长 / 时间码 | 视角与相机参数 | 画面构图与动作要点 | 挂载新增成品（`branch_id`） | 挂载既有只读资产（`res://`） |
| :---: | :---: | :---: | :--- | :--- | :--- | :--- |
| **SHOT_01** | 第一幕 | `3.5s`<br>`00:00.0–00:03.5` | **1st-Person POV**<br>`1920×1080` | 暖黑 `#0e0b09` 中双次惺忪眨眼苏醒，高斯柔焦渐退，显露防盗铁窗晨光轮廓 | `op_pov_window_courtyard_bg`<br>`op_pov_window_ironbars_fg` | `shaders/eyelid_vignette.gdshader`<br>`shaders/gaussian_blur_darken.gdshader` |
| **SHOT_02** | 第一幕 | `4.5s`<br>`00:03.5–00:08.0` | **1st-Person POV**<br>双层 `1.35×` 视差微移 | 9岁坐床低视线（窗台 `Y≈74%`）越过米白棉帘与生锈防盗铁栏望向对面红砖楼、梧桐冠与晨光浮尘 | `op_pov_window_courtyard_bg`<br>`op_pov_window_ironbars_fg` | `assets/scenes/fx/fx_sunbeam_wedge.png`<br>`assets/scenes/fx/fx_dust_mote.png`<br>`shaders/world_sunbeam_sway.gdshader` |
| **SHOT_03** | 第一幕 | `3.5s`<br>`00:08.0–00:11.5` | **1st-Person POV**<br>右上电线微推 `1.00→1.08` | 铁窗格框住右上架空黑电线：红尾伯劳停驻回首，于 `10.1s` 振翅飞向铁道口方向 | `op_pov_window_courtyard_bg`<br>`op_pov_window_ironbars_fg` | `assets/ui/startup/shrike_anim_sheet.png` |
| **SHOT_04** | 第二幕 | `4.0s`<br>`00:11.5–00:15.5` | **1st-Person POV**<br>窗边柔光 + 贴片渐显 | 智勇迎晨光轻哼昨日旋律，窗光斜线上浮现手账钢笔淡墨五线谱与音符贴片，色温渐染怀旧暖褐 | `op_pov_window_courtyard_bg`<br>`op_pov_window_ironbars_fg`<br>`ui_music_hum_notes` *(P1)* | `assets/fonts/SourceHanSerifSC-Medium.otf` |
| **SHOT_05** | 第二幕 | `4.0s`<br>`00:15.5–00:19.5` | **闪回插画 · 中景**<br>缓推 `1.00→1.045` | **【前因】** 昨日傍晚铁道口二手店外，背军绿旧帆布书包的智勇双手贴着橱窗玻璃痴看随身听 | `op_fb_shop_window_attract`<br>`op_fb_memory_vignette_frame` *(P1)* | `assets/scenes/lightrail_day.png` *(考据母版)* |
| **SHOT_06** | 第二幕 | `4.5s`<br>`00:19.5–00:24.0` | **闪回插画 · 微距特写**<br>横摇 `offset.x: +35→-35` | **【经过】** 橱窗内银灰三红三铜键磁带播放器与原声磁带，右移定格手写红字价签 **`一口价：50.00 元`** | `op_fb_cassette_pricetag_closeup`<br>`op_fb_memory_vignette_frame` *(P1)* | `assets/ui/items_formal/item_cassette_player.png` *(1:1器型母版)* |
| **SHOT_07** | 第二幕 | `3.5s`<br>`00:24.0–00:27.5` | **闪回插画 · 斜俯近景**<br>微拉 `1.03→1.00` | **【后果】** 店门台阶下智勇翻出运动短裤空空的白棉布内衬兜（仅硬糖与分币），左手紧攥粉红宣传单 | `op_fb_empty_pocket_sigh`<br>`op_fb_memory_vignette_frame` *(P1)* | `assets/ui/items_formal/item_cassette_flyer.png`<br>`assets/ui/items_formal/item_candy.png` |
| **SHOT_08** | 第二幕 | `1.5s`<br>`00:27.5–00:29.0` | **图形匹配叠化 → POV** | 闪回掌心中的粉红宣传单同区域叠化回今晨床头桌蓝白格布左后侧平摊的同一张宣传单 | `op_fb_empty_pocket_sigh`<br>`op_pov_desk_unwashed_cup_bg` | `assets/ui/items_formal/item_cassette_flyer.png` |
| **SHOT_09** | 第三幕 | `3.0s`<br>`00:29.0–00:32.0` | **1st-Person POV**<br>床头桌微俯（昼夜镜像） | 凝视桌面 `(1060, 560)` 搪瓷碟上隔夜未洗的八角竖棱玻璃空牛奶杯（干奶皮挂壁圈与杯底细微白粉干痕） | `op_pov_desk_unwashed_cup_bg`<br>`op_pov_unwashed_milk_cup_prop` | `assets/ui/death_ending/death_shot1_milk_bedside.png` *(同机位母版)* |
| **SHOT_10** | 第三幕 | `2.5s`<br>`00:32.0–00:34.5` | **1st-Person POV**<br>右下交互手部 `8 fps` | 穿条纹短袖的 9 岁男孩右手伸入（4 帧），Frame 2 拢住杯碟接替隐藏的静态杯层，Frame 3 向上偏左端起 | `op_pov_desk_unwashed_cup_bg`<br>`op_pov_unwashed_milk_cup_prop`<br>`op_pov_hand_reach_grab_sheet` | — |
| **SHOT_11** | 第三幕 | `5.0s`<br>`00:34.5–00:39.5` | **Match Cut → 2D横切面**<br>`zoom: 1.28 → 0.96`<br>`pos: (2240,760)→(1800,680)` | 切入 `ZhiyongHome`：智勇端未洗牛奶杯自右床边 `(2380,1098)` 以 `125px/s` 稳步向左走至饭桌前 `(1880,1098)` | `zhiyong_bed_wakeup` *(P1)*<br>`zhiyong_hold_cup_walk` | `assets/scenes/zhiyong_home_day.png`<br>`assets/characters/idle/zhengxiuxiu_idle.png`<br>`assets/characters/idle/heyigang_idle.png` |
| **SHOT_12** | 第四幕 | `预估 7.0s`<br>`00:39.5–00:46.5` | **2D横切面 + 对话模态**<br>`pos: (1800,680)`, `zoom: 0.96` | 自动触发对话上半场：递上未洗牛奶杯（闪现未洗牛奶杯图标，角色切回空手 `idle`），挨母亲数落后鼓起勇气提买 50 元磁带机 | `item_milk_cup_unwashed`<br>`zhengxiuxiu_bust_weary` *(P1)*<br>`he_zhiyong_bust_plead` *(P1)* | `assets/ui/widgets/dialogue_panel_full.png`<br>`assets/characters/portraits/{zhengxiuxiu,he_zhiyong}_bust.png`<br>`assets/characters/player/zhiyong_side_run.png` |
| **SHOT_13** | 第四幕 | `预估 9.0s`<br>`00:46.5–00:55.5` | **2D横切面 + 对话模态**<br>`pos: (1740,680)`, `zoom: 0.96` | 自动对话下半场：父亲何一刚沉脸驳回，细数老厂不景气与守小卖部一两毛微利艰辛；母亲立下十日做零工自己攒够 50 元之约 | `heyigang_bust_stern` *(P1)*<br>`zhengxiuxiu_bust_weary` *(P1)*<br>`he_zhiyong_bust_plead` *(P1)* | `assets/characters/portraits/heyigang_bust.png`<br>`shaders/portrait_edge_blend.gdshader` |
| **SHOT_14** | 第五幕 | `3.5s`<br>`00:55.5–00:59.0` | **2D横切面 + 任务横幅**<br>`zoom: 0.96 → 0.833333`<br>`pos → (1872,648)` | 何一刚归位小卖部 `(1020,1096)` 挂零工签，郑秀秀归位 `(2100,1096)`；中上方 `Rect2(360,168,1200,160)` 弹出主线目标手账横幅，激活左上 50 元铜尺与日记本红签 | `ui_main_quest_banner` | `assets/ui/retro_pack/banner_clue_prompt.png` *(回退)*<br>`assets/ui/widgets/hud_progress_bar_empty.png`<br>`assets/ui/retro_pack/badge_alert_bookmark.png`<br>`assets/ui/world_prompts/marker_npc_task_clip.png` |
| **SHOT_15** | 第五幕 | `1.5s`<br>`00:59.0–01:00.5` | **标准 2D 实机视角**<br>`zoom = 0.833333`<br>`pos = (1872,648)` | 浮现 `智勇家 · 里屋 · 07:00-09:00` 牛皮纸地点印记，不消耗时段（剩余自由格 `49/49`），无缝解锁 `PlayerZhiyong` 自由移动 | — | `assets/ui/world_prompts/tag_hotspot_kraft_9slice.png`<br>`assets/ui/atlas_slices/ui5/{hud_tear_calendar_card,hud_todo_ruled_slip}.png` |

---

# 第二部分：GPT-6.1 + Seedream 5.0 Pro 美术资产产出工作流（可执行核心）

## 一、工作流一键启动指令（直接复制或随本文档一起提交）

### 1.1 全量同步启动（`Batch POV → Batch FB → Batch CHR → Batch UI`，P0+P1 共 17 件一次推进交付）

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\23_opening_cutscene_storyboard_and_art_workflow.md 第二部分中的全部生产、后处理与验收规范，通过 GPT-6.1 + Seedream 5.0 Pro 工作流为《十日伯劳记》开场动画同步生产 P0（11 件）+ P1（6 件）全部 17 件纯美术 PNG 资产，按 Batch POV → Batch FB → Batch CHR → Batch UI 的顺序推进，并交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\开场动画\：

硬性边界与要求：
1. 开工前先运行 python 开场动画/工作流/capture_boundary.py 固化 SHA256 只读基线；每批交付前必须运行 python 开场动画/工作流/capture_boundary.py --verify，失败（exit 1）即停止交付并报告。
2. 16 张世界底图 assets/scenes/*_{day,night}.png 与全部既有 assets/**、开场/**、死亡结局/**、前端升级/**、美术/** 文件 100% 只读零改动；严禁读取或修改 scripts/ scenes/ data/ shaders/ tests/ project.godot、assets/ui/atlas_manifest.json 与 user:// 存档；本轮不生产音频、Shader 或对白配置。
3. 每条生图分支使用 Seedream 5.0 Pro（2K，每分支 4 张候选），原图归档至 开场动画/原图/<branch_id>_candidates/；优先调用本地已安装节点 user.muzimi.startup_key 与 user.muzimi.startup_normalize 完成去背、色溢消除与预乘 Lanczos3 尺寸规范化（确保所有 Alpha==0 透明像素 RGB 严格归零 RGBA(0,0,0,0)），并运行 python 开场动画/工作流/postprocess_opening.py 完成内窗镂空、3 张多帧精灵表基线对齐拼表、50.00 元价签零错字校验兜底及增量清单生成。
4. 若云端 GPT-6.1 自动主美/评分节点配置不可用，请在开场动画/README.md 与 开场动画/工作流/final-delivery-receipt.json 中如实说明，使用 python 开场动画/工作流/candidate_boards.py 生成 ≤1600px 的 2×2 缩略检视板（严禁将 2K 原图逐张读入上下文），严格对照第二部分第 6 节三维 5 分制评分表与第 7 节像素断言完成多模态筛选与返修迭代，不得静默跳过筛选。
5. 全部 17 件成品输出至 开场动画/成品/ 下的镜像路径（ui/opening_cutscene/…、characters/player/…、characters/portraits/…、ui/items_formal/…）及 开场动画/成品/atlas_manifest_patch.json；每批运行 python 开场动画/工作流/verify_opening_assets.py --batch <POV|FB|CHR|UI> 及最终 --batch ALL，全部断言通过（exit 0）后运行 python 开场动画/工作流/composite_previews.py 在 开场动画/质检/ 输出 5 张分镜合成预览图（preview_opening_01..05.jpg），最后运行 capture_boundary.py --verify 并汇报 17 件成品的尺寸、透明占比与 SHA256。
```

### 1.2 单批启动（只执行某一批时，将上段指令中的“按 Batch POV → Batch FB → Batch CHR → Batch UI 的顺序推进”替换为下列之一）

- `仅生产 Batch POV（第一人称主观视角 5 件 P0：窗外晨景底图、防盗铁窗前景、晨间床头桌底图、独立未洗牛奶杯碟、伸手拿杯 4 帧序列）并运行 verify_opening_assets.py --batch POV`
- `仅生产 Batch FB（昨日二手店闪回 4 件［3 P0 + 1 P1］：橱窗驻足、磁带机与 50.00 元价签特写、翻空裤兜攥宣传单、记忆泛黄毛边相纸遮罩框）并运行 verify_opening_assets.py --batch FB`
- `仅生产 Batch CHR（2D 横版角色与立绘 5 件［1 P0 + 4 P1］：端未洗牛奶杯待机/侧走精灵表、床沿起身 6 帧表、何智勇/何一刚/郑秀秀对话半身立绘情绪差分）并运行 verify_opening_assets.py --batch CHR`
- `仅生产 Batch UI（道具与 UI 贴件 3 件［2 P0 + 1 P1］：隔夜未洗牛奶杯正式道具图标、手账钢笔淡墨音符贴片、主线目标开启牛皮纸横幅）并运行 verify_opening_assets.py --batch UI`

---

## 二、17 件交付物硬指标总表（输出至 `开场动画/成品/`，镜像未来 `res://assets/` 路径）

> 成品路径 `开场动画/成品/<rel>` 在后续工程接入阶段可直接 1:1 复制为 `res://assets/<rel>`。所有含透明通道的成品均为 **32-bit RGBA PNG，且 `Alpha == 0` 处 `RGB` 严格归零 `RGBA(0, 0, 0, 0)`**；所有满幅不透明底图/插画统一输出 32-bit RGBA（`all(Alpha == 255)`）或 24-bit RGB PNG。

### 2.1 四批次 17 件成品规格总表

| 批次 | 资产 ID | 分支 ID (`branch_id`) | 优先级 | 成品相对路径（`开场动画/成品/…`） | 目标尺寸 | 网格 / 九宫格 | 透明通道与核心内容硬约束 |
| :-: | :-: | :--- | :-: | :--- | :-: | :-: | :--- |
| **POV** | `OP_POV_01` | `op_pov_window_courtyard_bg` | **P0** | `ui/opening_cutscene/pov/op_pov_window_courtyard_bg.png` | `2048×1152` | 1:1 出血 | **满幅不透明**（`Alpha=255`）：窗外老厂家属院红砖白瓷砖楼、梧桐冠、右上架空黑电线（无鸟），**不含室内窗框铁栏** |
| **POV** | `OP_POV_02` | `op_pov_window_ironbars_fg` | **P0** | `ui/opening_cutscene/pov/op_pov_window_ironbars_fg.png` | `2048×1152` | 1:1 出血 | **32-bit RGBA**：9岁低视线（窗台 `Y≈74%`）暗室内墙、木窗框、`#f4e4c1` 米白粗棉窗帘（保持不透明）、生锈防盗铁栏；**铁栏间窗格完全镂空透明** |
| **POV** | `OP_POV_03` | `op_pov_desk_unwashed_cup_bg` | **P0** | `ui/opening_cutscene/pov/op_pov_desk_unwashed_cup_bg.png` | `2048×1152` | 1:1 出血 | **满幅不透明**（`Alpha=255`）：镜像 `death_shot1_milk_bedside.png` 晨光版蓝白格桌布木桌，左后摊放粉红宣传单与作业本，**右侧 `(1060,560)` 严格空出无杯碟** |
| **POV** | `OP_POV_04` | `op_pov_unwashed_milk_cup_prop` | **P0** | `ui/opening_cutscene/pov/op_pov_unwashed_milk_cup_prop.png` | `512×512` | 1:1 居中 | **32-bit RGBA**（四边边距 `≥24px`）：隔夜未洗八角竖棱玻璃空杯 + 掉瓷白搪瓷碟，干奶皮挂壁圈与杯底细微白粉干痕 |
| **POV** | `OP_POV_05` | `op_pov_hand_reach_grab_sheet` | **P0** | `ui/opening_cutscene/pov/op_pov_hand_reach_grab_sheet.png` | `3840×720` | `4列×1行`<br>单格 `960×720` | **32-bit RGBA**：右下伸入穿条纹 T 恤袖口的 9 岁男孩右手 4 帧序列（伸入→张指→拢杯托碟→端起离桌） |
| **FB** | `OP_FB_01` | `op_fb_shop_window_attract` | **P0** | `ui/opening_cutscene/flashback/op_fb_shop_window_attract.png` | `1600×900` | 1:1 画心 | **满幅不透明**（`Alpha=255`）：昨日傍晚铁道口二手店外，背军绿旧帆布书包的 9 岁智勇双手贴玻璃橱窗痴看随身听 |
| **FB** | `OP_FB_02` | `op_fb_cassette_pricetag_closeup` | **P0** | `ui/opening_cutscene/flashback/op_fb_cassette_pricetag_closeup.png` | `1600×900` | 1:1 画心 | **满幅不透明**（`Alpha=255`）：1:1 对齐 `item_cassette_player.png` 银灰三红三铜键磁带机 + 右侧折角卡纸手写红字 **`50.00 元`**（双轨零错字保障） |
| **FB** | `OP_FB_03` | `op_fb_empty_pocket_sigh` | **P0** | `ui/opening_cutscene/flashback/op_fb_empty_pocket_sigh.png` | `1600×900` | 1:1 画心 | **满幅不透明**（`Alpha=255`）：夕阳店门外智勇翻出藏青短裤空内衬兜（仅玻璃纸水果硬糖与分币），另一手在左中侧紧攥粉红宣传单 |
| **FB** | `OP_FB_04` | `op_fb_memory_vignette_frame` | **P1** | `ui/opening_cutscene/flashback/op_fb_memory_vignette_frame.png` | `1920×1080` | 1:1 遮罩 | **32-bit RGBA**：外围 `#0e0b09` 暖黑暗角 + 泛黄锯齿毛边老相纸框，**中央约 `1560×860` 窗口全透明并带 `40px` 柔化羽化过渡** |
| **CHR** | `OP_CHR_01` | `zhiyong_bed_wakeup` | **P1** | `characters/player/zhiyong_bed_wakeup.png` | `1920×448` | `6列×1行`<br>单格 `320×448` | **32-bit RGBA**：何智勇坐床揉眼→白球鞋踏地→起身站稳 6 帧，头身比与脚底基线对齐 `zhiyong_side_run.png`，**不含木床背景** |
| **CHR** | `OP_CHR_02` | `zhiyong_hold_cup_walk` | **P0** | `characters/player/zhiyong_hold_cup_walk.png` | `2560×896` | `8列×2行`<br>单格 `320×448` | **32-bit RGBA**：与 `zhiyong_side_run.png` 100% 同构；行 0 列 `0..5` 双手端未洗牛奶杯待机 6 帧，**行 0 列 `6..7` 强制 `RGBA(0,0,0,0)`**；行 1 列 `0..7` 端杯侧向稳步慢走 8 帧 |
| **CHR** | `OP_CHR_03` | `he_zhiyong_bust_plead` | **P1** | `characters/portraits/he_zhiyong_bust_plead.png` | `1024×1024` | 1:1 立绘 | **32-bit RGBA**：与 `he_zhiyong_bust.png` 肩颈衣褶零位移同构，重绘为眉微扬、眸发亮的期盼央求借钱神态 |
| **CHR** | `OP_CHR_04` | `heyigang_bust_stern` | **P1** | `characters/portraits/heyigang_bust_stern.png` | `1024×1024` | 1:1 立绘 | **32-bit RGBA**：与父亲何一刚 `heyigang_bust.png`（浅卡其粗麻衬衫）同构，重绘为川字眉深锁、沉脸训斥算账神态 |
| **CHR** | `OP_CHR_05` | `zhengxiuxiu_bust_weary` | **P1** | `characters/portraits/zhengxiuxiu_bust_weary.png` | `1024×1024` | 1:1 立绘 | **32-bit RGBA**：与母亲郑秀秀 `zhengxiuxiu_bust.png`（米色碎花白领连衣裙）同构，重绘为无奈叹气接杯、温和劝导神态 |
| **UI** | `OP_UI_01` | `item_milk_cup_unwashed` | **P0** | `ui/items_formal/item_milk_cup_unwashed.png` | `512×512` | 1:1 图标 | **32-bit RGBA**（四边边距 `≥32px`）：与 `item_milk_cup.png` 1:1 同器型同视角，改为空杯挂壁干奶圈与杯底细微白粉颗粒 |
| **UI** | `OP_UI_02` | `ui_music_hum_notes` | **P1** | `ui/opening_cutscene/ui_music_hum_notes.png` | `512×256` | 1:1 贴片 | **32-bit RGBA**（四边边距 `≥16px`）：无纸底板，纯 90 年代深褐钢笔手绘五线谱细墨丝与 4 枚跳动音符 + 柔金微晕 |
| **UI** | `OP_UI_03` | `ui_main_quest_banner` | **P0** | `ui/opening_cutscene/ui_main_quest_banner.png` | `1200×160` | 九宫格<br>`64,24,64,24` | **32-bit RGBA**（四边边距 `≥6px`）：撕边做旧牛皮纸叠浅羊皮横线纸条 + 左侧黄铜回形针红线头；**中央 `960×120` 绝对空白无字** |

### 2.2 增量清单与回执交付物（不改工程既有 JSON）

1. **`开场动画/成品/atlas_manifest_patch.json`**：
   - 记录独立过场图层组 `"opening_cutscene_assets"`（包含 `ui/opening_cutscene/**` 与新增角色/立绘条目的 `output`、`x:0, y:0, w, h`、`nine_patch_margins`、`alpha_clean_threshold: 0.02`、`sha256`）；
   - 记录 `"ui6_items_sheet_append"` 增量切片条目：`output: "res://assets/ui/items_formal/item_milk_cup_unwashed.png"`，预定目标空槽 `x: 1184, y: 1760, w: 512, h: 512`（对应现有 `ui6_items_sheet.png` 第 4 行第 3 格未占用空位），**绝不直接改写 `assets/ui/atlas_manifest.json` 或 `美术/美术/ui6_items_sheet.png`**。
2. **`开场动画/工作流/final-delivery-receipt.json`**：
   - 按 `Batch POV / FB / CHR / UI` 如实记录 17 条主分支（及序列帧子分支）的 Seedream 运行回执、候选评分、选中候选序号、本地节点与 `postprocess_opening.py` 参数、成品 SHA256、以及 GPT-6.1 节点可用性与人工多模态验收说明。

---

## 三、`开场动画/` 标准目录结构约定（沿用 `开场/`、`死亡结局/`、`前端升级/` 范式）

```text
c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\开场动画\
├─ .gdignore                                  # 空文件：隔离 Godot 资源扫描器，防止污染工程导入
├─ README.md                                  # 四批 P0+P1 共 17 件进度、运行命令、GPT-6.1 节点状态、SHA256 边界锁说明
├─ 原图\
│  ├─ op_pov_window_courtyard_bg_candidates\  # 每分支 4 张 Seedream 5.0 Pro 2K 候选原图（共 17 个主分支候选目录；
│  ├─ op_pov_window_ironbars_fg_candidates\   #   3 项多帧序列同时支持关键帧子分支候选目录，如
│  ├─ op_pov_desk_unwashed_cup_bg_candidates\ #   op_pov_hand_reach_grab_f0..f3_candidates /
│  ├─ op_pov_unwashed_milk_cup_prop_candidates\ # zhiyong_hold_cup_idle_candidates & zhiyong_hold_cup_walk_candidates）
│  ├─ op_pov_hand_reach_grab_sheet_candidates\
│  ├─ op_fb_shop_window_attract_candidates\
│  ├─ op_fb_cassette_pricetag_closeup_candidates\
│  ├─ op_fb_empty_pocket_sigh_candidates\
│  ├─ op_fb_memory_vignette_frame_candidates\
│  ├─ zhiyong_bed_wakeup_candidates\
│  ├─ zhiyong_hold_cup_walk_candidates\
│  ├─ he_zhiyong_bust_plead_candidates\
│  ├─ heyigang_bust_stern_candidates\
│  ├─ zhengxiuxiu_bust_weary_candidates\
│  ├─ item_milk_cup_unwashed_candidates\
│  ├─ ui_music_hum_notes_candidates\
│  └─ ui_main_quest_banner_candidates\
├─ 工作流\
│  ├─ opening-cutscene.artflow.json           # format_version: 3 原生画布（参考图 → GPT-6.1 → Seedream 5.0 Pro → startup_key → startup_normalize → 导出）
│  ├─ build_artflow.py                        # 确定性构建与校验 opening-cutscene.artflow.json
│  ├─ generation-briefs-opening.json          # 17 项 P0+P1 分支元数据、2K 比例、只读参考图、提示词、节点参数与断言阈值注册表
│  ├─ capture_boundary.py                     # Stage 0：16 张底图 + 全部既有资产 SHA256 只读锁与工程目录快照（支持 --verify 阻断）
│  ├─ basemap_sha256_lock.json                # capture_boundary.py 导出的扁平 SHA256 锁文件
│  ├─ candidate_boards.py                     # 将 4 张 2K 候选拼为 ≤1600px 2×2 检视板（严禁 2K 原图直塞上下文）
│  ├─ postprocess_opening.py                  # 内窗镂空/窗帘保护、3 张序列帧脚底基线校准拼表、50.00 元零错字兜底、RGB归零与补丁清单生成（支持 --self-test）
│  ├─ verify_opening_assets.py                # Step 4 逐资产像素级硬断言（支持 --batch ALL|POV|FB|CHR|UI 与 --self-test，缺图/不达标 exit 1）
│  ├─ composite_previews.py                   # Step 5 只读合成 5 张分镜验收预览图（支持 --self-test）
│  └─ final-delivery-receipt.json             # 生产执行期生成的选图评分与 SHA256 交付回执
├─ 成品\
│  ├─ ui\opening_cutscene\pov\                # OP_POV_01 ~ OP_POV_05 (5 件)
│  ├─ ui\opening_cutscene\flashback\          # OP_FB_01 ~ OP_FB_04 (4 件)
│  ├─ ui\opening_cutscene\                    # OP_UI_02, OP_UI_03 (2 件)
│  ├─ ui\items_formal\                        # OP_UI_01 item_milk_cup_unwashed.png (1 件)
│  ├─ characters\player\                      # OP_CHR_01, OP_CHR_02 (2 件)
│  ├─ characters\portraits\                   # OP_CHR_03 ~ OP_CHR_05 (3 件)
│  └─ atlas_manifest_patch.json               # 增量图集清单补丁
└─ 质检\
   ├─ boundary-before.json / boundary-checks.json
   ├─ opening-pixel-checks-{POV,FB,CHR,UI,ALL}.json
   ├─ candidates_<branch_id>.jpg              # 2×2 候选缩略检视板（≤1600px）
   ├─ preview_opening_01_pov_window_shrike.jpg
   ├─ preview_opening_02_flashback_50yuan.jpg
   ├─ preview_opening_03_pov_milk_grab.jpg
   ├─ preview_opening_04_home_walk_dialogue.jpg
   └─ preview_opening_05_quest_banner_hud.jpg
```

---

## 四、统一风格锁、正交抠图底色、序列帧组装与双轨零错字协议

### 4.1 全局风格锁 `S0` 与通用负向锁 `N0`（所有分支强制拼接）

- **全局正向风格锁 `S0`（写入每条正向提示词首句）**：
  `20世纪90年代末（1999年夏）中国老旧国营工厂家属院写实怀旧半厚涂手绘风格，融合复古悬疑物证手账质感；柔和细腻的油画与水粉交织笔触，保留轻微胶片与旧纸张颗粒肌理；真实中国儿童与成年人自然写实头身比例与五官骨相，低饱和暖灰自然肤色；光影克制深邃，低饱和暖赭、米灰与深褐暗部色调。`
- **全局通用负向 `N0`（写入每条负向提示词末尾）**：
  `日系二次元，动漫赛璐珞平涂，夸张动漫大眼，Q版三头身，卡通描边，霓虹赛博朋克，扁平现代极简矢量，Material Design，科技感毛玻璃UI，塑料感3D渲染，现代带把陶瓷马克杯，现代智能手机，欧美网红脸，伪汉字乱码，水印，签名，网格线，分格边框，背景渐变，背景纹理，背景投射阴影。`

### 4.2 正交抠图底色与本地节点模式选型（基于 `user.muzimi.startup_key` 源码级适配）

| 抠图底色 | 本地节点与补充管线 | 本工作流适用分支 | 关键色彩防误抠纪律 |
| :--- | :--- | :--- | :--- |
| **无抠图（满幅不透明）** | 不走 `startup_key`，直接走 `startup_normalize(..., padding=0, fit="canvas")` + 强制 `Alpha=255` | `op_pov_window_courtyard_bg`、`op_pov_desk_unwashed_cup_bg`、`op_fb_shop_window_attract`、`op_fb_cassette_pricetag_closeup`、`op_fb_empty_pocket_sigh`（共 5 件） | 四边满幅构图，严禁出现黑边、白框或相纸外框 |
| **纯平哑光深石板蓝 `#183446`** | `user.muzimi.startup_key(mode="blue", despill=true)` → `postprocess_opening.py` 去白/蓝噪 Defringe | `op_pov_unwashed_milk_cup_prop`、`op_pov_hand_reach_grab_sheet`、`zhiyong_bed_wakeup`、`zhiyong_hold_cup_walk`、`he_zhiyong_bust_plead`、`heyigang_bust_stern`、`zhengxiuxiu_bust_weary`、`item_milk_cup_unwashed`、`ui_main_quest_banner`（共 9 件） | `R >= B-2` 的暖色肤色、白帆布鞋、白搪瓷碟、干奶渍、牛皮纸完整保留不透明；智勇藏青短裤 `#232d3b` 须偏深炭黑藏青（保持低色度暗部），防止与 `#183446` 粘连 |
| **纯平亮灰白 `#F4F4F4`（淡墨提线）** | `user.muzimi.startup_key(mode="light", despill=true)` | `ui_music_hum_notes`（1 件） | 线性提取 `#3b2e23` 钢笔深褐细墨丝与 `#e8c07d` 柔金边晕半透明层次 |
| **外框包边型内窗抠像特例** | `postprocess_opening.py` 内部 `17×17` 网格探针采样 + 窄带色差保护 | ① `op_pov_window_ironbars_fg`（外圈暗墙 `#2d231c`，窗格填 `#F4F4F4`）<br>② `op_fb_memory_vignette_frame`（外圈暖黑 `#0e0b09` + 相纸框，中央窗填 `#183446`） | **重要机制**：这两件资产四角被不透明暗墙/暖黑暗角占据，传统四角采样会采错背景色！`postprocess_opening.py` 自动从中央窗格采样 `#F4F4F4` / `#183446`：对 `op_pov_window_ironbars_fg` 采用窄带欧氏色差（`dist <= 14 -> alpha=0`、`dist >= 36 -> alpha=255`），确保 `dist ≈ 53.5` 的 **`#f4e4c1` 米白粗棉窗帘 100% 不透明**而铁栏缝隙完全镂空；对 `op_fb_memory_vignette_frame` 挖空中央 `1560×860` 窗口并生成 `40px` 平滑内缘羽化 |

### 4.3 三项多帧序列帧校准组装协议（传承 `03_shrike_dynamic_art_workflow.md` 动态伯劳管线）

为彻底杜绝 AI 直接生整张大图时常见的“帧数错乱、角色忽高忽低、脚底滑步、预留空列残留杂色”问题，3 项序列帧在 `postprocess_opening.py` 中强制执行以下确定性切分、枢轴校准与网格组装协议：

1. **`op_pov_hand_reach_grab_sheet.png`（`3840×720` = `4 列 × 1 行`，单格 `960×720`）**：
   - 支持单条 `4` 格横条切分或 `f0..f3` 4 个子分支独立 `4:3` 候选优选组装；
   - 校准锚点：`Frame 2`（拢住杯碟）中的八角玻璃杯+搪瓷碟中心必须精确对齐单格局部坐标 **`(340, 420)`**（使该精灵表挂载于 `1920×1080` 视口右下象限 `Rect2(720, 140, 960, 720)` 时，杯碟中心正好落在屏幕 `(1060, 560)`，与 `SHOT_09` 静态层 `op_pov_unwashed_milk_cup_prop` **0 像素跳帧接力**！）；`Frame 0~3` 右下角袖口贴齐底边/右边出血裁切，无悬空断臂。
2. **`zhiyong_bed_wakeup.png`（`1920×448` = `6 列 × 1 行`，单格 `320×448`）**：
   - 以只读加载的 `assets/characters/player/zhiyong_side_run.png` 第 0 行第 0 帧（`Rect2(0, 0, 320, 448)`）实测头顶 Y 与鞋底接地基线 Y（约 `y = 414`）为唯一黄金标尺；
   - 按连通域切出 6 个独立角色帧（断言组件数 `== 6`），统一等比缩放使站立态（`Frame 4~5`）角色像素高度与 `zhiyong_side_run.png` 误差 `≤ 2px`，并将 `Frame 2~5` 鞋底最低非透明像素精确锁死在同一脚底基线 Y 上（`Frame 0~1` 坐床悬空态脚底高于基线 `18~28px`）。
3. **`zhiyong_hold_cup_walk.png`（`2560×896` = `8 列 × 2 行`，单格 `320×448`）**：
   - 与 `PlayerZhiyong.gd` 的 `_add_animation(frames, ..., 320, 448)` 100% 零改代码兼容；
   - 分两条子序列生产后合并组装：
     - **第 0 行（`idle_cup`，列 `0..5` 共 6 帧，`8 fps`）**：切出 6 个独立捧杯站立帧，躯干水平质心锁死单格 `x = 160`、鞋底锁死标准基线 Y；**第 0 行第 `6`、`7` 列（`Rect2(1920, 0, 640, 448)`）由 `postprocess_opening.py` 强制清零为 `RGBA(0, 0, 0, 0)`**；
     - **第 1 行（`walk_side_cup`，列 `0..7` 共 8 帧，`10 fps`）**：切出 8 个独立端杯侧向稳步慢走帧（面朝右绘制，引擎内向左走自动 `flip_h = true`），躯干质心锁死 `x = 160`、支撑脚落地帧（列 `1`、`5`）鞋底锁死同一基线 Y，确保胸前玻璃杯在 8 帧循环中上下平稳浮动 `≤ 4px`。

### 4.4 立绘情绪差分「躯干零跳位」协议（`OP_CHR_03` ~ `OP_CHR_05`）

- 三张 `1024×1024` 情绪差分立绘（何智勇 `he_zhiyong_bust_plead`、何一刚 `heyigang_bust_stern`、郑秀秀 `zhengxiuxiu_bust_weary`）必须分别以只读工程立绘 `assets/characters/portraits/{he_zhiyong,heyigang,zhengxiuxiu}_bust.png` 作为高权重图生图母版（权重 `0.85~0.88`）；
- `postprocess_opening.py` 自动计算新立绘与原立绘在下半部躯干区域（`y ∈ [620, 980]`）的 Alpha 掩膜交并比（断言 **`IoU >= 0.88`**），必要时在 `≤ 16px` 范围内自动平移配准，确保 `DialogueOverlay` 在基础立绘与情绪差分之间翻页切换时，角色双肩与衣领稳如磐石、绝不闪烁跳位。

### 4.5 「双轨零错字」文字保障协议（`OP_FB_02` `50.00 元` 价签 & `OP_UI_03` 空白横幅）

沿用 `11` 号文档第 3.2 节与 `16` 号文档第 4.7 节成熟机制：
- **`op_fb_cassette_pricetag_closeup.png`（`OP_FB_02`）**：
  - **轨道 A（Seedream 原生直出择优）**：提示词要求右侧折角泛黄硬卡纸物价签上以红蓝圆珠笔端正手写 `一口价：` 与大号 **`50.00 元`**；若候选图数字与汉字笔画 100% 清晰无讹，直接录用；
  - **轨道 B（空白价签卡面抹平 + 本地 `LXGWWenKai-Regular.ttf` 同源圆珠笔做旧叠印，100% 零错字兜底）**：若候选图中银灰磁带播放器与橱窗光影质感极佳，但价签小字出现任何一笔粘连或错讹，`postprocess_opening.py` 支持对价签卡纸内部矩形采样纸色抹平伪字，直接调用只读工程字体 `assets/fonts/LXGWWenKai-Regular.ttf` 按卡纸透视倾角栅格化深蓝圆珠笔眉题 **`九成新随身听（赠磁带）`** 与醒目粗红圆珠笔 **`一口价：50.00 元`**（`#a62621`），叠加轻微纸纤维干擦油墨颗粒与橱窗反光层，确保特写镜头下 **100% 零错别字**。
- **`ui_main_quest_banner.png`（`OP_UI_03`）**：生图与交付阶段**绝对禁止在横幅中央 `960×120` 纸面上生成或合成任何文字**，主标题与副描述完全交由运行时 Godot 字体系统渲染。

---

## 五、Step 1 主美编排 Prompt 与 Step 2 全量 17 项分支生图提示词详表

### 5.1 Step 1：GPT-6.1【主美总监与工作流编排】System Prompt

将下方代码块配置入 `opening-cutscene.artflow.json` 的 `director` 节点，并只读挂载工程基准参考图：
- 空间与街景基准：`assets/scenes/zhiyong_home_day.png`、`assets/scenes/building_a_day.png`、`assets/scenes/lightrail_day.png`
- 昼夜宿命镜像与器物基准：`assets/ui/death_ending/death_shot1_milk_bedside.png`、`assets/ui/items_formal/item_milk_cup.png`、`assets/ui/items_formal/item_cassette_player.png`、`assets/ui/items_formal/item_cassette_flyer.png`、`assets/ui/items_formal/item_candy.png`
- 角色服饰与骨相基准：`assets/characters/player/zhiyong_side_run.png`、`assets/characters/portraits/he_zhiyong_bust.png`、`assets/characters/portraits/heyigang_bust.png`、`assets/characters/portraits/zhengxiuxiu_bust.png`
- 手账纸质基准：`assets/ui/clues_formal/polaroid_frame_clean.png`、`assets/ui/retro_pack/banner_clue_prompt.png`、`assets/ui/atlas_slices/ui5/btn_paper_choice_strip.png`、`assets/ui/atlas_slices/ui5/pin_brass_red_tack.png`

```markdown
你是独立悬疑叙事游戏《十日伯劳记》（TenDayShrike）的主美总监与 AI 生图工作流编排架构师，负责调度 **Seedream 5.0 Pro**（2K，每分支 4 张候选）同步推进开场动画 P0（11 件）+ P1（6 件）共 17 件纯美术 PNG 资产，并对候选图执行严苛的多模态视觉验收与返修路由。

### 1. 项目美学与连续性铁律（违反任一条直接淘汰）
- **时代与笔触**：1999 年夏中国老厂家属院写实怀旧半厚涂手绘（油画/水粉交织笔触 + 轻微胶片/纸张颗粒）× 悬疑物证手账风；严禁日系二次元、Q 版、赛博霓虹、扁平现代 UI、3D 塑料感。
- **角色与核心道具 100% 锁定既有资产**：
  - 9 岁何智勇：清爽短寸黑发、米灰 `#dfd3be` 与灰蓝 `#5d6975` 宽横条纹圆领短袖 T 恤、深藏青双白条运动短裤、白帆布球鞋（严锁 `zhiyong_side_run.png` & `he_zhiyong_bust.png`）；
  - 38 岁父亲何一刚：背头短黑发、重眼袋、浅卡其粗麻翻领短袖衬衫（严锁 `heyigang_bust.png`）；
  - 36 岁母亲郑秀秀：齐肩微卷黑发、米色碎花白翻领连衣裙（严锁 `zhengxiuxiu_bust.png`）；
  - 隔夜未洗牛奶杯：八角竖棱厚底透明玻璃杯 + 掉瓷白底蓝边老搪瓷小圆碟（严禁现代带把马克杯！严锁 `death_shot1_milk_bedside.png` & `item_milk_cup.png`，表现喝空后内壁干奶皮圈与杯底细微白粉干痕）；
  - 磁带播放器：银灰拉丝面板+深灰机身、左三暗红键+右三黄铜键、透明带窗内棕色双齿轮磁带、黑色细线耳塞（严锁 `item_cassette_player.png`）。

### 2. 四批次分支与抠图纯色底刚性分工
- **Batch POV（5 件 P0）**：`op_pov_window_courtyard_bg`（不透明晨院远景，不画窗框）、`op_pov_window_ironbars_fg`（9岁低视线暗墙+`#f4e4c1`米白窗帘+生锈防盗铁栏，铁栏窗格填 `#F4F4F4` 亮底）、`op_pov_desk_unwashed_cup_bg`（镜像 `death_shot1_milk_bedside.png` 晨光木桌，左压宣传单，右空出无杯碟）、`op_pov_unwashed_milk_cup_prop`（`#183446` 蓝底）、`op_pov_hand_reach_grab_sheet`（4 帧伸手端杯，`#183446` 蓝底）。
- **Batch FB（3 P0 + 1 P1）**：`op_fb_shop_window_attract`、`op_fb_cassette_pricetag_closeup`（手写 `50.00 元` 价签）、`op_fb_empty_pocket_sigh`（3 幅满幅不透明 `1600×900` 记忆画心）+ `op_fb_memory_vignette_frame`（外缘 `#0e0b09` 暖黑+泛黄毛边相纸框，中央填 `#183446` 蓝底供羽化挖空）。
- **Batch CHR（1 P0 + 4 P1）**：`zhiyong_bed_wakeup`（6 帧 `320×448`）与 `zhiyong_hold_cup_walk`（行0端杯待机6帧+行1端杯慢走8帧，单格 `320×448`）及三口立绘差分 `he_zhiyong_bust_plead`、`heyigang_bust_stern`、`zhengxiuxiu_bust_weary`（`1024×1024`），全部采用 `#183446` 蓝底。
- **Batch UI（2 P0 + 1 P1）**：`item_milk_cup_unwashed`（`512×512`，`#183446` 蓝底）、`ui_music_hum_notes`（`512×256`，无纸底钢笔墨丝音符，`#F4F4F4` 亮底）、`ui_main_quest_banner`（`1200×160`，中央 `960×120` 空白无字，`#183446` 蓝底）。

### 3. 编排与质检准则
- 严格把关同轨前后依赖：`op_pov_unwashed_milk_cup_prop` 选定后再作为 `op_pov_hand_reach_grab_sheet`（Frame 2/3）的器物垫图；除 `OP_FB_02` 的 `50.00 元` 价签外，其余所有分支出现可读文字一律淘汰（`OP_FB_02` 若仅小字粘连而主体满分，路由至本地 `LXGWWenKai` 零错字覆写管线）。
- 你只负责编排与评审打分，不得声称已生成或已通过像素断言；所有落盘结果以 Seedream 节点与 `verify_opening_assets.py` 实测为准。
```

---

### 5.2 Step 2：Seedream 5.0 Pro 全量 17 项分支专用提示词（2K，每分支 4 候选）

> **统一调用约定**：每条分支在 `generation-briefs-opening.json` 中自动向正向提示词前置 `4.1 全局风格锁 S0`，向负向提示词后置 `4.1 全局通用负向 N0`。所有参考图路径均只读指向工程既有真实文件。

---

#### 【Batch POV · 第一人称主观视角分层 CG 与交互手部（5 件 P0）】

##### 分支 POV-1：`op_pov_window_courtyard_bg`（`OP_POV_01` · P0）— 窗外老厂家属院晨景远中景底图
- **只读参考图绑定**：`assets/scenes/building_a_day.png`（Style & Architecture，`0.45`，锁死红砖与剥落白瓷砖墙面、生锈空调外机、梧桐树冠与清晨暖金斜阳色温）；`assets/scenes/zhiyong_home_day.png`（Spatial，`0.25`，锁死右窗外邻楼距离与光线入射角）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K 约 `2560×1440`），满幅不透明底图（无抠图底）。
- **本地节点与后处理参数**：不走 `startup_key` → `user.muzimi.startup_normalize(width=2048, height=1152, padding=0, fit="canvas")` → `postprocess_opening.py` 锁定 `Alpha == 255`。
- **正向提示词（中文 / English）**：
```text
第一人称主观平视偏微仰8度视角，从一楼房间向室外望去的完整无遮挡老厂家属院清晨院景底图（全画幅均为室外景物，严禁出现近景室内窗框、防盗铁栏、窗帘或室内墙壁）。清晨七点柔和清透的暖金色阳光（#e8c07d）从右上方斜射而下：中远景是对面五层90年代老式砖混家属楼，风化红砖（#a86a52）与局部剥落的白瓷砖外墙、铸铁雨水管、外壳泛黄生锈的老式分体空调外机、伸出阳台的竹竿晾衣架；中近景是葱郁的老梧桐与国槐树冠（#43523d），枝叶边缘透出金色晨光；画面右上象限（横向62%至85%、纵向26%至42%）在清透浅青灰晨空（#c9d7dd）背景下清晰斜拉横跨3至4根细旧黑胶皮架空电线（电线上空净无鸟，留作动态伯劳停驻锚点）；画面左下院角隐约可见石砌旧花坛的一角静谧晨影。
```
```text
Unobstructed first-person eye-level view looking slightly upward (8-degree tilt) out into a 1999 Chinese factory residential courtyard at 7:00 AM (pure exterior background plate filling the entire 16:9 canvas—NO indoor window frame, NO curtains, NO iron bars). Soft golden-ochre morning sunlight (#e8c07d) slanting from upper right onto an opposite 5-story vintage apartment facade of weathered red brick (#a86a52) and peeling white ceramic tiles, cast-iron drainpipes, rusted yellowing split AC outdoor units, and bamboo laundry poles; lush sycamore and locust tree canopies (#43523d) with dappled golden rim light; in the upper-right quadrant (X 62%-85%, Y 26%-42%) against a pale misty morning sky (#c9d7dd), 3-4 thin black rubber overhead utility wires stretch cleanly across with ZERO birds drawn on them; lower-left courtyard corner subtly shows the shaded stone edge of an old raised flowerbed.
```
- **专项负向约束**：`室内窗框，防盗铁栏杆，窗帘，室内墙面，电线上自带飞鸟，现代玻璃幕墙，汽车，人物，正午惨白过曝，` + `N0`

##### 分支 POV-2：`op_pov_window_ironbars_fg`（`OP_POV_02` · P0）— 老木窗框、棉布窗帘与生锈防盗铁窗前景层
- **只读参考图绑定**：`assets/scenes/zhiyong_home_day.png`（Structure，`0.45`，对齐右侧卧室深褐双扇木框窗、半挽米白窗帘与右下角两小盆绿植）；`assets/ui/death_ending/death_shot1_milk_bedside.png`（Structure，`0.45`，对齐窗外焊死的方格圆钢生锈防盗铁栏杆）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），窗格开口内部填充**纯平亮灰白 `#F4F4F4`**。
- **本地节点与后处理参数**：`postprocess_opening.py` 内部网格探针提取 `#F4F4F4` 窄带色差镂空窗格（保护 `dist ≈ 53.5` 的 `#f4e4c1` 米白窗帘 `Alpha=255` 不透明）→ `user.muzimi.startup_normalize(width=2048, height=1152, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
第一人称室内看窗外前景视差框景遮罩层，严格锁定9岁男孩坐在床沿的较低视线高度：旧木与水泥窗台下沿位于画面纵向约74%偏下位置。画面四周外框为斑驳微潮的暗暖褐背光室内水泥内墙（#2d231c）；中央是一扇向内半开的90年代掉漆深褐老式木框窗（#8c623e）；木窗外侧焊死着一排红褐色斑驳生锈的老式方格圆钢防盗铁栏杆（#3a251e），铁杆右侧边缘被晨光勾出细窄暖金高光边（#d8a86c），右上象限两根竖铁栏间距宽敞通透；窗户室内左右两侧挂着半挽起的洗旧泛黄暖米白粗棉布窗帘（#f4e4c1，饱和暖米色调，绝非惨白亮灰），右下窗台角落摆着两小盆简朴的旧瓦盆绿萝与文竹。所有防盗铁栏格之间的窗户开口空隙必须完全填充为均匀纯平、无任何室外楼房树木、无渐变的亮灰白纯色抠图底（#F4F4F4）。
```
```text
First-person POV indoor window foreground parallax frame layer from a 9-year-old boy's low seated eye level (worn wooden windowsill placed low at ~74% vertical height). Outer edges framed by shadowed mottled warm-dark interior concrete wall (#2d231c); a half-open peeling brown wooden casement window (#8c623e) with a welded 1990s rusty reddish-brown square-grid round-bar iron security grille (#3a251e) outside, thin golden morning rim highlights (#d8a86c) on the iron bars and wide open grid spacing in the upper-right; half-tied warm cream-beige coarse cotton curtains (#f4e4c1, distinctly warm cream tint darker/warmer than neutral white) on left and right indoor sides; two small terracotta pots of green pothos on the lower-right sill corner. Every open pane gap between the rusty iron bars MUST be completely empty flat uniform solid matte light-grayish-white keying background (#F4F4F4) with ZERO outdoor scenery or sky gradient.
```
- **专项负向约束**：`窗外楼房，窗外树木天空，纯白雪白窗帘，玻璃风景倒影，欧式雕花铁艺，现代铝合金塑钢窗，` + `N0`

##### 分支 POV-3：`op_pov_desk_unwashed_cup_bg`（`OP_POV_03` · P0）— 清晨床头木桌静物底图（含传单，无杯碟）
- **只读参考图绑定**：`assets/ui/death_ending/death_shot1_milk_bedside.png`（**Img2Img 强锁机位透视母版**，`0.70`，100% 锁定床头老木桌、蓝白细方格棉桌布、左后线圈本与铅笔、右上方壁灯及左后虚焦防盗窗）；`assets/ui/items_formal/item_cassette_flyer.png`（Prop，`0.50`，平摊于桌布左中后侧的粉红油印宣传单）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），满幅不透明底图。
- **本地节点与后处理参数**：不走 `startup_key` → `user.muzimi.startup_normalize(width=2048, height=1152, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
严格镜像对齐参考图 `death_shot1_milk_bedside.png` 机位角度与床头柜透视的清晨昼夜转换重绘底图。保留完全一致的深褐色磨损老木床头柜、铺在桌面上的洗旧蓝白细方格粗棉桌布（#5b738c与#dfd6c5）、左后方虚焦的生锈方格防盗铁窗轮廓以及右上方墙面的老式壁灯（此时壁灯已关闭熄灭）。将光照彻底切换为清晨七点温暖自然晨光：窗外透入浅青晨曦与斜洒在格纹桌布上的暖金色阳光（#f2cfa0）。桌布左中后侧放着翻开的横线线圈本、半截削尖的旧木铅笔，并在旁边显眼平摊着一张折痕明显的浅粉红底暗红褐油印二手店磁带机传单（仅印有复古随身听与磁带单色插图线条及抽象油墨横条，对齐 `item_cassette_flyer.png`，无任何可读文字）。关键硬约束：桌布中心偏右区域（原夜间参考图放牛奶杯与搪瓷碟的位置）必须完全空出，只呈现平整干净的蓝白格纹桌布与自然晨光，严禁在此底图上绘制任何杯子、玻璃器皿或搪瓷碟！
```
```text
Morning daylight mirror-repaint strictly locked to the exact camera angle, perspective, and wooden bedside cabinet of `death_shot1_milk_bedside.png`. Keep the identical dark-brown worn wooden cabinet, faded blue-and-white checkered cotton tablecloth (#5b738c and #dfd6c5), soft out-of-focus rusty iron window bars in upper-left background, and the vintage wall lamp on upper-right (now turned OFF). Replace moonlight night with warm 7:00 AM golden morning sunlight (#f2cfa0) slanting across the cloth. On the left-center cloth lie the open spiral notebook, a short wooden pencil, and a creased pinkish-tan mimeographed flyer showing single-color dark red-brown line-art of a vintage Walkman and cassette tape matching `item_cassette_flyer.png` (abstract print bars only, NO legible text). CRITICAL: the right-center area of the checkered cloth MUST be completely empty bare tablecloth—DO NOT draw any milk glass, cup, or saucer on this base plate!
```
- **专项负向约束**：`桌上有玻璃杯，桌上有搪瓷碟，水杯残影，黑夜月亮，亮灯的壁灯，清晰可读文字，` + `N0`

##### 分支 POV-4：`op_pov_unwashed_milk_cup_prop`（`OP_POV_04` · P0）— 桌面独立层：隔夜未洗牛奶杯与白搪瓷小碟
- **只读参考图绑定**：`assets/ui/death_ending/death_shot1_milk_bedside.png`（局部杯碟机位透视锚点，`0.72`）；`assets/ui/items_formal/item_milk_cup.png`（半厚涂八角玻璃棱与掉瓷白搪瓷碟质感，`0.48`）。
- **Seedream 2K 比例 / 底色**：`1:1`（2K），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="blue", tolerance=26, softness=12, despill=true, min_component_pixels=96)` → `user.muzimi.startup_normalize(width=512, height=512, padding=28, fit="content")` + 外缘 Defringe。
- **正向提示词（中文 / English）**：
```text
1:1正方形第一人称桌面独立道具贴图，透视角度严格对齐 `death_shot1_milk_bedside.png` 中的杯碟机位（平视略微俯约15度，居中孤立，四周留足纯色安全边距）。一只90年代老式透明厚底八角竖棱玻璃杯（下半部八角竖棱压花、上半部圆润光面，无把手）端正立在一只边缘轻微掉瓷露暗褐铁胎（#3b271e）的暖白老搪瓷小圆托盘上（不要蓝色碟边以免抠图误伤，改为暖灰白与暗铁锈磕碰边）。核心状态为“昨晚喝完甜牛奶后隔夜未洗的空杯”：杯内牛奶已喝空，透明玻璃内壁中上部挂着一圈干涸微黄的乳白色奶皮垢圈（#ebe0c7）与两道半干滑落白渍；厚玻璃杯底凹槽内积着极薄一小滩凝结残奶，杯底内沿与碟心隐约粘着几粒极细微未完全化开的白色粉末干痕。清晨暖金色阳光穿透玻璃棱面折射出清亮高光（#fff8eb），碟底仅带极紧贴的一线柔和接触暗影。完全纯平均匀的哑光深石板蓝背景（#183446）。
```
```text
1:1 standalone POV tabletop prop sprite matching the ~15-degree slight high-angle perspective of the glass and saucer in `death_shot1_milk_bedside.png`. A vintage 1990s thick clear octagonal-fluted glass tumbler (NO handle) resting on a small chipped warm-white vintage enamelware round saucer with tiny dark rusty rim chips (#3b271e, avoid bright blue paint on saucer rim). CRITICAL STATE: "overnight unwashed empty milk glass"—drunk empty, featuring a dried yellowish-white crusty milk ring (#ebe0c7) and two faint vertical dried streaks inside the clear glass wall, a tiny congealed milky puddle in the bottom recess, and a few microscopic undissolved white powder grains clinging near the bottom crease. Warm golden morning sunlight refracting cleanly (#fff8eb) with a tight soft contact shadow directly under the saucer base. Isolated on a completely flat uniform matte deep slate-blue background (#183446).
```
- **专项负向约束**：`盛满牛奶，半杯牛奶，冒热气，蓝色搪瓷盘，带把马克杯，人手，格纹桌布背景，` + `N0`

##### 分支 POV-5：`op_pov_hand_reach_grab_sheet`（`OP_POV_05` · P0）— 9 岁男孩右手伸出握住端起牛奶杯 4 帧序列
- **只读参考图绑定**：`assets/characters/portraits/he_zhiyong_bust.png`（锁 9 岁男孩暖灰肤色 `#e6b998` 与米灰 `#dfd3be`/灰蓝 `#5d6975` 宽条纹短袖袖口，`0.55`）+ **分支 POV-4 选定成品 `op_pov_unwashed_milk_cup_prop`**（锁第 2、3 帧手中的未洗玻璃杯碟，`0.70`）。
- **Seedream 2K 比例 / 底色**：支持拆分为 `f0..f3` 4 条 `4:3` 关键帧子分支（或 `16:3` 单行 4 格横条），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：对 4 帧分别执行 `user.muzimi.startup_key(mode="blue", tolerance=26, softness=12, despill=true)` → `postprocess_opening.py` 将每帧规范化至 `960×720`（`Frame 2` 杯碟中心锁死单格 `(340, 420)`，右下袖口贴边裁切）并横向拼合为 **`3840×720`**。
- **逐帧动作与正向提示词（中文 / English）**：
```text
第一人称主观交互手部前景4帧连续动作序列（每帧4:3画幅960×720，横向拼合为3840×720），从每帧右下边缘向左上方伸入一只9岁中国男孩偏瘦纤细、骨相柔和自然的右手与前臂（低饱和暖灰肤色 #e6b998，短指甲干净，严禁成人粗壮青筋手），右下角边缘露出一小截米灰与暖灰褐宽条纹棉T恤短袖袖口：
- 第1帧（f0 伸手入画）：空手无杯，男孩右手刚从右下角伸入画面右下半区，手指自然微张；
- 第2帧（f1 靠近张指）：空手无杯，右手继续向左上方探至画面中偏左，拇指与四指张开呈准备环握杯碟姿态；
- 第3帧（f2 拢住杯碟）：右手在单格左中位置准确环握住参考图 `op_pov_unwashed_milk_cup_prop` 那只挂着干奶圈的八角竖棱空玻璃杯中下部，拇指根与小指自然托住底下的掉瓷白搪瓷小圆碟边缘；
- 第4帧（f3 端起离桌）：右手稳稳端着这只未洗玻璃牛奶杯连同白搪瓷小碟，整体向左上方提起抬高约45像素，杯碟离桌无底影。
清晨暖金阳光从右侧打亮手背与玻璃棱边。背景为完全纯平均匀的哑光深石板蓝（#183446）。
```
```text
4-frame first-person POV foreground right-hand grab sequence (each cell 960x720 4:3, assembled 3840x720), a slender 9-year-old Chinese boy's right hand and forearm (muted warm-gray skin #e6b998, soft child knuckles, glimpse of cream-gray striped cotton T-shirt sleeve cuff at bottom-right border) reaching from bottom-right toward center-left: [Frame 0: empty right hand entering lower-right / Frame 1: empty right hand reaching center-left with fingers open ready to grasp / Frame 2: right hand wrapping around the unwashed empty octagonal glass tumbler with dried white milk ring while supporting the chipped white enamel saucer rim matching `op_pov_unwashed_milk_cup_prop` / Frame 3: right hand lifting both glass and saucer slightly upward and inward toward upper-left]. Warm morning golden rim light on hand back and glass. Flat uniform matte deep slate-blue keying background (#183446).
```
- **专项负向约束**：`左手，双手，成年粗壮大手，畸形多指，悬空断臂（手臂必须延伸出右下边框），满杯牛奶，亮蓝色袖子，` + `N0`

---

#### 【Batch FB · 昨日二手店“前因后果”闪回插画组与记忆相纸框（4 件：3 P0 + 1 P1）】

##### 分支 FB-1：`op_fb_shop_window_attract`（`OP_FB_01` · P0）— 闪回一【前因】：二手店橱窗驻足被吸引
- **只读参考图绑定**：`assets/scenes/lightrail_day.png`（Environment，`0.40`，铁道口红砖墙与傍晚夕照 `#d98a4e`）；`assets/characters/player/zhiyong_side_run.png` + `assets/characters/portraits/he_zhiyong_bust.png`（Character，`0.55`，锁死何智勇发型与条纹 T 恤短裤球鞋）；`assets/ui/items_formal/item_cassette_player.png`（Prop，`0.35`，橱窗正中展示木托上的银灰随身听）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），满幅不透明画心。
- **本地节点与后处理参数**：不走 `startup_key` → `user.muzimi.startup_normalize(width=1600, height=900, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
1999年夏末傍晚（17:30夕阳金橙斜照 #d98a4e）中国老城轻轨铁道口旁的街角二手旧货商店门外中景叙事插画。画面左缘可见老式红砖墙与远处一角黄黑铁道口栏杆光影；画面中右侧是一间充满90年代烟火气的街边旧货铺，掉漆暗墨绿木框大玻璃橱窗（门楣木匾仅做斑驳旧木漆纹理，绝对不写汉字字母），幽暗温暖的橱窗内（#2d332c）陈列着老式双卡收录机、旧台扇、几摞90年代塑料盒装磁带，而橱窗正中央暖黄射灯下的木托上醒目摆着一台银灰色便携磁带随身听（严格对齐 `item_cassette_player.png`）。9岁中国男孩何智勇（清爽短寸黑发，米灰与灰蓝宽横条纹短袖T恤、深藏青双白条运动短裤、白帆布球鞋，肩背一只洗得发白的军绿色旧帆布小学生书包）站在人行道上被歌声吸引——他微踮脚尖前倾，双手手掌贴在橱窗玻璃外，鼻尖几乎贴上玻璃，玻璃微弱反光映出他瞪圆发亮、满怀向往的双眼。
```
```text
June 1999 5:30 PM golden-orange sunset (#d98a4e) narrative medium-shot illustration outside a vintage Chinese street-corner secondhand electronics shop near a tram crossing (`lightrail_day.png` red-brick mood). Peeling dark-green wooden-framed shop display window (weathered blank wooden lintel board with ZERO text); inside the warm dim window (#2d332c) sit a 1990s dual-deck boombox, old desk fan, cassette stacks, and—spotlighted on a central stand—a silver-gray portable Walkman player (`item_cassette_player.png`). Outside on the sidewalk, 9-year-old Chinese boy He Zhiyong (short black crew-cut, cream-gray and slate-blue striped T-shirt, dark navy twin-white-stripe athletic shorts, white canvas sneakers, faded army-green canvas school satchel) leans eagerly forward pressing both small palms against the glass pane, nose nearly touching the window, shining wide eyes reflected faintly in the glass.
```
- **专项负向约束**：`店招伪汉字乱码，现代商场落地玻璃，LED霓虹灯牌，现代双肩尼龙书包，日系校服，` + `N0`

##### 分支 FB-2：`op_fb_cassette_pricetag_closeup`（`OP_FB_02` · P0）— 闪回二【经过】：磁带机与 `50.00 元` 价签特写
- **只读参考图绑定**：`assets/ui/items_formal/item_cassette_player.png`（**1:1 强锁器型母版**，`0.75`，锁死银灰拉丝面板、左三暗红键+右三黄铜键、透明舱窗棕褐磁带与黑细线耳塞）；`assets/ui/overlays/victory_cassette_overlay.png`（Texture，`0.35`）；`assets/ui/items_formal/item_cassette_flyer.png`（Prop，`0.30`）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），满幅不透明画心。
- **本地节点与后处理参数**：`user.muzimi.startup_normalize(width=1600, height=900, padding=0, fit="canvas")` → 人工/多模态核验价签笔画，若存在任何错讹触发 `postprocess_opening.py --fix-pricetag`（轨道 B 本地 `LXGWWenKai-Regular.ttf` 零错字同源圆珠笔叠印 **`一口价：50.00 元`**）。
- **正向提示词（中文 / English）**：
```text
1999年中国二手商店玻璃橱窗内景微距大特写插画，孩童隔窗微俯视角度。暗红陈旧绒布垫上：画面左中侧摆放着一台九成新的90年代便携式磁带随身听（外观结构100%严格复刻参考图 `item_cassette_player.png`：拉丝银灰金属与深炭灰机身、左侧三枚暗红方形机械琴键、右侧三枚黄铜金属琴键、透明亚克力视窗内露出棕色双齿轮磁带、侧面插着一圈黑色细线旧耳塞）；机身旁斜靠着一盘打开透明塑料盒的原声音乐盒式磁带（贴纸仅绘淡雅老槐树与飞鸟复古小画，无文字）及一叠浅粉红油印传单一角。画面右侧焦点处立着一张折角的泛黄硬卡纸物价签（#f0dfc0，带红蓝细线边框），卡纸中央用醒目的粗红圆珠笔清晰端正手写大字：“50.00 元”（或留作干净泛黄空白价签卡面供本地零错字字体叠印）。前景带极淡橱窗玻璃细微划痕反光，半透明映出窗外小男孩渴望凝视的双眸高光。
```
```text
Macro close-up illustration looking through a 1999 Chinese secondhand shop window onto a worn dark-burgundy velvet pad. On the left-center rests a vintage portable Walkman cassette player 100% identical to `item_cassette_player.png` (brushed silver-gray metal faceplates, dark-gray body, 3 dark-red rectangular keys on left + 3 aged brass keys on right, clear window showing brown dual-reel tape, thin black wired vintage earbuds), accompanied by an opened clear cassette case with a wordless tree-and-bird illustrated label and corners of pinkish mimeographed flyers. On the right focal point stands a folded yellowing cardstock price tag (#f0dfc0 with thin red-blue border lines) bearing crystal-clear bold red ballpoint hand-written price "50.00 元". Subtle foreground glass reflection faintly mirroring a 9-year-old boy's yearning eyes.
```
- **专项负向约束**：`CD机，MP3，无线蓝牙耳机，错误价格数字，美元$符号，条形码二维码，伪汉字粘连乱码（除精准 "50.00 元" 外禁止任何杂字）`

##### 分支 FB-3：`op_fb_empty_pocket_sigh`（`OP_FB_03` · P0）— 闪回三【后果】：翻出空裤兜与攥紧宣传单
- **只读参考图绑定**：`assets/characters/player/zhiyong_side_run.png` + `assets/characters/portraits/he_zhiyong_bust.png`（Character，`0.55`）；`assets/ui/items_formal/item_cassette_flyer.png`（Prop，`0.65`，攥在左中侧手中的粉红油印宣传单）；`assets/ui/items_formal/item_candy.png`（Prop，`0.40`，掌心透明玻璃纸水果硬糖）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），满幅不透明画心。
- **本地节点与后处理参数**：不走 `startup_key` → `user.muzimi.startup_normalize(width=1600, height=900, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
1999年夏傍晚暮色中的二手商店水泥台阶门外，斜俯拍近景叙事插画（取景自9岁男孩低垂的短寸头顶至深藏青运动短裤口袋）。暮色街面呈冷灰青暗影（#434e59）与夕阳暖橘轮廓边光（#d99252）。9岁男孩何智勇（穿米灰与灰蓝宽横条纹短袖T恤、深藏青侧双白条运动短裤，肩挂旧军绿帆布书包带）失落地低着头、微微抿紧嘴唇：他用一只手把运动短裤的灰白粗棉内衬口袋整个翻掏到外头——兜里空空如也，摊开的小掌心里只有一颗半透明彩条玻璃纸拧结的水果硬糖（严格对齐 `item_candy.png`）和两枚小小金属铝分币（无字面细节）；而他的另一只手（位于画面偏左中侧以便转场叠化）紧紧攥着一张折痕明显的浅粉红暗红褐油印随身听传单（对齐 `item_cassette_flyer.png` 单色线稿，无文字）。
```
```text
Twilight high-angle medium close-up narrative illustration outside the concrete steps of a 1990s Chinese secondhand shop (framing 9-year-old He Zhiyong from his lowered short-cropped head down to his dark-navy twin-white-stripe athletic shorts). Cool evening street shadow (#434e59) with warm sunset orange rim light (#d99252). Wearing his cream-gray/slate-blue striped T-shirt and canvas satchel strap, Zhiyong purses his lips wistfully: one hand pulls his shorts pocket inside-out exposing empty off-white cotton pocket lining (#dad2c3), holding only a single cellophane-wrapped fruit hard candy (`item_candy.png`) and two tiny blank aluminum coins in his palm; his other hand (positioned left-center) tightly clutches the creased pinkish-tan mimeographed cassette player flyer (`item_cassette_flyer.png`, wordless line-art).
```
- **专项负向约束**：`纸币钞票，大把硬币，牛仔裤，现代塑料包装袋，夸张痛哭流涕，传单上出现可读文字，` + `N0`

##### 分支 FB-4：`op_fb_memory_vignette_frame`（`OP_FB_04` · P1）— 闪回专用记忆泛黄毛边老相纸全屏遮罩框
- **只读参考图绑定**：`assets/ui/clues_formal/polaroid_frame_clean.png` + `assets/ui/boards/card_note_detail.png`（Texture，`0.55`，锁死本项目泛黄旧相纸锯齿毛边、纤维折痕与茶褐污渍质感）。
- **Seedream 2K 比例 / 底色**：`16:9`（2K），中央矩形取景窗填充**纯平哑光深石板蓝 `#183446`**。
- **本地节点与后处理参数**：`postprocess_opening.py` 内部探针识别中央 `#183446` 窗口 → 精确挖空中央 `Rect2(180, 96, 1560, 860)` 为 `Alpha = 0` 并施加 `40px` 余弦柔化内框暗角过渡（外缘四角锁定 `#0e0b09` `Alpha = 255`，底边留宽约 `124px` 托字幕）→ `user.muzimi.startup_normalize(width=1920, height=1080, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
16:9全屏回忆老相纸边框遮罩UI层，90年代冲印毛边相纸与悬疑物证手账质感。画面最外围四周沉入深邃的暗褐暖黑暗角晕影（#0e0b09）；向内围拢一圈泛黄陈旧的90年代手工锯齿毛边冲印相纸边框（#e6d3b0至#cbb389），带有细腻棉纸纤维、轻微卷角折痕与四角浅淡陈年茶褐水渍斑点（#5c4431，对齐 `polaroid_frame_clean.png`），相纸底边略宽（约占画幅高11%）以便承托字幕。正中央占画幅约81%宽、80%高的横长方形画心取景窗必须完全空白，填充为100%纯平、均匀、无渐变、无任何图案文字的哑光深石板蓝纯色块（#183446），供程序羽化挖空。
```
```text
Full-screen 16:9 vintage 1990s memory photo border vignette UI overlay matching `polaroid_frame_clean.png`. Outermost perimeter fades into deep warm-black vignette (#0e0b09); framing the interior is a weathered yellowing deckle-edged photo paper border (#e6d3b0 to #cbb389) with serrated paper fibers, subtle creases, and faint tea-stain spots (#5c4431), slightly wider bottom margin (~11% height) for subtitles. The large central rectangular window (~81% width x 80% height) MUST be a 100% flat, uniform, textureless matte deep slate-blue solid chroma-key block (#183446) with ZERO imagery or text inside.
```
- **专项负向约束**：`中央窗口内有风景人物图案，欧式金雕画框，拍立得底部编号文字，鲜红血泊，` + `N0`

---

#### 【Batch CHR · 2D 横版角色新增序列帧与对话立绘情绪差分（5 件：1 P0 + 4 P1）】

##### 分支 CHR-1：`zhiyong_bed_wakeup`（`OP_CHR_01` · P1）— 主角何智勇 2D 横版“床铺坐起穿鞋离床” 6 帧序列
- **只读参考图绑定**：`assets/characters/player/zhiyong_side_run.png`（**1:1 像素比例与服饰强锁母版**，裁剪单帧 `320×448`，权重 `0.85`）。
- **Seedream 2K 比例 / 底色**：`3:1` 或 `4:1` 单行横向 6 帧条（亦支持 6 张单帧子候选），纯平哑光深石板蓝 **`#183446`**（注意藏青短裤绘为深炭黑藏青 `#1c222b` 并带清晰侧面双白条，严禁偏亮蓝）。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="blue", tolerance=24, softness=10, despill=true, min_component_pixels=64)` → `postprocess_opening.py` 切分 6 个角色连通组件，对照 `zhiyong_side_run.png` 校准身高与脚底基线 Y，贴入 **`1920×448`**（6 列 × `320×448`）。
- **正向提示词（中文 / English）**：
```text
2D横版游戏角色序列帧横向单行素材条，严格等距横向排成1行、共6个独立完整的9岁中国男孩连续起身动作分解帧（彼此留宽阔纯色间隙互不重叠，图内只画男孩本体，绝对不画木床、椅子、被子或地面阴影）。人物头身比、五官发型与服饰100%严格复刻 `zhiyong_side_run.png`：清爽短寸黑发，宽松米灰（#dfd3be）与暖灰蓝（#5d6975）宽横条纹短袖T恤，极深炭黑藏青运动短裤（#1c222b，侧面带两条清晰白竖条），白色老式帆布球鞋，全部微斜侧面朝右：第1帧悬空屈膝半坐微低头单手揉眼；第2帧放手抬头清醒；第3帧双脚白帆布鞋向下踏齐地面基准线、屈膝前倾起身；第4帧双腿蹬直站起；第5帧完全直立站稳；第6帧直立面向右前方、双手微抬至胸前准备接杯。背景为完全纯平均匀的哑光深石板蓝（#183446）。
```
```text
2D side-scrolling character sprite sheet strip, strictly 1 horizontal row of 6 evenly spaced, non-overlapping full-body action frames of 9-year-old Chinese boy He Zhiyong waking and standing up (draw ONLY the boy—NO bed, NO blanket, NO chair, NO ground shadow). Proportions, short black crew-cut, cream-gray (#dfd3be) and muted gray-blue (#5d6975) wide-striped T-shirt, very dark charcoal-navy athletic shorts (#1c222b) with twin white side stripes, and white canvas sneakers 100% locked to `zhiyong_side_run.png`, facing three-quarter right: [Frame 1: seated mid-air knees bent rubbing eyes / Frame 2: lowering hand awake / Frame 3: white sneakers planting onto ground baseline leaning forward / Frame 4: straightening legs rising / Frame 5: standing fully upright / Frame 6: standing steady with hands gently raised to chest level]. Flat uniform matte deep slate-blue background (#183446).
```
- **专项负向约束**：`多于或少于6个人物，分多行排列，带出木床被子家具，赤脚没穿鞋，地面投影，亮蓝色短裤，` + `N0`

##### 分支 CHR-2：`zhiyong_hold_cup_walk`（`OP_CHR_02` · P0）— 主角何智勇“双手端未洗牛奶杯待机 + 侧向稳步行走”精灵表
- **只读参考图绑定**：`assets/characters/player/zhiyong_side_run.png`（**1:1 网格与角色母版**，`0.85`）；`assets/ui/items_formal/item_milk_cup.png`（胸前玻璃杯与白搪瓷小碟参考，`0.45`）。
- **Seedream 2K 比例 / 底色**：按 `03` 动态伯劳成熟模式拆为**两条单行横条子分支**并行生成后拼表：① `zhiyong_hold_cup_idle`（6 帧端杯站立呼吸条，`3:1`）+ ② `zhiyong_hold_cup_walk_row`（8 帧端杯侧向稳步慢走循环条，`4:1`），均采用纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：两行分别执行 `user.muzimi.startup_key(mode="blue", tolerance=24, softness=10, despill=true, min_component_pixels=64)` → `postprocess_opening.py` 分别切出 `6` 帧与 `8` 帧组件，按 `zhiyong_side_run.png` 身高与脚底基线 Y 逐格对齐贴入 **`2560×896`**（`8 列 × 2 行`，单格 `320×448`），并**强制将第 0 行第 `6`、`7` 列（`x: 1920..2559, y: 0..447`）清零为 `RGBA(0, 0, 0, 0)`**。
- **正向提示词（子分支 A 端杯待机 6 帧 & 子分支 B 端杯侧走 8 帧 · 中文 / English）**：
```text
【第0行 · 端杯待机6帧条】：2D横版角色序列帧单行素材条，严格横向等距排开6个独立完整的9岁男孩何智勇端杯站立呼吸帧（外观服饰100%复刻 `zhiyong_side_run.png`：短寸黑发、米灰与暖灰蓝横条纹T恤、极深炭黑藏青双白条短裤 #1c222b、白帆布球鞋）。微斜侧面朝右，双脚并立踩稳同一水平基线，双肘微收、两只小手在胸前小心翼翼捧着一只暖白老搪瓷小圆碟与一只挂有乳白干奶圈及明亮高光边（#fff8eb）的透明玻璃空牛奶杯，6帧呈现极轻微自然的胸腔呼吸循环。互不接触，无地面阴影，纯平哑光深石板蓝底（#183446）。
【第1行 · 端杯侧向稳步慢走8帧条】：2D横版角色序列帧单行素材条，严格横向等距排开8个独立完整的9岁男孩何智勇正侧面朝右“双手端着玻璃牛奶杯与白搪瓷碟小心稳步慢走”完整迈步循环帧（严禁大幅度甩臂奔跑或腾空大劈叉！上身微前倾全程稳稳护住胸前牛奶杯碟，下身做小步幅谨慎交替迈步8帧无缝循环：第1帧右脚跟前落→第2帧右脚踏实→第3帧左腿摆越→第4帧左脚前伸→第5帧左脚跟前落→第6帧左脚踏实→第7帧右腿摆越→第8帧右脚前伸闭环）。纯平哑光深石板蓝底（#183446）。
```
```text
[Row 0 - 6-frame cup-holding idle strip]: 1 horizontal row of 6 evenly spaced full-body frames of 9-year-old He Zhiyong (`zhiyong_side_run.png` exact outfit: short black crew-cut, cream-gray/gray-blue striped T-shirt, very dark charcoal-navy twin-white-stripe shorts #1c222b, white sneakers) standing facing three-quarter right, elbows tucked in, both hands carefully holding a warm-white enamel saucer and clear empty glass milk tumbler (visible dried white milk ring and bright highlight #fff8eb) at chest height, subtle 6-frame breathing loop. Flat uniform matte deep slate-blue background (#183446), NO ground shadow.
[Row 1 - 8-frame cautious cup-carrying side walk strip]: 1 horizontal row of 8 evenly spaced side-profile frames facing right of the exact same boy walking slowly and carefully indoors while holding the milk glass and saucer steady at chest level (IMPORTANT: short-stride cautious walking cycle—DO NOT swing arms or leap like a run! 8-frame seamless left/right step loop: R-heel contact -> R-plant -> L-pass -> L-reach -> L-heel contact -> L-plant -> R-pass -> R-reach). Flat uniform matte deep slate-blue background (#183446), NO ground shadow.
```
- **专项负向约束**：`甩臂奔跑，腾空跳跃，单手拿马克杯，帧数不等于6或8，人物粘连重叠，地面阴影，亮蓝短裤，` + `N0`

##### 分支 CHR-3：`he_zhiyong_bust_plead`（`OP_CHR_03` · P1）— 何智勇对话半身立绘差分：期盼央求态
- **只读参考图绑定**：`assets/characters/portraits/he_zhiyong_bust.png`（**1:1 强锁同构底图**，Img2Img `0.88`，双肩与衣纹零位移）。
- **Seedream 2K 比例 / 底色**：`1:1`（2K），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="blue", tolerance=24, softness=12, despill=true)` → `postprocess_opening.py` 躯干掩膜配准校验（`IoU >= 0.88`）+ 外缘净边 → `user.muzimi.startup_normalize(width=1024, height=1024, padding=0, fit="canvas")`。
- **正向提示词（中文 / English）**：
```text
基于参考图 `he_zhiyong_bust.png` 的严格同机位同构对话半身立绘面部情绪差分（1:1）。100%保留参考图的头部3/4微侧朝向、清爽短寸黑发轮廓、低饱和暖灰肤色（#dba986）、双肩位置以及米灰与暖灰蓝宽横条纹圆领短袖T恤的每一处褶皱光影，严禁移动双肩或改变焦距。仅将原本平静的表情重绘为“小心翼翼期盼央求向爸妈借五十块钱买磁带”的神情：乌黑大眼睛微微睁圆，瞳孔里添入清澈亮晶晶的渴望高光（#fff4e0）；双眉眉心微抬呈轻微讨好企盼弧度；小嘴微张似正小声试探恳求，充满9岁孩童纯真又怕挨训的真实神态。纯平哑光深石板蓝背景（#183446）。
```
```text
Strict Img2Img facial expression variant of `he_zhiyong_bust.png` (1:1). Preserve 100% of the exact head tilt, cropped black crew-cut silhouette, muted warm-gray skin (#dba986), shoulder position, and striped T-shirt folds—ZERO torso shift. Modify ONLY the facial expression to earnest childhood pleading: dark eyes slightly wider with bright hopeful highlights (#fff4e0), inner brows gently raised in timid appeal, lips slightly parted mid-plea. Flat uniform matte deep slate-blue background (#183446).
```
- **专项负向约束**：`肩膀移位，转头改向，抬手入画，动漫星星眼，露齿狂笑，外圈白边，` + `N0`

##### 分支 CHR-4：`heyigang_bust_stern`（`OP_CHR_04` · P1）— 父亲何一刚对话半身立绘差分：皱眉严厉训话态
- **只读参考图绑定**：`assets/characters/portraits/heyigang_bust.png`（**1:1 强锁同构底图**，Img2Img `0.88`，锁定 38 岁父亲何一刚正面构图、重眼袋与浅卡其粗麻翻领短袖衬衫）。
- **Seedream 2K 比例 / 底色**：`1:1`（2K），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：同 CHR-3（`startup_key(mode="blue")` → 躯干配准 `IoU >= 0.88` → `1024×1024`）。
- **正向提示词（中文 / English）**：
```text
基于参考图 `heyigang_bust.png` 的严格同构对话半身立绘面部情绪差分（1:1），38岁中国老厂家属院小卖部老板、父亲何一刚。100%保留参考图的正面头肩构图、背头短黑发、深眼窝重眼袋骨相、以及浅卡其粗麻暗纹翻领短袖衬衫（#b59e82，含纽扣与左胸贴袋）的位置细节，严禁移动双肩。仅将原本闭嘴沉默的神情重绘为“皱眉沉脸严厉训话、细数老厂不景气与小卖部一毛两毛赚钱不易”的威严焦躁态：浓眉向眉心紧锁挤出深川字纹，眼神严厉又透着沉重生计疲惫，下颌紧绷，嘴唇微张正在严肃斥责教育儿子（写实克制，非夸张咆哮）。纯平哑光深石板蓝背景（#183446）。
```
```text
Strict Img2Img facial expression variant of `heyigang_bust.png` (1:1), 38-year-old Chinese father and shopkeeper He Yigang. Preserve 100% of the frontal framing, swept-back short black hair, heavy under-eye bags, and khaki-beige textured collared shirt (#b59e82)—ZERO torso shift. Modify ONLY the face to a stern paternal lecture on livelihood hardship: thick brows tightly knitted with deep vertical frown lines, tired piercing gaze, tense jaw, mouth slightly open mid-scolding (grounded realism, NOT cartoonishly screaming). Flat uniform matte deep slate-blue background (#183446).
```
- **专项负向约束**：`夸张张大嘴怒吼，面目扭曲，衬衫变色改款，肩膀错位，戴眼镜，` + `N0`

##### 分支 CHR-5：`zhengxiuxiu_bust_weary`（`OP_CHR_05` · P1）— 母亲郑秀秀对话半身立绘差分：无奈数落与温言劝导态
- **只读参考图绑定**：`assets/characters/portraits/zhengxiuxiu_bust.png`（**1:1 强锁同构底图**，Img2Img `0.88`，锁定 36 岁母亲郑秀秀齐肩微卷黑发与米色碎花白翻领连衣裙）。
- **Seedream 2K 比例 / 底色**：`1:1`（2K），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：同 CHR-3（`startup_key(mode="blue")` → 发丝净边 + 躯干配准 `IoU >= 0.88` → `1024×1024`）。
- **正向提示词（中文 / English）**：
```text
基于参考图 `zhengxiuxiu_bust.png` 的严格同构对话半身立绘面部情绪差分（1:1），36岁中国小卖部老板娘、母亲郑秀秀。100%保留参考图的3/4微侧头肩构图、齐肩微卷黑发外轮廓、脖颈姿态及米色底淡橙灰碎花白翻领连衣裙（#dfcbb3与#c98872）的位置肌理，严禁移动肩颈。仅将原本闭唇凝视远方的表情重绘为“无奈叹气数落没洗牛奶杯、又苦口婆心温和劝导儿子十天自己做零工攒钱”的神情：眉梢无奈微蹙带着操持家计的倦容，眼神温和疼惜地略微垂视前方孩子，嘴唇自然微启呈轻声叹息叮嘱状态。纯平哑光深石板蓝背景（#183446）。
```
```text
Strict Img2Img facial expression variant of `zhengxiuxiu_bust.png` (1:1), 36-year-old Chinese mother Zheng Xiuxiu. Preserve 100% of the three-quarter head-and-shoulders framing, wavy shoulder-length black hair silhouette, and cream floral white-collared dress (#dfcbb3, #c98872)—ZERO torso shift. Modify ONLY the face to weary yet gentle maternal guidance: brows softly knitted in tired fond exasperation, warm weary eyes looking gently slightly downward toward her child, lips softly parted mid-counsel. Flat uniform matte deep slate-blue background (#183446).
```
- **专项负向约束**：`浓艳口红妆容，凶恶狰狞，大笑，卷发轮廓大变，发丝白边残影，` + `N0`

---

#### 【Batch UI · 道具与 UI 新增图标 / 特写与主线任务横幅（3 件：2 P0 + 1 P1）】

##### 分支 UI-1：`item_milk_cup_unwashed`（`OP_UI_01` · P0）— 正式道具图标：隔夜未洗的牛奶杯
- **只读参考图绑定**：`assets/ui/items_formal/item_milk_cup.png`（**1:1 绝对同源器型母版**，Img2Img `0.85`，与满杯「睡前温牛奶」共享完全同一只微俯 `30°` 八角竖棱玻璃杯与掉瓷白搪瓷小圆碟）；`assets/ui/death_ending/death_shot1_milk_bedside.png`（奶渍参考，`0.30`）。
- **Seedream 2K 比例 / 底色**：`1:1`（2K），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="blue", tolerance=26, softness=12, despill=true, min_component_pixels=96)` → `user.muzimi.startup_normalize(width=512, height=512, padding=36, fit="content")`（保证四边透明呼吸边距 `≥ 32px`，与 `16` 号文档 Batch I1 14 件正式道具 100% 统一）。
- **正向提示词（中文 / English）**：
```text
1:1正方形独立物证/道具特写图标，基于参考图 `item_milk_cup.png` 的严格同视角（微俯30度）同器型状态差分，居中孤立放置，主体占画布约78%，四周留宽阔纯色边距。100%保留参考图的八角竖棱厚玻璃杯外轮廓与底下边缘轻微掉瓷生锈（#3d281e）的暖白老搪瓷小圆碟（碟面勿用亮蓝色块）。将杯内原本盛满的温牛奶清空，重绘为“喝完搁了一整夜没洗的脏空杯物证态”：透过透明竖棱玻璃可见后壁棱线与碟心；杯内壁原液面处挂着一圈干涸微黄的乳白奶皮垢圈（#e8dcc3）与两三道半透明干奶流痕；厚玻璃杯底凹槽积着极薄一汪黏稠残奶，杯底边沿与碟心散落几粒极细微的干涸白色粉末颗粒。无任何文字，无桌面，完全纯平均匀的哑光深石板蓝背景（#183446）。
```
```text
1:1 mystery evidence item icon, strict Img2Img empty-unwashed state variant of `item_milk_cup.png` (30-degree high-angle view, centered ~78% occupancy, wide margins). Preserve the exact octagonal vertical-fluted clear glass tumbler and chipped warm-white vintage enamel saucer (#3d281e rust chips, avoid blue paint). Empty out the full milk and repaint as an overnight unwashed empty milk glass: clear glass refracting back facets and saucer center, prominent dried yellowish-white crusty milk ring (#e8dcc3) and vertical dried streaks inside, tiny congealed milky puddle in bottom recess with a few subtle microscopic white powder grains. Flat uniform matte deep slate-blue background (#183446), NO table, NO text.
```
- **专项负向约束**：`满杯牛奶，半杯牛奶，全新干净空杯，带把马克杯，蓝色盘子，人手，桌面，` + `N0`

##### 分支 UI-2：`ui_music_hum_notes`（`OP_UI_02` · P1）— 物证手账风：钢笔淡墨手绘五线谱与音符贴片
- **只读参考图绑定**：`assets/ui/overlays/liner_diary_ruled_spread.png` + `assets/ui/atlas_slices/ui5/hud_todo_ruled_slip.png`（Style，`0.35`，仅取手账深褐钢笔墨线笔触质感，不要纸张底板）。
- **Seedream 2K 比例 / 底色**：`2:1`（2K），**纯平亮灰白 `#F4F4F4`**。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="light", tolerance=22, softness=12, despill=true, min_component_pixels=16)` → `user.muzimi.startup_normalize(width=512, height=256, padding=20, fit="content")`。
- **正向提示词（中文 / English）**：
```text
2:1横幅复古手账透明装饰贴片UI素材，90年代中国小学生音乐本钢笔手绘五线谱细丝与音符线条。画面内绝不画任何纸张底板或矩形色块，仅在中央横向舒展延伸3根微微波浪起伏、首尾自然飞白消隐的深褐色老式钢笔淡墨细线（#3b2e23）；墨线间轻盈跃动4枚手绘感十足的复古八分音符与双连音符，带有真实钢笔尖墨水浓淡肌理与极其克制的暖金色晨光细微边晕（#e8c07d）。四周留足宽阔空白边距，线条不触碰画框边缘。绘于完全纯平均匀的亮灰白纯色抠图底（#F4F4F4）上。
```
```text
2:1 horizontal vintage journal floating ink music-note sticker UI element. NO paper background plate—consists solely of 3 gently waving tapered dark-brown fountain-pen ink staff threads (#3b2e23) fading softly at both ends with wide margins, accompanied by 4 delicate hand-sketched eighth notes and beamed notes with authentic nib ink texture and subtle warm golden morning rim shimmer (#e8c07d). Isolated on a 100% flat uniform matte light-grayish-white keying background (#F4F4F4).
```
- **专项负向约束**：`整张纸片底板，彩色卡通立体音符，霓虹电音特效，歌词文字数字，触边截断，` + `N0`

##### 分支 UI-3：`ui_main_quest_banner`（`OP_UI_03` · P0）— 主线目标确立：做旧牛皮纸与手账内页横幅底板
- **只读参考图绑定**：`assets/ui/retro_pack/banner_clue_prompt.png` + `assets/ui/atlas_slices/ui5/btn_paper_choice_strip.png`（Material，`0.50`，锁死撕边做旧牛皮纸与浅米黄手账内页纸条）；`assets/ui/atlas_slices/ui5/pin_brass_red_tack.png`（Detail，`0.35`，古铜金属件与暗红棉线质感）。
- **Seedream 2K 比例 / 底色**：`3:1` 超宽横幅（2K，长条主体横向居中占高约 `45%` 保持 `15:2` 即 `1200:160` 比例），纯平哑光深石板蓝 **`#183446`**。
- **本地节点与后处理参数**：`user.muzimi.startup_key(mode="blue", tolerance=26, softness=12, despill=true, min_component_pixels=96)` → `user.muzimi.startup_normalize(width=1200, height=160, padding=8, fit="content")` + 外缘 Defringe（九宫格 `nine_patch_margins = [64, 24, 64, 24]`）。
- **正向提示词（中文 / English）**：
```text
正俯视平面居中绘制一条超宽长条形（主体宽高比严格约15:2）2D复古物证手账主线任务提示横幅UI底板：底层是一条四边带手工撕裂毛边与旧折痕的做旧棕黄牛皮纸底托（#b59363）；上层端正叠贴一张浅羊皮米黄色（#efe2c6）的90年代日记本内页长纸条，纸条上下内缘仅印有极淡纤细的暗红色双横线边（#762c29，20%淡墨）；横幅最左端（横向左5%边缘内）别着一枚氧化古铜色金属回形针（#b89352）并系一小截短暗红棉线头；最右端边缘仅压半枚极淡的暗红空心双圆环印泥虚影。核心红线：纸条中央超过82%宽度的可拉伸文本区必须保持完全干净均匀的空白浅米黄纸纹，绝对禁止出现任何汉字、字母、数字、涂鸦或深色污斑！四周留宽阔纯色空隙，绘于完全纯平均匀的哑光深石板蓝背景（#183446）上。
```
```text
Flat orthographic top-down ultra-wide horizontal (subject aspect ratio ~15:2) vintage mystery notebook quest notification banner UI backplate: a torn deckle-edged aged brown kraft paper base strip (#b59363) layered beneath a clean pale cream-parchment diary paper strip (#efe2c6) with ultra-faint thin muted-cinnabar top/bottom border rules (#762c29 at 20% opacity); clipped onto the far-left 5% margin is an oxidized vintage brass paperclip (#b89352) with a tiny dark-red cotton thread tail; far-right edge bears a barely visible faint empty red double-ring watermark. CRITICAL: the central 82% text zone MUST remain 100% blank uniform pale cream paper with ZERO characters, ZERO letters, ZERO numbers, and ZERO dark blotches! Surrounded by wide flat uniform matte deep slate-blue keying background (#183446).
```
- **专项负向约束**：`任何汉字英文数字，伪文字草书，奇幻金色卷轴龙纹，回形针侵入中央文本区，中央大块黑斑，` + `N0`

---

## 六、Step 3：GPT-6.1 / 执行助手三维 5 分制多模态选图评分表

每条分支 4 张 2K 候选产出后，先运行 `python 开场动画/工作流/candidate_boards.py --branch <branch_id>` 生成 `≤1600px` `2×2` 缩略检视板（`开场动画/质检/candidates_<branch_id>.jpg`），按以下 **三维 5 分制硬门槛（任一维度 `< 4` 分即淘汰返修）** 完成筛选并记入 `final-delivery-receipt.json`：

```markdown
请作为《十日伯劳记》主美总监，对 `candidates_<branch_id>.jpg` 中的 4 张候选图逐张执行三维 5 分制验收（任一单项 < 4 分必须淘汰，若 4 张全军覆没则输出修正缺陷后的下一轮 Seedream 5.0 Pro 提示词）：

1. **准确度与构图连续性（1~5 分）**：
   - 器物/人物锁定：牛奶杯是否为**无把手八角竖棱透明玻璃杯 + 掉瓷白搪瓷碟**且挂有隔夜干奶圈？磁带机是否精准具备银灰面板 + 3 红 3 铜按键 + 透明带窗？何智勇（短寸 + 米灰灰蓝横条纹 T 恤 + 藏青双白条短裤）、父亲何一刚（卡其粗麻衬衫）、母亲郑秀秀（米色碎花白领裙）是否与工程母版 100% 同一人？
   - 空间与安全区：`op_pov_window_courtyard_bg` 是否不含窗框且无野生鸟？`op_pov_desk_unwashed_cup_bg` 右侧是否彻底无杯碟？`ui_main_quest_banner` 中央是否 100% 空白无字？除 `op_fb_cassette_pricetag_closeup` 的 `50.00 元` 外是否全图零文字（`< 4` 分一票否决）？
2. **90 年代写实半厚涂 × 物证手账风格一致性（1~5 分）**：
   - 油画/水粉交织笔触、低饱和怀旧晨光（`#e8c07d`）/ 铁道口夕照（`#d98a4e`）/ 泛黄手账纸感是否与既有 `zhiyong_home_day.png`、`death_shot1_milk_bedside.png` 浑然一体？是否零二次元、零 Q 版、零现代极简扁平感？
3. **抠图底色纯净度与拼表/叠加适配度（1~5 分）**：
   - `#183446` 蓝底 / `#F4F4F4` 亮底是否均匀纯平无阴影渐变，且主体内部无同色误穿（如 `op_pov_window_ironbars_fg` 窗帘保持暖米色 `#f4e4c1` 而非惨白 `#F4F4F4`）？
   - 序列帧分支帧数是否精确匹配（`4 / 6 / 8` 帧）、帧间零粘连重叠？立绘差分双肩与原立绘是否完全同位？

输出格式：候选 #1~#4 的【准确度 / 风格 / 抠图拼表】三项得分（如 `5 / 5 / 4`）、瑕疵记录与最终选用结论。
```

---

## 七、Step 4 逐资产像素级硬断言规范与 Step 5 五张分镜合成验收预览

### 7.1 `verify_opening_assets.py` 逐资产自动化硬断言阈值表（缺图或任一不满足即 `exit 1`）

运行 `python 开场动画/工作流/verify_opening_assets.py --batch <POV|FB|CHR|UI|ALL>`，输出 `开场动画/质检/opening-pixel-checks-<batch>.json`：

| 断言门类 | 适用成品范围 | 自动化像素级硬断言指标 |
| :--- | :--- | :--- |
| **全局基础与防冲突契约** | 全部 17 件 PNG + `atlas_manifest_patch.json` | ① 文件真实存在（缺图立即 `exists: false, passed: false, exit 1`）；② 宽高精确等于第 2.1 节目标 `(W, H)` 且 `<= 4096`；③ **透明像素零脏色**：所有 `Alpha == 0` 像素满足 **`RGB == (0, 0, 0)`**；④ 映射到 `res://assets/<rel>` 与既有工程文件 **0 同名冲突**，路径不含 `"patch"` 违规词。 |
| **满幅不透明底图与闪回画心** | `op_pov_window_courtyard_bg`、`op_pov_desk_unwashed_cup_bg`（`2048×1152`）；`op_fb_shop_window_attract`、`op_fb_cassette_pricetag_closeup`、`op_fb_empty_pocket_sigh`（`1600×900`） | ① 全画幅 100% 不透明：**`min(alpha) == 255`**（四周边缘无黑框/透明漏边）；② 亮度与对比度正常（`25 <= mean(luma) <= 215`，`std(luma) >= 18`，拒绝纯色废图）。 |
| **外框包边 + 内窗镂空层** | `op_pov_window_ironbars_fg`（`2048×1152`）<br>`op_fb_memory_vignette_frame`（`1920×1080`） | ① `op_pov_window_ironbars_fg`：四周边缘墙体带不透明（四边 `16px` 外框 `mean(alpha >= 240) >= 0.65`），窗格区域存在充分通透开口（全图 `0.22 <= mean(alpha == 0) <= 0.72`），且左右室内窗帘采样带暖米色像素保持 `alpha >= 235` 不被误抠半透；<br>② `op_fb_memory_vignette_frame`：四角 `32×32` 区 `mean(alpha) >= 245` 且暖黑 `mean(luma) <= 32`；**中央核心画心检测窗 `Rect(260, 160, 1660, 920)` 内 `max(alpha) <= 4`（100% 通透）**，且 `40px` 过渡带存在 `0 < alpha < 255` 柔化羽化像素。 |
| **POV 独立物件与手部 4 帧表** | `op_pov_unwashed_milk_cup_prop`（`512×512`）<br>`op_pov_hand_reach_grab_sheet`（`3840×720`） | ① `op_pov_unwashed_milk_cup_prop`：四边透明安全边距 `>= 24px`，主体占比 `0.15 <= mean(alpha >= 128) <= 0.70`，蓝底无色溢 `mean((B - R > 18) & (alpha > 128)) <= 0.005`；<br>② `op_pov_hand_reach_grab_sheet`：`4` 个 `960×720` 单元格逐格均非空（每格 `alpha > 16` 像素数 `>= 8000`），且每格右下角手臂接入边存在 `alpha == 255` 像素（确认无悬空断臂）。 |
| **主角 2D 序列帧精灵表** | `zhiyong_bed_wakeup`（`1920×448`）<br>`zhiyong_hold_cup_walk`（`2560×896`） | ① 单格严格 `320×448`，有图单元格（`bed_wakeup` 全部 6 格；`hold_cup_walk` 行 0 列 `0..5` + 行 1 列 `0..7` 共 14 格）每格 `alpha > 16` 像素数 `>= 4000` 且距左右格线各留 `>= 8px` 透明边距（零跨格裁切）；<br>② **保留空列硬断言**：`zhiyong_hold_cup_walk` 第 0 行列 `6..7`（`Rect(1920, 0, 2560, 448)`）必须 **`max(alpha) == 0` 且 `max(RGB) == 0`**；<br>③ 站立/行走落地帧最低非透明像素 Y 坐标与只读 `zhiyong_side_run.png` 脚底基线 Y 偏差 `<= 3px`。 |
| **对话半身立绘情绪差分** | `he_zhiyong_bust_plead`、`heyigang_bust_stern`、`zhengxiuxiu_bust_weary`（`1024×1024` × 3） | ① 顶边透明边距 `>= 24px`、左右边距 `>= 16px`；② 与对应只读基础立绘 `*_bust.png` 在下半躯干带 `y ∈ [620, 980]` 的 Alpha 掩膜 **`IoU >= 0.88`**（零跳位保障）；③ 面部区 `y ∈ [180, 560]` 与原立绘像素存在实质差分（`MAE >= 1.5`，拒绝直接原图拷贝充数）。 |
| **道具图标与 UI 贴件** | `item_milk_cup_unwashed`（`512×512`）<br>`ui_music_hum_notes`（`512×256`）<br>`ui_main_quest_banner`（`1200×160`） | ① `item_milk_cup_unwashed`：四边透明边距 **`>= 32px`**，与只读 `item_milk_cup.png` 整体外轮廓掩膜 `IoU >= 0.72` 且内部像素存在空杯差分；<br>② `ui_music_hum_notes`：四边透明边距 `>= 16px`，透明占比 `>= 0.75`（确认为无纸底纯墨丝音符）；<br>③ `ui_main_quest_banner`：四边透明边距 `>= 4px`，外缘零白噪点，九宫格中央可拉伸文本区 `Rect(120, 32, 1080, 128)` 内 **`mean(alpha == 255) >= 0.98` 且 `std(luma) <= 18.0`**（证明中央平整无字、无黑斑）。 |

---

### 7.2 Step 5：五张分镜合成验收预览图（`composite_previews.py`，只读引用工程底图输出至 `开场动画/质检/`）

`verify_opening_assets.py --batch ALL` 返回 `exit 0` 后，运行 `python 开场动画/工作流/composite_previews.py` 输出 5 张 `1920×1080`（JPEG 质量 92）全流程分镜合成验收图：

1. **`preview_opening_01_pov_window_shrike.jpg`（对应第一/二幕起首 `SHOT_02`~`04`）**：
   - 底层 `op_pov_window_courtyard_bg.png` + 右上电线锚点只读叠放 `assets/ui/startup/shrike_anim_sheet.png` 栖立红尾伯劳 + 只读 `fx_sunbeam_wedge.png` 暖金光束 + 前景 `op_pov_window_ironbars_fg.png` + 窗光斜线叠放 `ui_music_hum_notes.png` + 底部 `SourceHanSerifSC-Medium.otf` 轻哼歌词字幕，直观核验铁窗镂空、米白窗帘不透明度与 9 岁低视线构图。
2. **`preview_opening_02_flashback_50yuan.jpg`（对应第二幕 `SHOT_05`~`07` 三联记忆画卷）**：
   - 主画面展示 `op_fb_cassette_pricetag_closeup.png` 嵌于 `op_fb_memory_vignette_frame.png` 毛边老相纸遮罩框内的 `1920×1080` 全屏效果（放大核验银灰磁带机器型与 **`50.00 元`** 价签零错字清晰度），并在角落以拍立得缩略窗并列附展 `op_fb_shop_window_attract.png` 与 `op_fb_empty_pocket_sigh.png` 前因后果闭环。
3. **`preview_opening_03_pov_milk_grab.jpg`（对应第三幕前半 `SHOT_09`~`10` 昼夜镜像对比）**：
   - 左侧小窗只读并列夜间 `death_shot1_milk_bedside.png` 作镜像对照；主画面合成今晨 `op_pov_desk_unwashed_cup_bg.png` + `(1060, 560)` 静态 `op_pov_unwashed_milk_cup_prop.png` 与 `op_pov_hand_reach_grab_sheet.png` 第 2/3 帧抓握叠放核验，确认杯碟透视贴合、干奶渍清晰、手部握点零跳位。
4. **`preview_opening_04_home_walk_dialogue.jpg`（对应第三幕后半~第四幕 `SHOT_11`~`13`）**：
   - 只读加载 `assets/scenes/zhiyong_home_day.png`（按 `SceneCamera pos=(1800,680), zoom=0.96` 裁切里屋剖面）+ 叠放 `zhiyong_hold_cup_walk.png` 端杯走近饭桌姿态、只读 `zhengxiuxiu_idle.png` / `heyigang_idle.png` 驻场位 + 顶层拼装只读 `dialogue_panel_full.png` 与 3 张新增情绪差分立绘（`he_zhiyong_bust_plead` / `heyigang_bust_stern` / `zhengxiuxiu_bust_weary`）及 `item_milk_cup_unwashed.png` 状态卡，附精灵表网格基线对齐缩略条。
5. **`preview_opening_05_quest_banner_hud.jpg`（对应第五幕 `SHOT_14`~`15` 主线确立与实机移交态）**：
   - 只读 `zhiyong_home_day.png`（标准实机 `zoom=0.833333, pos=(1872,648)`）+ 只读 `MainHUD` 50 格铜尺（`0.00 / 50.00 元`）、右上日历待办便条、左下黑皮日记本红签 + 中上方 `Rect2(360, 168, 1200, 160)` 叠放 `ui_main_quest_banner.png` 并用思源宋体/霞鹜文楷试排 `【主线目标开启】夏日磁带 · 十日攒钱计划`，验证文字高对比可读性与全界面年代质感统一。
