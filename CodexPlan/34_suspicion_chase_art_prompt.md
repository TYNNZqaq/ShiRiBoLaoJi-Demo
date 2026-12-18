# 《十日伯劳记》父母怀疑值满 · 追击与斧头破门过场动画 — 美术工作流一键启动提示词

> **配套执行规范**：[33_suspicion_chase_cutscene_art_workflow.md](./33_suspicion_chase_cutscene_art_workflow.md)  
> **阶段说明**：本文件提供**阶段一 · 美术资产生产工作流**可直接复制执行的完整启动提示词（产出 3 批共 **13 件** 正式 PNG 成品 + 5 张 `1920×1080` 分镜合成预览 + 2 张专项技术核验图至 `怀疑追击过场/`）。阶段二（Godot 工程接入方案与 Codex 启动提示词）将在美术成品验收通过、用户发出接入需求后再行提供。

---

## 一、全量三批一键启动提示词（`Batch SCENE → Batch DOOR → Batch CLIMAX`，13 件一次推进）

> 复制下方完整代码块，直接发送给具备 Seedream 5.0 Pro 生图与本地 Python / ArtStudio 工作流执行权限的美术 Agent 会话：

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\33_suspicion_chase_cutscene_art_workflow.md 中的全部导演分镜规范、防踩坑抠图铁律、后处理与逐像素硬断言标准，通过 GPT-6.1 主美编排 + Seedream 5.0 Pro（2K，每分支 4 张候选）+ 本地去背与规范化工作流，为《十日伯劳记》「父母怀疑值满 · 追击与斧头破门过场动画」生产全部 3 批共 13 件纯美术 PNG 资产，按 Batch SCENE → Batch DOOR → Batch CLIMAX 顺序推进，并独立交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\怀疑追击过场\：

硬性边界与前置脚手架要求：
1. 隔离目录与边界锁：首步在项目根目录新建 怀疑追击过场\ 及严格为 0 字节的空文件 怀疑追击过场\.gdignore；先按 CodexPlan/33 第 2.2 节与第 4.1 节搭建 怀疑追击过场/工作流/ 脚本与配置（generation-briefs-suspicion-chase.json、build_artflow.py、suspicion-chase.artflow.json［format_version: 3，6 顶层键］、capture_boundary.py、candidate_boards.py、postprocess_suspicion_chase.py、verify_suspicion_chase_assets.py、composite_previews.py）并运行 --self-test；开工生图前必须先运行 python 怀疑追击过场/工作流/capture_boundary.py 固化 SHA256 只读基线，每批交付前必须运行 python 怀疑追击过场/工作流/capture_boundary.py --verify，任何 1 字节越界漂移立即 exit 1 停止并报告。
2. 绝对只读红线：16 张既有世界底图 assets/scenes/*_{day,night}.png、受锁清单 assets/ui/atlas_manifest.json、全部既有 assets/**、前端升级/**、开场/**、开场动画/**、死亡结局/**、设置界面/**、二手商店/**、画面优化产出/**、日历与图层修复/**、美术/**、场景/**、场景拆分图层/**、角色基础形象/**、角色驻场/**、智勇Sprite_Sheet/**、何一刚Sprite_Sheet/** 以及 CodexPlan/01..32、CodexPlan/README.md 均 100% 只读零改动；本美术生产阶段严禁读取改写或修改 scripts/、scenes/、data/、shaders/、tests/、project.godot 或 user:// 存档；13 件成品画内绝对禁止出现任何可读文字或伪字涂鸦（唯一低语字幕「智勇，别躲了……」仅在预览图合成与未来运行时由 SourceHanSerifSC-Medium.otf 渲染，严禁烘焙进 PNG）。
3. 三批 13 件分支严格按依赖顺序调用 Seedream 5.0 Pro（seedream-image-v5.0-pro，2K，每分支 4 张候选）并归档至 怀疑追击过场/原图/<branch_id>_candidates/：
   - Batch SCENE（3 件满幅不透明，输出至 成品/ui/suspicion_chase/scene/）：
     * sc_parents_ambush_doorway.png（1920×1080）：暗夜里屋背光，前景父亲何一刚（背头/重眼袋/浅卡其粗麻短袖衬衫）阴沉垂握90年代短柄锈铁手斧，右后阴影母亲郑秀秀（微卷发/米色碎花白领连衣裙）面无表情拉合外门/铁栅门堵死退路；
     * sc_pov_corridor_flee.png（2048×1152 带出血）：9岁低视线惊逃冲向卧室，左掠蓝白格棉布旧饭桌角，正前半开90年代深棕斑驳老木卧室门（门内透昏黄壁灯），无人像；
     * sc_father_axe_throw_gap.png（1920×1080）：半开门缝向外望，何一刚扑近前倾右臂猛挥刚甩出斧头——【硬铁律】手中必须完全为空，严禁画斧头防重影。
   - Batch DOOR（7 件，输出至 成品/ui/suspicion_chase/door/，严守依赖顺序）：
     * sc_bedroom_door_intact.png（2048×1152 满幅不透明）：卧室内正视90年代深棕凹槽老木门 + 右侧生锈铁插销，左壁灯暖光右冷靛蓝夜影，中央偏上完好无裂；
     * sc_bedroom_door_cracked_fg.png（2048×1152 32-bit RGBA 核心骨架）：必须以已选定 sc_bedroom_door_intact.png 为 1:1 高权重结构母版，仅在中央偏上锚区 Rect(880,260,288,420) 劈开斜竖锯齿大裂缝 + 翻卷浅黄惨白木刺，裂缝内部纯平填满 #0000FF 供内部探针精准镂空（四角暗木门与惨白木刺 100% 不透明，透明占比 3.2%–9.5%）；
     * sc_flying_axe_sharp.png（1024×1024 RGBA，#0000FF 底）：孤立90年代短柄锈铁手斧清晰本体（冷白磨刃+暗灰锈头+深褐包浆短木柄，无血无投影）；
     * sc_flying_axe_spin_blur.png（1024×1024 RGBA）：严格同源于已选定 sc_flying_axe_sharp.png 的高速翻滚动态模糊残影版（支持 Seedream 同源参考 + 本地旋转模糊兜底）；
     * sc_embedded_axe_blade.png（1024×1024 RGBA，#0000FF 底）：同源于 sc_flying_axe_sharp.png，仅画劈穿进屋内的半截锈铁斧头与沾木屑冷白刃口，严禁画门外长木柄与门板；
     * sc_wood_splinters_sheet.png（512×512 RGBA，#0000FF 底）：3列×2行清晰分离互不粘连的 6 枚浅黄尖木刺、碎木渣与卷曲深棕旧漆皮；
     * sc_child_hands_door_fg.png（1920×600 RGBA，#0000FF 底）：参考 op_pov_hand_reach_grab_sheet_clean.png，9岁何智勇稚嫩双手（米灰×灰蓝宽横条纹短袖袖口）贴底边 y=599 左右无缝出血伸出推门，严禁成年人粗腕与悬空断臂。
   - Batch CLIMAX（3 件，输出至 成品/ui/suspicion_chase/climax/）：
     * sc_father_hand_pull_axe.png（1024×1024 RGBA，#0000FF 底）：38岁父亲何一刚粗糙青筋右手扣缝发力抓拽姿态（沾灰与木屑，腕侧带一角浅卡其粗麻袖口边），严禁画木门与斧头；
     * sc_mother_eye_socket_peep.png（1024×768 RGBA 灵魂件）：高权重锁定 zhengxiuxiu_bust.png 与 zhengxiuxiu_bust_weary.png，先整眼直出36岁母亲郑秀秀极具「温情错位感」的单眼超近特写（下睑微抬、眼尾带平时哄睡般的柔和笑纹、眉骨深暗阴影、微黄眼白隐见红血丝、右垂微卷黑发影），再由后处理平滑清净中央瞳孔区眼白槽位以彻底杜绝双瞳重影；
     * sc_mother_eye_pupil.png（256×256 RGBA，#0000FF 底灵魂件）：写实深暗褐近黑虹膜与漆黑瞳孔柔边圆盘，左上角仅点缀一粒极其克制的针尖暖黄壁灯反光点（#f2c67c），不含眼白睫毛。
4. 选图评审与四大防踩坑后处理：
   - 运行 python 怀疑追击过场/工作流/candidate_boards.py --batch ALL 生成 ≤1600px 的 2×2 缩略检视板（严禁将 2K 原图直接读入对话上下文），对照 CodexPlan/33 第 4.2 节三维 5 分制评分表逐项筛图（单项 <4 淘汰重抽；若云端 gpt-6.1 节点不可用，在 怀疑追击过场/README.md 与 final-delivery-receipt.json 如实说明并由执行助手完成多模态人工评分）；
   - 优先调用本地节点 user.muzimi.startup_key / user.muzimi.startup_normalize 并运行 python 怀疑追击过场/工作流/postprocess_suspicion_chase.py --batch ALL 严格落实四大铁律：① sc_bedroom_door_cracked_fg 仅对中央锚区内部 #0000FF 连通域镂空；② sc_child_hands_door_fg 执行条纹袖口连通域内部填洞校验（0 内部穿孔）；③ 全部 9 件 RGBA 执行暗夜反白边去晕（opaque-neighbor color bleed，亮白边缘光晕 <6%）与 Alpha==0 处 RGB 严格归零 RGBA(0,0,0,0)；④ sc_mother_eye_socket_peep 眼白清槽与 sc_flying_axe_spin_blur 同源残影校准，并自动生成 怀疑追击过场/成品/atlas_manifest_patch.json。
5. 逐像素硬断言与分镜预览验收：
   - 依次运行 python 怀疑追击过场/工作流/verify_suspicion_chase_assets.py --batch SCENE / DOOR / CLIMAX / ALL（必须全部 exit 0）；
   - 运行 python 怀疑追击过场/工作流/composite_previews.py 在 怀疑追击过场/质检/ 输出 5 张 1920×1080 关键分镜预览图（preview_chase_01_ambush_and_flee.jpg 至 preview_chase_05_mother_eye_climax.jpg，其中第 5 张用 assets/fonts/SourceHanSerifSC-Medium.otf 渲染「智勇，别躲了……」核验定格张力）以及 2 张专项核验图（door_crack_alignment_check.jpg、mother_eye_pupil_rig_check.jpg）；
   - 最后执行 python 怀疑追击过场/工作流/capture_boundary.py --verify 确认既有工程与资产 0 字节篡改，并汇总汇报全部 13 件成品 PNG 的尺寸、透明占比、评分结果与 SHA256。
```

---

## 二、分批独立启动替换子句（如需逐批抽卡审图，替换首段推进范围）

- **仅跑 `Batch SCENE`（3 件）**：
  `仅生产 Batch SCENE（sc_parents_ambush_doorway 父母堵门亮斧、sc_pov_corridor_flee 9岁低视角惊逃回屋、sc_father_axe_throw_gap 门缝空手甩斧父亲 共 3 件满幅底图）并运行 verify_suspicion_chase_assets.py --batch SCENE`
- **仅跑 `Batch DOOR`（7 件）**：
  `仅生产 Batch DOOR（sc_bedroom_door_intact 完整门、sc_bedroom_door_cracked_fg 1:1 镂空破门、sc_flying_axe_sharp 飞斧本体、sc_flying_axe_spin_blur 同源旋转残影、sc_embedded_axe_blade 嵌门斧刃、sc_wood_splinters_sheet 6 散件木屑漆皮、sc_child_hands_door_fg 9岁智勇贴底双手 共 7 件）并运行 verify_suspicion_chase_assets.py --batch DOOR`
- **仅跑 `Batch CLIMAX`（3 件）**：
  `仅生产 Batch CLIMAX（sc_father_hand_pull_axe 爸爸扣缝拔斧右手、sc_mother_eye_socket_peep 妈妈郑秀秀温情错位眼眶清槽底、sc_mother_eye_pupil 独立黑褐瞳孔贴片 共 3 件）并运行 verify_suspicion_chase_assets.py --batch CLIMAX`

---

## 三、成品交付后你的 5 项快速目视验收重点

美术工作流跑完后，直接打开 `怀疑追击过场/质检/` 的 7 张预览与核验图，5 分钟就能验完：
1. **`preview_chase_01_ambush_and_flee.jpg`**：核验何一刚、郑秀秀五官穿搭是否贴合立绘，斧头是否为 90 年代短柄锈铁手斧，整画面无字无血浆。
2. **`preview_chase_02_door_throw_axe.jpg`**：核验门外何一刚手里确实**已空无重影**，飞斧扑面感强，底边小孩双手是 9 岁细手、灰蓝条纹袖口无蓝幕破洞。
3. **`door_crack_alignment_check.jpg` & `preview_chase_03_door_split_impact.jpg`**：核验完整门与破门 1:1 切换零跳光、零位移，裂口内完全透明且惨白木刺无残缺白边，嵌门斧刃不含门外长木柄。
4. **`preview_chase_04_father_pull_axe.jpg`**：核验爸爸何一刚青筋右手清晰扣在裂口处发力拔斧，与裂口边缘暗夜衔接自然无白晕。
5. **`mother_eye_pupil_rig_check.jpg` & `preview_chase_05_mother_eye_climax.jpg`**：核验郑秀秀眼尾自带**温情错位微弯笑纹**、眼白微血丝、独立黑瞳向下锁死时无双瞳重影，配合底部思源宋体 **`智勇，别躲了……`** 毛骨悚然感是否直击预期！
