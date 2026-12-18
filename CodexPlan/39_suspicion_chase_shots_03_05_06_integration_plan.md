# 39 — 《十日伯劳记》追杀死亡结局（镜头三、五、六）动画精修 — Godot 工程接入方案（供 Astra 执行）

> **文档定位**：本规格书为 [37_suspicion_chase_animation_shots_03_05_06.md](./37_suspicion_chase_animation_shots_03_05_06.md) 经代码与测试契约审查优化后的 **阶段二 · Godot `4.7.2`（`GL Compatibility`）工程接入与逐帧运动精修方案（含一键执行提示词）**，供 **Astra** 在上游美术方案 [38_suspicion_chase_shots_03_05_06_art_workflow.md](./38_suspicion_chase_shots_03_05_06_art_workflow.md) 交付完成后直接执行。  
> **前置审查修正摘要（已解决原 `37` 号草案中的 3 项工程冲突）**：
> 1. **解除镜 5B 音画矛盾**：将 `shot5b_ram_times` 由 4 次等距改为 3 次带蓄力停顿 `[12.48, 12.82, 13.52]` 时，**明确授权同步将 `SuspicionChaseOverlay.gd` 的 `SFX_CUES` 中 `shot5b_door_ram_impact` 由 4 条更新为同时间点的 3 条**（其余所有分镜音效事件零改动），杜绝 `13.24s` 蓄力静止期误响撞击音。
> 2. **兼容 `CHASE 02/08` 资产锁与 `CHASE 08/08` 缺图回退**：原 17 件基础锁资源（`怀疑追击过场/质检/suspicion-chase-pixel-checks-ALL.json`）与既有 9 件 `v6` 扩展资源 **0 字节不动**；新增 5 件 `38` 号增量 PNG 仅追加至 `config.json -> suspicion_chase_cutscene.assets`（总数 `27 -> 32`）及 `tests/smoke_test.gd` 的 `extra_keys` / `missing` 字典。
> 3. **守住节点层级与舞台位移契约**：保留 `FatherPullHand` 在 `CrackedDoorFg` 之上、`WallLampGlow` 之下的既有顺序（满足 `smoke_test.gd` L5789），通过在其上方叠加 `CrackRightSplinterMaskFg`（`SC_OPT_04`）实现“局部尖木刺压腕根 + 手掌五指压门面”；保留 `_door_climax_stage.position.y` 的跌坐偏移 `seated_y = 22.0`（满足 `smoke_test.gd` L5693 `12.80s` 断言），并将 `_capture_suspicion_chase_shots()` 中原 `13.26s` 峰值震动断言迁移至新峰值帧 `13.52s`。

---

## 一、任务边界与冻结红线

1. **只改镜头三（`4.45–6.15s`）、镜头五含 5B（`9.45–14.55s`）、镜头六（`14.55–17.25s`）的画面运动、遮挡与对应 5B 撞门 cue 同步**：
   - 严格保留总时长 **`17.70s`**（`17.25s` 硬切暖黑 `#0e0b09`、`17.70s` 移交 `LoopEndOverlay`），保留镜头一、二、四既有起止点与跨镜过渡（尤其保留 `6.08s` 落闩到 `6.45s` 第一斧之间原有的 `0.37s` 喘息间隔与 `6.45s` 镜头四起点姿态）。
   - 不改字幕文案（`"智勇，把门打开。"`）与淡入时序（`15.45–16.00s`）、不改死亡卷宗 `LoopEndOverlay`、不改二段跳过逻辑、不改玩家状态或 `user://` 存档。
2. **历史只读锁零漂移**：
   - 严禁修改 `开场动画/质检/boundary-before.json`（625 项）、`二手商店/质检/boundary-before.json`（3,504 项）、`怀疑追击过场/质检/boundary-before.json`（4,237 项）中的任何文件；
   - 严禁修改 `怀疑追击过场/**`、`怀疑追击镜头优化/成品/**`、既有 26 张 `assets/ui/suspicion_chase/**/*.png` 或 `assets/ui/atlas_manifest.json`；严禁把任何 `atlas_manifest_patch.json` 拷入 `assets/`；保持 `怀疑追击过场/.gdignore` 与 `怀疑追击镜头优化/.gdignore` 为 **0 字节空文件**。
3. **执行优先级顺序**：
   - **Step 1**：迁移导入 5 件新 PNG 并备份既有实机基线截图；
   - **Step 2**：优先根治 **镜头五末→镜头六的手腕断边与洞口三层纵深**；
   - **Step 3**：完成 **镜头三的错拍扑近、两手先后触门透视锚定与三层夹心抓握扣闩**；
   - **Step 4**：完成 **镜头五 A/B 拔斧支点、四撞改三撞（含蓄力停顿）与镜头六眼动锁定**；
   - **Step 5**：更新截图采样与断言，完成全量无头测试、同时间点前后对照与倒拖确定性复核。

---

## 二、修改入口与 5 件增量资产迁移清单

### 2.1 5 件增量 PNG 原字节迁移（`怀疑追击镜头优化/成品/…` → `assets/…`）

| `config.json` 新增 `assets` 键名 | 源路径（`怀疑追击镜头优化/成品/…`） | 目标运行时路径（`res://assets/…`） | 尺寸 | 用途 |
| :--- | :--- | :--- | :-: | :--- |
| `child_hand_right_grip_front` | `ui/suspicion_chase/door/sc_child_hand_right_grip_front.png` | `res://assets/ui/suspicion_chase/door/sc_child_hand_right_grip_front.png` | `960×600` | 镜 3 右手扣闩指前包握层（置于 `BoltHandle` 之上） |
| `child_hand_right_grip_back` | `ui/suspicion_chase/door/sc_child_hand_right_grip_back.png` | `res://assets/ui/suspicion_chase/door/sc_child_hand_right_grip_back.png` | `960×600` | 镜 3 右手扣闩掌心/虎口后衬层（置于 `BoltHandle` 之下） |
| `door_crack_inner_wall_bg` | `ui/suspicion_chase/door/sc_door_crack_inner_wall_bg.png` | `res://assets/ui/suspicion_chase/door/sc_door_crack_inner_wall_bg.png` | `2048×1152` | 镜 5A/5B/6 破洞内 `4.5cm` 暗褐实木断面厚度层 |
| `door_crack_right_splinter_mask_fg` | `ui/suspicion_chase/door/sc_door_crack_right_splinter_mask_fg.png` | `res://assets/ui/suspicion_chase/door/sc_door_crack_right_splinter_mask_fg.png` | `2048×1152` | 镜 5B/6 裂口右缘 `1:1` 翻卷尖木刺盖片（压住手腕截断线） |
| `father_peep_lower_face_bridge` | `ui/suspicion_chase/climax/sc_father_peep_lower_face_bridge.png` | `res://assets/ui/suspicion_chase/climax/sc_father_peep_lower_face_bridge.png` | `1024×768` | 镜 6 `MotherEyeRig` 眼袋下方极弱鼻梁/颧骨暗调转折衔接层 |

> 迁移后立即执行 `--headless --import --quit`，确认 `.import` 正常生成且 `怀疑追击镜头优化/` 内无任何 `.import` 文件。

### 2.2 代码与配置修改文件范围
- `data/config.json` → `suspicion_chase_cutscene`（`assets` 新增上述 5 键，总数 `32`；更新 `layout` 中镜 3/5B/6 关键锚点与 `shot5b_ram_times` / `shot5b_ram_magnitudes`）
- `scripts/ui/SuspicionChaseOverlay.gd`（统一通过 `set_timeline_time(t)` 确定性采样；所有新增节点与材质参数必须在 `_reset_sampled_state()` 中完整复位，确保倒拖零残留；清理旧 `17.2s` 时代过期默认回退秒数）
- `shaders/chase_father_3d_lunge.gdshader`、`shaders/chase_hand_rim_clip.gdshader`（仅作用于对应材质实例，保持门扇、洞口、手臂随舞台坐标系同步运动）
- `tests/smoke_test.gd`（备份旧基线图后扩充 `_capture_suspicion_chase_shots()` 采样点，同步 `CHASE 02/08` 扩展资产数 `32` 与 `13.52s` 新撞击峰值断言）

---

## 三、分镜头工程接入与逐帧运动细则

### 3.1 优先任务：镜头六（`14.55–17.25s`）手腕断边根治、门后体积与锁瞳静止

1. **三步彻底消灭 `16.40s` 掌根左侧直切断边**：
   - **左移入洞**：将 `layout.father_hand_brace_center` 由 `[1112, 564]` 向左洞腔内移 `18–22px`（首轮试调 **`[1092, 564]`**，`father_hand_entry_center` 同步调至 **`[1050, 568]`**），确保五指指尖完整留在右侧门面上，而原图左侧斜切腕端进入透明破洞区；
   - **收窄硬裁、严禁扩大黑羽化遮丑**：将 `father_hand_wrist_clip_u` 由 `0.295` 下调至 **`0.175–0.210`**，`father_hand_wrist_feather_u` 由 `0.135` 收紧至 **`0.065–0.085`**，消除涂抹在亮色木刺上的脏黑半透明带；
   - **真实尖木刺局部压腕根**：在 `_door_climax_stage` 中，将新增 `CrackRightSplinterMaskFg`（`SC_OPT_04`，`bleed` 坐标 `(-64, -36)` `2048×1152`）挂载于 **`FatherPullHand` 之上、`WallLampGlow` 之下**（严格保持 `father_hand.get_index() > cracked_door.get_index() and father_hand.get_index() < wall_lamp_glow.get_index()` 不破坏既有断言！）。这样裂口右缘局部翻翘尖木刺 `0` 色差严密压住腕根，而手掌与五指完整覆盖在右侧平坦门板之上。
2. **动态分区接触阴影（`chase_hand_rim_clip.gdshader`）**：
   - 阴影严格朝左壁灯反方向（右下）偏移；按手部局部横向 UV 做距离衰减分区：指腹压实区（`UV.x > 0.62`）阴影偏移窄而深，掌心拱起区（`UV.x ∈ [0.38, 0.62]`）偏移略宽而淡；
   - `14.40–15.38s` 手指搭上并扣紧木板过程中，将 `contact_shadow_offset` 幅度动态收窄约 `18%`、`contact_shadow_strength` 微增 `10%`，不留死板固定黑边。
3. **洞口内壁延续与眼下面颊幽微转折**：
   - 在 `_door_climax_stage` 中，将 `CrackInnerWallBg`（`SC_OPT_03`）置于 `MotherEyeRig` 之上、`CrackedDoorFg` 之下，延续镜 5 的 `4.5cm` 暗褐门板断面厚度与冷灰蓝走廊底色；
   - 在 `MotherEyeRig` 内挂载 `FatherPeepLowerFaceBridge`（`SC_OPT_05`，`1024×768` 与 `MotherSocketBase` 同级对齐，随 `MotherEyeRig` 一同侧移暗入），在眼袋下方提供极弱鼻梁与面颊冷暗转折，彻底消除眼睛悬浮纯黑背景的割裂感，保留裂口自然遮挡（无需强行露出右眼全貌）。
4. **眼神与手部的严格先后顺序（杜绝同抢焦点）**：
   - `14.40–14.85s`：延续镜 5B 撤手轨迹，扒门手指尖先搭住右下断木再扣紧；保留 `14.45–14.65s` 走廊压暗过渡，`14.55s` 切镜前后无跳位、无双手重影、无洞口亮度突变；
   - `14.55–15.00s`：`MotherEyeRig` 从暗处侧移进入裂口（`alpha` 恒为 `1.0`，依靠 `modulate` 明暗渐变与木刺遮挡显形，`14.75s` 眼部实体已存在且眼球不穿木刺）；
   - `15.02–15.38s`：双瞳同步 `Expo-Out` 快速扫视（严禁匀速往返，眼睑 18 顶点 `Polygon2D` 遮罩紧随眼眶，瞳孔始终在眼裂内），`15.28s` 结束扫视短停至 `15.38s`；
   - `15.38–16.05s`：视线斜下沉落定智勇所在位置，上眼睑阴影轻压 `2.0px`；**手指在此前（`15.38s`）即停止收紧**，避免手、眼、字幕同时抢动；保留 `15.45–16.00s` 原字幕淡入；
   - `16.05–17.25s`：**锁定后眼球、眼眶与手掌 100% 绝对停住**（`16.15 / 16.40 / 17.20s` 核对零瞳孔漂移、零掌根滑动、零呼吸晃动、零额外眨眼），仅保留舞台克制压迫推近与 `EyelidVignette` 视野边缘收暗，`17.25s` 准时切暖黑。

---

### 3.2 镜头三（`4.45–6.15s`）：错拍扑近、两手接力推门与三层夹心落闩

1. **`4.45–4.92s` 父亲重心前压与持斧臂 `0.06s` 错拍延迟**：
   - 在 `_sample_shot_layers()` 与 `chase_father_3d_lunge.gdshader` 中：躯干层 `_father_body_material` 先行前移、肩线前送、头部略向下压（保持原脸部宽高比例不变形）；持斧臂 `_father_axe_arm_material` 采样时间滞后躯干 **`0.06s`**（`t_arm = maxf(shot2_end, time - 0.06)`）再加速挥落，保持 `shoulder_pivot_uv = (0.388, 0.455)` 咬合使肘部与袖口零脱节，消除头、肩、斧同步等比放大的纸片感。
2. **`4.92–5.10s` 左掌先触门、右掌延后 `0.06s` 落下（根治 `4.75s` 指尖互穿）**：
   - `4.45–4.92s` 抬手预备期拉大左右手水平与纵向错位（掌心间距强制 **`>= 268px`**，右手偏右下后方蓄势），彻底消除 `03a`（`4.75s`）左右手指尖重叠互穿；
   - `4.92s` 左掌先贴上门扇内立梃，掌根停止前冲、腕部做一次 `+2.6° -> 0°` 触门折转；右掌延后 **`0.06s`（`4.98s`）** 贴上外侧门梃并折转；双手均吃上支点后于 `5.10s` 加速推门。
3. **`5.10–5.48s` 掌根锚定门扇局部透视坐标（根治木纹滑移）**：
   - 新增与 `chase_door_swing.gdshader` 单应反解严格互逆的正向投影函数 `_project_door_local_to_screen(cp: float, s_door: float, v_door: float) -> Vector2`；
   - 推门全程将左、右掌根严格锚定在门扇局部固定点（建议 `left = (0.24, 0.685)`、`right = (0.78, 0.662)`），废除旧版向 `peak_left/right_pos` 的二次屏幕线性插值，确保 `5.24s` 与 `5.40s` 掌根相对门扇木纹零滑移；
   - 优化关门进度 `cp` 曲线为初段吃力加速、临近门框快速收口，门外缘 `door_edge_scr_u` 连续遮挡父亲与劈落的斧头。
4. **`5.48–5.57s` 单次撞框小回弹 & 零重复位移**：
   - `5.48s` 撞框后只做一次极小幅回弹（`cp` 回退不超过 `0.006`，绝不让门缝重新露出父亲），腕部恢复略迟于掌根，左手保持稳固顶门；确保 `_shot3_slam_offset` 不会在父容器与手部重复叠加。
5. **`5.56–6.15s` 右手三层夹心抓握横推下扣**：
   - 在 `_build_door_bolt_rig()` 中，于 `BoltHandle` **下方**插入 `BoltGripHandBack`（加载 `child_hand_right_grip_back`），于 `BoltHandle` **上方**插入 `BoltGripHandFront`（加载 `child_hand_right_grip_front`，共用 `_child_hands_material` 左暖右冷重打光；缺图时自动回退外层 `_swing_hand_right`）；
   - `5.56–5.70s`：外层张掌右手离开门板移向门闩（接触阴影拉远变柔）；
   - **`5.70–5.72s`**：在手指抵达拨柄上方的瞬间，干脆隐藏外层 `_swing_hand_right`、点亮 `_door_bolt_rig` 内的半握夹心双层（**严禁做超过 `0.03s` 的半透明交叉淡化，杜绝重指**）；
   - `5.72–5.91s`（横推 `+56px` 到位）与 `5.91–6.08s`（下扣 `76°` 落槽）：夹心握姿手的虎口支点 `1:1` 跟随 `BoltHandle` 当前平移与旋转角度联动，清晰呈现“手指包住扁柄、左侧圆插销杆可见、右锁扣稳定、先横推再下扣”的两段机械运动；
   - `6.08–6.15s`：松手分离切回外层张掌 `_swing_hand_right` 卸力回撤，于 `6.43s` 精准回到镜头四原有 `rest_right_pos` 起始姿态（镜头四零改动）。

---

### 3.3 镜头五（`9.45–14.55s`）：拔斧纵深、三次有停顿撞门与同缘换手

1. **`5A`（`9.45–12.12s`）拔斧支点与洞口三层厚度**：
   - `9.45–10.05s`：嵌门斧刃 **100% 绝对静止**（`9.60 / 9.80 / 10.00s` 位移、旋转、尺寸严格恒等），仅走廊人形暗影逼近；
   - `10.05–10.95s`：将旋转支点设在刃口嵌木接触点（调整 `pivot_offset` 并做同位坐标补偿），`10.05–10.52s` 向左别受阻、`10.52–10.95s` 反向松动，木屑粒子略迟 `0.04s` 震落；
   - `10.95–11.85s`：先发力蓄势，`11.32s` 拔脱；斧刃沿门后右内方向缩小并快速沉入暗影（`depth_darken -> 0.98`），被 `CrackedDoorFg` 与 `CrackInnerWallBg`（`SC_OPT_03`）断木遮挡，避免整把斧头在门面像贴纸平移消失；
   - `11.85–12.12s`：空洞清晰呈现 **暖色断木外沿（`CrackedDoorFg`）→ 暗褐色 `4.5cm` 门板内壁（`CrackInnerWallBg`）→ 冷灰蓝走廊远景（`ExteriorNightBlurred`）** 三层空间厚度。
2. **`5B`（`12.12–14.55s`）四撞改三撞（含 `13.10–13.45s` 蓄力停顿）与音画同步**：
   - 在 `data/config.json` 中更新：
     - `"shot5b_ram_times": [12.48, 12.82, 13.52]`
     - `"shot5b_ram_magnitudes": [0.65, 0.80, 1.00]`
   - 同步更新 `SuspicionChaseOverlay.gd`：
     - `SFX_CUES` 中 `shot5b_door_ram_impact` 更新为 `12.48`（`ram_index: 1`）、`12.82`（`ram_index: 2`）、`13.52`（`ram_index: 3`）共 3 条，移除第 4 条 `13.62`；
     - `_sample_father_reach_arm()`、`_sample_shot5b_ram_shake()`、`_sample_splinters()`、`_lamp_energy_at()` 统一读取同一组 `shot5b_ram_times` 与 `shot5b_ram_magnitudes`，彻底清理旧版 `[11.98, 12.36, 12.74, 13.12]` 四项幅度数组与过期回退秒数，杜绝遗留第四次闪动；
   - **三段表演与受力相位差**：
     - `12.12–12.44s`：手指先穿洞，前臂再向门闩伸直；腕根始终藏在断木与 `CrackRightSplinterMaskFg` 后方，手指伸到门面前；
     - `12.48s`（`65%`）：第一次试探撞击，指尖擦近闩柄下缘后迅速弹回；
     - `12.82s`（`80%`）：紧接第二次撞击，腕部朝门闩扭转，指尖短促收拢抓空；
     - **`13.10–13.45s`（蓄力停顿）**：大幅削弱两次冲击之间持续的 `27–42 Hz` 高频抖动（压至 `< 0.5px`），保持紧绷前臂接近静止，为最后一撞拉满悬念；
     - `13.52s`（`100%`）：最后猛撞，门板先受冲击位移、前臂腕部滞后 `0.02s` 挤压前探至最近点（指尖距门闩有效抓握位仍差 **`10–14` 设计像素**）、门闩高光滞后 `0.035s` 剧烈余振但不横向解锁；
     - `13.80–14.55s`：震动衰减归零，手指松开，`14.20s` 撤臂，`14.40s` 沿同一右下洞口边缘接入扒门手指尖（严禁同屏露出两只完整手掌）。

---

## 四、验证、回归与一键执行提示词（直接发给 Astra）

### 4.1 截图对比与自动化测试要求
1. **备份旧基线图**：运行新截图前，先将 `tests/.runtime/suspicion_chase_shots/*.png` 完整备份至 `tests/.runtime/suspicion_chase_shots_baseline_prev/`，用于同时间点逐帧前后对照。
2. **扩充 `_capture_suspicion_chase_shots()`（`tests/smoke_test.gd`）**：
   - 保留 `13.26s` 采样并改名为 `"05d_arm_ram_windup_hold_t13_26"`（断言蓄力期前臂可见且舞台高频抖动已收敛）；
   - 新增 `"05e_arm_ram_final_peak_t13_52"`（`13.52s`，承接 `climax_stage.position.length() > 8.0` 峰值震动断言）与 `"05f_arm_ram_rebound_t13_54"`（`13.54s`）；
   - 新增 `"05g_hand_handoff_start_t14_40"`（`14.40s`）、`"06_0_hand_handoff_cut_t14_55"`（`14.55s`）、`"06_1_peep_dark_entry_t14_75"`（`14.75s`）核验换手交接与双眸暗入；
   - 新增 `17.20s` 或在 `CHASE 03/08` 中断言 `16.15s == 16.40s == 17.20s` 瞳孔局部偏移与 `FatherPullHand` 局部位置零漂移。
3. **同步 `CHASE 02/08` 扩展资产断言**：保留原 17 项 `keys` 三方 SHA256 断言不变，将 5 个新增资产键并入 `extra_keys`（`assets.size() == 32`）与 `missing` 缺图回退测试。
4. **多分辨率与正倒拖复核**：检查 `1920×1080` 与 `1280×720` 下腕根、尖木刺、门边、门闩握指与眼睑遮挡；顺播、倒拖、随机跳回同一秒数确认姿态、灯光、木屑、遮罩 100% 一致。

### 4.2 一键启动提示词（复制发给 Astra 执行工程接入）

```text
请作为《十日伯劳记》（TenDayShrike，Godot 4.7.2 GL Compatibility）的高级客户端与动画渲染工程师，先完整阅读根目录 `AGENTS.md`、上游美术交付 `怀疑追击镜头优化/README.md` 及工程接入规范 `CodexPlan/39_suspicion_chase_shots_03_05_06_integration_plan.md`，将 `怀疑追击镜头优化/成品/` 下的 5 件增量 RGBA 资产迁移接入项目，并严格按 `CodexPlan/39` 完成追杀死亡结局镜头三（4.45–6.15s）、镜头五含 5B（9.45–14.55s）、镜头六（14.55–17.25s）的画面运动、遮挡精修与全量自动化回归验收。

【一、严禁越界的红线约束】
1. 历史只读 SHA256 锁 0 字节漂移：严禁修改 `开场动画/质检/boundary-before.json`（625 项）、`二手商店/质检/boundary-before.json`（3,504 项）、`怀疑追击过场/质检/boundary-before.json`（4,237 项）中的任何文件；严禁修改 `怀疑追击过场/**`、`怀疑追击镜头优化/成品/**`、既有 26 张 `assets/ui/suspicion_chase/**/*.png` 或 `assets/ui/atlas_manifest.json`；严禁将 `atlas_manifest_patch.json` 拷入 `assets/`；保持 `怀疑追击过场/.gdignore` 与 `怀疑追击镜头优化/.gdignore` 为 0 字节。
2. 严守总时长 17.70s（17.25s 切暖黑、17.70s 移交），不改镜头一/二/四、不改字幕内容与时序、不改死亡档案与跳过逻辑、不触碰玩家 `user://` 存档；仅同步将 `SuspicionChaseOverlay.gd` `SFX_CUES` 中 `shot5b_door_ram_impact` 由 4 条调整为与新视觉撞击一致的 3 条（`12.48 / 12.82 / 13.52`）。

【二、按序执行的五步实施任务】
1. 备份与资产导入：
   - 先将现有 `tests/.runtime/suspicion_chase_shots/*.png` 复制备份到 `tests/.runtime/suspicion_chase_shots_baseline_prev/`；
   - 将 `怀疑追击镜头优化/成品/ui/suspicion_chase/{door,climax}/*.png` 共 5 张 PNG 原字节复制到 `assets/ui/suspicion_chase/{door,climax}/`（核对与 `chase-opt-pixel-checks-ALL.json` SHA256 100% 一致），运行 Godot `--headless --import --quit`，并在 `data/config.json -> suspicion_chase_cutscene.assets` 登记该 5 项新键（总计 32 项）。
2. 优先根治镜头六（14.55–17.25s）手腕断边与眼部锁定：
   - 将 `father_hand_brace_center` 左移入洞（试调 `[1092, 564]`，五指留门面、原图左端斜切边入洞腔），收窄 `father_hand_wrist_clip_u` 与 `wrist_feather_u`（禁止靠扩大黑羽化遮盖）；
   - 在 `FatherPullHand` 之上、`WallLampGlow` 之下挂载 `CrackRightSplinterMaskFg`（`sc_door_crack_right_splinter_mask_fg.png`），保持 `father_hand.get_index() > cracked_door.get_index()` 不变，用 1:1 翻卷尖木刺压住腕根；
   - 升级 `chase_hand_rim_clip.gdshader` 接触影为指腹窄深、掌心宽淡，并在扣紧期动态收窄阴影偏移；
   - 在 `CrackedDoorFg` 下方挂载 `CrackInnerWallBg`（`sc_door_crack_inner_wall_bg.png`），在 `MotherEyeRig` 内挂载 `FatherPeepLowerFaceBridge`（`sc_father_peep_lower_face_bridge.png`）；严格落实 `14.55–15.00s` 侧移暗入 → `15.02–15.38s` 双瞳非匀速同步快扫并短停 → `15.38–16.05s` 落定智勇（手指在 15.38s 前停住不抢戏） → `16.05–17.25s` 眼球、眼眶与手掌绝对静止零漂移。
3. 精修镜头三（4.45–6.15s）扑近、推门锚定与三层夹心扣闩：
   - `4.45–4.92s` 父亲重心前压，持斧臂采样滞后躯干 `0.06s` 加速，保持肩肘袖口不脱节、脸部等比不变形；
   - `4.45–4.92s` 拉开预备期双手间距消除 `4.75s` 指尖互穿；`4.92s` 左掌先贴门折腕止冲，右掌延后 `0.06s` 贴门；`5.10–5.48s` 将左右掌根通过正向单应投影严格锚定在门扇局部坐标上，消除木纹滑移；`5.48–5.57s` 单次微回弹不露父亲、零父子位移重复叠加；
   - `5.56–6.15s` 在 `_door_bolt_rig` 的 `BoltHandle` 下/上方挂载 `sc_child_hand_right_grip_back/front.png`，于 `5.70–5.72s` 触柄瞬间干脆切换为三层夹心握姿（无长交叉淡化重指），虎口跟随闩柄完成 `5.72–5.91s` 横推与 `5.91–6.08s` 下扣，`6.08–6.15s` 松手切回张掌并于 `6.43s` 回到镜头四原起点。
4. 精修镜头五（9.45–14.55s）拔斧支点、三次撞门与换手交接：
   - `5A`：守住 `9.45–10.05s` 斧刃绝对静止；`10.05–10.95s` 绕嵌木支点左别受阻与右松动；`10.95–11.85s` 蓄力后于 `11.32s` 向门后缩小沉黑拔脱；`11.85–12.12s` 留出「暖断木外沿 + 暗褐门厚内壁 + 冷灰蓝远景」三层空洞；
   - `5B`：将 `shot5b_ram_times` 设为 `[12.48, 12.82, 13.52]`（幅度 `65% / 80% / 100%`），清理全部旧 4 撞回退值，大幅压低间隙期 `27–42 Hz` 持续抖动使 `13.10–13.45s` 形成紧绷蓄力停顿；每次冲击按「门板先移 → 手腕受压 → 门闩迟滞余振」传递，`13.52s` 最近点距抓握位仍差 `10–14px`；`14.20–14.55s` 沿同一洞缘撤臂接入扒门手，零双掌同屏。
5. 自动化测试、补拍截图与前后对比交付：
   - 在 `_reset_sampled_state()` 完整复位全部新增节点与材质参数；在 `tests/smoke_test.gd` 同步 `extra_keys`（`assets.size() == 32`）与缺图回退，保留 `13.26s` 改名为蓄力帧，补拍 `13.52 / 13.54 / 14.40 / 14.55 / 14.75s` 关键帧并将峰值位移断言移至 `13.52s`。

【三、必须通过的验收命令（退出码全部为 0）】
~~~powershell
$Godot = "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"
& $Godot --path . --headless --import --quit
& $Godot --path . --script res://tests/smoke_test.gd -- --suspicion-chase-shots
& $Godot --path . --headless --script res://tests/smoke_test.gd
& $Godot --path . --headless --script res://tests/verify_collision_and_layers.gd
~~~

完成后请亲自逐张对比 `suspicion_chase_shots_baseline_prev/` 与新 `suspicion_chase_shots/` 的同时间点画面（并核验顺播/倒拖一致性与 1280×720 / 1920×1080 遮挡），交付：修改文件清单、三组镜头同时间点前后视觉对照结论、全量测试断言结果及边界锁校验状态。
```
