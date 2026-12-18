# 《十日伯劳记》日升二手商店（`S8`）— 双阶段一键启动提示词交付清单

本文件集中提供以下两套可直接复制执行的启动提示词：
1. **阶段一 · 美术工作流启动提示词**（驱动 **GPT-6.1 + Seedream 5.0 Pro + 本地去背规范化与逐像素质检管线**，在 `二手商店/` 产出全部 9 件正式 PNG 与 3 张 `1920×1080` 实机合成预览）；
2. **阶段二 · 待美术工作流完成后由 Codex 执行接入的启动提示词**（驱动 **Codex** 将 `二手商店/成品/` 下的 9 件正式 PNG 原字节迁移至 `res://assets/` 新命名空间，完整落地 `S8` 独立物理场景 `SecondhandShop`、白发老板驻场与对话、柜台 50 元随身听待售/已售双态联动，并通过 Godot `4.7.2` 无头全量回归测试）。

---

## 一、【阶段一】美术工作流启动提示词（先执行）

> 复制以下完整代码块发送给具备生图与本地 Python 工作流执行权限的美术 Agent / ArtStudio 工作流会话：

```text
请严格阅读并执行 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\CodexPlan\26_secondhand_shop_art_workflow.md 与 二手商店/工作流/generation-briefs-secondhand-shop.json 中的全部生产、后处理与逐像素质检规范，通过 GPT-6.1 + Seedream 5.0 Pro（2K，每分支 4 张候选）+ 本地去背规范化工作流，依据只读概念母版 二手商店/原图/concept_ref/risheng_secondhand_shop_concept.jpg 为《十日伯劳记》策划场景 S8（日升二手商店 SecondhandShop）生产全部 9 件纯美术 PNG 资产，按 Batch SCENE → Batch STATE → Batch CHR 的顺序推进，并交付至 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\二手商店\：

硬性边界与要求：
1. 确认 二手商店/.gdignore 为 0 字节空文件；开工前先运行 python 二手商店/工作流/build_artflow.py 与 python 二手商店/工作流/capture_boundary.py 固化 SHA256 只读基线；每批交付前必须运行 python 二手商店/工作流/capture_boundary.py --verify，若失败（exit 1）立即停止交付并报告。
2. 16 张既有世界底图 assets/scenes/*_{day,night}.png、受锁清单 assets/ui/atlas_manifest.json、全部既有 assets/**、前端升级/**、开场/**、开场动画/**、死亡结局/**、设置界面/**、美术/** 及 CodexPlan/01..25、CodexPlan/README.md 100% 只读零改动；在美术工作流阶段严禁修改 scripts/、scenes/、data/、shaders/、tests/、project.godot 或 user:// 存档。
3. 每条生图分支以 二手商店/原图/concept_ref/risheng_secondhand_shop_concept.jpg 及对应工程只读母版为参考锚点，使用 Seedream 5.0 Pro（2K，每分支 4 张候选）归档原图至 二手商店/原图/<branch_id>_candidates/：
   - Batch SCENE（4 件）：
     * secondhand_shop_day.png（3024×1296 满幅不透明：1:1 还原概念图『日升二手商店 SINCE 1987』门头招牌、左墙『西四 27 / 高价回收』、右柱『收音机维修 / 古董风扇』、四列胡桃木旧货架、三盏钨丝吊灯、右侧黄铜大喇叭留声机、中央玻璃陈列柜台与门前连续平整青灰水泥人行道；【空镜铁律】柜台后方严禁烘焙白发老板人物，台面中央留净）；
     * secondhand_shop_night.png（3024×1296 满幅不透明：与日间版 1:1 建筑货架柜台像素配准，外街笼罩冷靛蓝夜影，店堂内三盏暖钨丝吊灯与留声机台灯散发高反差暖橘聚光并溢出至门前地面，无人物）；
     * fg_secondhand_shop_day.png 与 fg_secondhand_shop_night.png（3400×1296 32-bit RGBA 沿街近景视差层：最左电杆暗影、顶边细黑电线、右上梧桐枝叶、右下老单车车把剪影，中央核心走廊 Rect(340..3060, 180..1220) 透明率 ≥96%，日夜剪影 IoU ≥0.95）；
   - Batch STATE（2 件）：
     * shop_counter_showcase_available.png（640×320 32-bit RGBA：小木托上斜放 1:1 对齐 item_cassette_player.png 的银灰三红三铜键随身听+耳塞+原声磁带+手写红字牛皮折角价签『50.00 元』）；
     * shop_counter_showcase_sold.png（640×320 32-bit RGBA：售出后同机位空木托架+『已售出』牛皮小立牌+擦机麂皮布角，无随身听）；
   - Batch CHR（3 件）：还原概念图约 68 岁银白短发、白背心搭敞领米白亚麻短袖衬衫的慈祥老店主（孙爷爷）：
     * shopkeeper_risheng_counter_idle.png（1024×512 32-bit RGBA，4列×1行单格 256×512：腰部以上正面微倾双手搭隐形台沿的 4 帧呼吸/微笑/眨眼打量循环，不画木柜台，4 帧底边漂移 ≤4px）；
     * shopkeeper_risheng_bust.png（1024×1024 32-bit RGBA 正式对话半身立绘，头顶透明留白 ≥64px，四角 16×16 纯透明）；
     * shopkeeper_risheng_avatar.png（256×256 32-bit RGBA 圆形裁剪用头像，四边留白 ≥6px，不自带圆框）。
4. 选图与后处理：运行 python 二手商店/工作流/candidate_boards.py --batch ALL 生成 ≤1600px 的 2×2 缩略检视板（严禁将 2K 原图逐张读入对话上下文），对照 CodexPlan/26 第三节三维 5 分制评分表筛选最优候选（若云端 GPT-6.1 节点不可用，在 二手商店/README.md 与 final-delivery-receipt.json 如实记录并人工多模态审图）；优先调用本地节点 user.muzimi.startup_key / user.muzimi.startup_normalize 并运行 python 二手商店/工作流/postprocess_secondhand_shop.py --batch ALL --stamp-price --stamp-sold 完成去背消溢色、视差中央走廊镂空、4 帧基线对齐、双轨零错字牌面压印、Alpha==0 像素 RGB 严格归零 RGBA(0,0,0,0) 及 二手商店/成品/atlas_manifest_patch.json 生成。
5. 逐像素硬断言与预览验收：依次运行 python 二手商店/工作流/verify_secondhand_shop_assets.py --batch SCENE / STATE / CHR / ALL（必须全部 exit 0），再运行 python 二手商店/工作流/composite_previews.py 在 二手商店/质检/ 输出 3 张 1920×1080 实机合成预览图，最后运行 python 二手商店/工作流/capture_boundary.py --verify 确认受锁资产零篡改，汇报全部 9 件成品 PNG 的尺寸、透明占比与 SHA256。
```

---

## 二、【阶段二】待美术工作流完成后 · Codex 工程接入启动提示词（后执行）

> 待阶段一在 `二手商店/成品/` 产出全部 9 件 PNG 并过检后，在工作区根目录启动 **Codex**，直接复制发送以下完整提示词：

```text
请先完整阅读项目根目录 AGENTS.md、CodexPlan/26_secondhand_shop_art_workflow.md 与 CodexPlan/27_secondhand_shop_codex_plan.md，在 c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo 中将 二手商店/成品/ 下已完成质检的 9 件正式美术资产接入游戏，完整落地《十日伯劳记》策划场景 S8（日升二手商店 SecondhandShop）独立 2D 横版物理场景、白发店主（日升老板）柜台驻场微动与立绘对话、柜台 50.00 元磁带播放器「待售 / 已售出」双态陈列及全量无头回归测试。

【必须严守的历史锁与只读边界（违反必导致 smoke_test.gd 失败）】：
1. 严禁修改、重导或覆写任何历史受锁文件（0 字节改动）：
   - 16 张既有世界底图 assets/scenes/{building_a,building_b,lightrail,stairwell_unit,zhiyong_home,xuya_home,gulin_home,zhang_repair_shop}_{day,night}.png；
   - 受 开场动画/质检/boundary-before.json 锁定 SHA256 的 assets/ui/atlas_manifest.json（切勿合入或修改该文件！所有新增资产路径一律在 data/config.json 顶层新增 "secondhand_shop" 块登记）、全部既有 assets/ui/**、assets/characters/{idle,portraits,avatars,player}/**；
   - CodexPlan/01..25、CodexPlan/README.md、前端升级/**、开场/**、开场动画/**、死亡结局/**、设置界面/**、美术/**。
2. 严禁修改 data/npcs.json（保持 NpcManager.npcs_by_id.size() == 31 与指认真凶名册零污染）！日升二手店白发老板（shopkeeper_risheng / "日升老板"）全部通过 data/config.json -> "secondhand_shop" 与 DialogueOverlay 的 portrait_override 数据驱动接入。
3. 确认 二手商店/.gdignore 保持为 0 字节空文件；仅将 二手商店/成品/ 下的 9 张 .png 本体原字节复制到全新独立子目录：
   - 二手商店/成品/scenes/secondhand_shop/** -> assets/scenes/secondhand_shop/**（含 secondhand_shop_{day,night}.png、fg_secondhand_shop_{day,night}.png、states/shop_counter_showcase_{available,sold}.png）
   - 二手商店/成品/characters/secondhand_shop/** -> assets/characters/secondhand_shop/**（含 shopkeeper_risheng_{counter_idle,bust,avatar}.png）

【工程实施步骤（严格按 CodexPlan/27 第 2–4 节执行）】：
1. 前置校验与资产迁移：
   - 先核对 二手商店/质检/secondhand-shop-pixel-checks-ALL.json（或运行 verify_secondhand_shop_assets.py --batch ALL）确认 9 件成品 PNG 齐备过检，原字节复制到上述 assets/scenes/secondhand_shop/ 与 assets/characters/secondhand_shop/ 新目录。
2. 更新 data/config.json：
   - world_scenes 中将 "S8" 从 "TramCrossing" 更新为 "SecondhandShop"（"S9" 保持 "TramCrossing"）；
   - world_visual.transition.location_stamps 中将 "S8" 更新为 "日升二手商店"；
   - 在 scene_grounding、scene_npcs（positions / facings / fallback_slots >= 6 个槽位 / ambient_residents）中补充 "SecondhandShop"（门前青灰水泥人行道 anchor_bounds=[160,1216,2704,72]、floor_profile=[[160,1204],[2864,1204]]，确保主角始终在玻璃柜台前方街道行走，绝不修改既有 6 个室内场景的 scene_grounding 结构）；
   - 在 world_visual 的 light_zones（3 盏门楣钨丝吊灯 + 留声机小台灯）、sunlight（午后斜阳与浮尘）、foreground（outdoor_only 与 fg_secondhand_shop_%s.png）、rain（outdoor、门楣滴水线 eaves 与人行道积水倒影 puddles）中接入 "SecondhandShop"；
   - 在顶层末尾新增 "secondhand_shop" 配置块（登记店主 ID/名称、9 张正式资产路径、回退路径、柜台驻场与陈列坐标及 4 个热区坐标）。
3. 新建 scenes/world/SecondhandShop.tscn、scripts/world/SecondhandShop.gd（继承 WorldSceneBase）与 scripts/world/SecondhandShopFallbackArt.gd：
   - 保持与 WorldSceneBase 完全一致的标准节点结构（BackgroundDay、BackgroundNight、RainOverlay、CounterStage、SealOverlay/SealLabel、WalkableBounds、Hotspots、NpcAnchors、PlayerZhiyong、SceneCamera）；
   - 在 CounterStage（z_index = -86）挂载白发老板 4 帧呼吸打量驻场动画 ShopkeeperSprite（1024×512 切 4×1 单格 256×512，4.0 fps 循环）与柜台随身听双态陈列 ShowcasePropSprite（未购入 item_cassette_player 时显示 shop_counter_showcase_available.png，购入后实时切换为 shop_counter_showcase_sold.png，周目重启自动恢复 available）；
   - 暴露 uses_formal_day_bg / uses_formal_night_bg / uses_formal_shopkeeper / uses_formal_showcase 状态字段，并在路径缺失时通过 SecondhandShopFallbackArt 零报错无缝回退。
4. 打通街区双向动线与店主对话交互：
   - 更新 scripts/world/WorldSceneBase.gd：TramCrossing（S9）的 (950, 940) 热区改为进入 S8（{"kind": "scene", "scene_id": "S8", "spawn_point": "from_tram"}），并支持 TramCrossing 的 "from_shop" -> (950, 1120) 出生点；SecondhandShop（S8）生成 4 个热区：← 返回轻轨道口 (240,1040) -> S9 "from_shop"、旧家电博古架·查看 (930,940)、日升老板·选购磁带机 (1540,930)、古董留声机·试听查看 (2360,940)；
   - 更新 scripts/ui/DialogueOverlay.gd 支持 payload.get("portrait_override", "")；
   - 更新 scripts/autoload/UIManager.gd、TaskManager.gd、GameConfig.gd 与 data/demo_dialogues.json：升级 show_secondhand_shop_modal() 由 "日升老板" 正式半身立绘接待购买 50.00 元磁带播放器（保留 D10 / 已购机后的「指认真凶」与「结局判定」入口），新增不消耗时间格（spend_slot = false）的 "shop_inspect"（chat / appliances / gramophone）怀旧查看对白，且当 demo_mode.use_temp_dialogues 关闭时严格回退显示 "无"；S7 商业街菜单支持直达 S8 日升二手商店与 S9 轻轨道口。
5. 扩展自动化无头验收测试（tests/smoke_test.gd）：
   - 在 _run_all_tests() 末尾追加 await _test_secondhand_shop_scene()，完整覆盖 CodexPlan/27 第 4 节全部 8 组硬断言（历史 625 文件 SHA256 锁 + 31 NPC 锁、9 张正式 PNG 尺寸与导入校验、S8 昼夜/暴雨/钨丝灯/视差装配、S7↔S8↔S9 双向动线落位、老板 4 帧驻场与主角走动零穿模、50 元购机前后柜台 available→sold→新周目 available 状态机、shop_inspect 零耗格与正式模式 "无" 回退、虚拟缺图路径零报错回退）。

实施完成后，依次执行以下官方 Godot 4.7.2 无头验收命令与边界复核，确保退出码全部为 0、错误与警告均为 0：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
3) & "C:\Program Files\Epic Games\UE_5.8\Engine\Binaries\ThirdParty\Python3\Win64\python.exe" "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo\二手商店\工作流\capture_boundary.py" --verify --allow-codex-integration

最终回复请汇总：迁移的 9 张正式 PNG 清单与 SHA256、新增/修改工程文件清单、历史只读资产边界锁核验结果，以及 smoke_test.gd 全量通过断言总数。
```
