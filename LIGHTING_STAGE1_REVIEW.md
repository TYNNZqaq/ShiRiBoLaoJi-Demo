# 《十日伯劳记》光线效果优化第一阶段（Step 0–Step 3）评审意见

> **评审对象**：三场景正交样板（`StreetResidentialA` 日/夜、`ZhiyongHome` 夜、`TramCrossing` D7 暴雨夜）Step 0–Step 3 实现与证据包 `Lighting_Step3_Evidence/`  
> **参考规范**：`AGENTS.md`、`CodexPlan/40_lighting_optimization_final_plan.md`（V5.1 合并定稿版 + A 栋监控摄像头红灯 9 条契约）  
> **评审结论**：**有条件暂缓（打回返修，暂不放行进入 Step 4）**  
> **核心判断**：工程纪律、测试红线与底层架构非常扎实；但**画面视觉观感反向变暗、地面光斑呈生硬几何梯形、日间角色投影方向逆光穿帮、轻轨积水背景镜像 17:1 极端压缩**等 4 项 P0 问题未达到视觉放行标准，需先完成定点返修并重出对照图复审。

---

## 1. 明确肯定并保持不变的成果

以下部分已达标，返修时须严格保留，勿产生功能或质量回退：

1. **红线与测试纪律严谨**
   - 严格停驻在 Step 3，未提前进入 Step 4/5；未改动 16 张世界底图、46 个冻结文件、10 个 `scenes/world/*.tscn`、对话占位、玩家存档结构与系统设置 UI。
   - 主动规避 `tests/smoke_test.gd` 625 文件历史只读锁（保留原 `shaders/character_env_light.gdshader` 不动，以 `sample_*.gdshader` 隔离样板实现）。
   - 全量冒烟 **17,350 条断言** 与样板 **272 项检查** 全部通过；两级零增量与重叠双光束交换顺序 **12 张差值图严格为 0**（含定位并统一 `InteractHotspot/DistantGlint` 系统壁钟干扰）。
2. **角色多行图集半纹素受光与室内隔墙（Step 1）明显优于原版**
   - `shaders/sample_character.gdshader` 彻底消除了原版 `StreetResidentialA` 夜间成人 NPC 裤脚/鞋边的生硬粗亮条，头肩与顶光过渡自然；`flip_h` 方向数学正确；`ZhiyongHome` 实墙隔离（`1300 / 1500` 交叉权重为 `0`）与门洞（`1410 = 0.5`）精准生效。
3. **A 栋室外监控摄像头红灯 9 条契约完整落地**
   - `StreetResidentialA` 右杆摄像头红灯锚点 `(2890, 364)` 精准落于镜头内部；4 种标记组合（初始亮 / 损坏灭 / 修复亮 / 双 `true` 损坏优先灭）与 `ZhiyongHome` 店内监控设备完全一致；高/中/低三档均保留、常亮无周期闪烁、不入 `_live_lights`、不增存档字段，且通过重启与读档回归。
4. **D7 读屏刷新与嵌套弹窗回归稳健**
   - `TramCrossing` D7 暴雨夜嵌套打开手账与物品检视弹窗无吞人、无黑屏、无缺层；3 轮画质切档与弹窗开关后节点数与显存无持续增长。
5. **轻轨双灯反射解耦结构清晰**
   - `lamp_pos` / `floor_x` 保持原义未受破坏；左/右红灯水面亮带独立解耦、无左右串灯，已摆脱原版整片死板灰雾形态。

---

## 2. 必须修复的阻断项（P0 · 4 项）

### P0-1｜画面观感反向变暗，缺少电影明暗纵深与视觉冲击力

- **实测证据（1080p 中档 `pairs/clip_1920_*.png` vs 原版 `pairs/original_1920_*.png` 同区域均值亮度）**：

| 场景与观测区域 | 原版均值 | 新版中档 | 均值变化 | 区间最大增量 (`maxInc`) |
| :--- | :---: | :---: | :---: | :---: |
| `ZhiyongHome` 客厅吊灯区 | `69.8` | `47.9` | **`-21.9`** | `0.0` |
| `ZhiyongHome` 小卖部吊灯区 | `65.0` | `48.3` | **`-16.7`** | `0.0` |
| `StreetResidentialA` 夜小卖部灯区 | `69.6` | `54.0` | **`-15.6`** | `+106.1`（仅极小灯芯核点） |
| `StreetResidentialA` 午后阳光光束区 | `85.2` | `75.1` | **`-10.1`** | `+27.3` |
| `TramCrossing` 左信号灯区 | `30.7` | `22.3` | **`-8.4`** | `+0.3` |
| `TramCrossing` 右信号灯区 | `24.4` | `19.5` | **`-4.9`** | `+5.7` |

- **源码根因**：
  1. `shaders/sample_lamp.gdshader`（L31–L40）：外晕权重被压缩至 `0.17 * a`，下照灯锥仅乘 `0.28`（实际峰值不足 `0.05`，肉眼几乎不可见），轻轨横向微眩光纵向衰减过陡（`exp(-abs(p.y) * 152.0)`，仅 ~3px 细线且振幅极低），且末尾 `energy / (1.0 + 1.6 * energy)` 对本就偏低的 `base_intensity` 做二次压制，导致所有灯具比原版更小、更暗、更扁平。
  2. `scripts/world/SampleLightPasses.gd`（L106）与 `shaders/scoped_relight.gdshader`（L30–L40）：中高档关闭 `Sunbeam_0`（`intensity = 0.0`）后，替代它的局部重光照光束基础系数仅 `0.073`，再经 `fade * total / taps`、sRGB `headroom` 护栏与 `delta / (1.0 + 3.0 * delta)` 连续衰减，午后斜阳丁达尔光束弱于原版；同时导致 12 步 vs 8 步盲测差异仅 `RGB MAD = 0.06 / 255`，无法形成有意义的肉眼盲评。
- **整改要求**：
  1. 在严格遵守 `headroom` 护栏（不烧穿招牌文字、柜台商品与水泥墙面纹理）的前提下，重校 `sample_lamp.gdshader` 的三阶灯芯（炙亮核心 + 温润内晕 + 柔和外光雾）与下照灯锥轮廓，使 `ZhiyongHome` 室内三灯与 `StreetResidentialA` 夜间小卖部具有清晰的温暖聚光氛围和层次感（视觉亮度与氛围须明显优于原版）。
  2. 调整 `rail_signal` 写实 35mm 横向微眩光（在方案上限 `<= 0.22` 内放宽纵横柔羽与可读性），使 D7 暴雨夜双红信号灯具有电影级湿冷穿透感，而非弱于原版的小红点。
  3. 提升 `scoped_relight.gdshader` 午后树隙光束的体积可见度与空气感层次（可适度放宽单束系数与衰减曲线，并保持 `delta <= 0.0001` 严格零增量跳过逻辑），完成后重新产出 12 步 vs 8 步盲测对照图。

---

### P0-2｜地面光斑（`GroundPool`）呈生硬几何梯形，上下边界齐平截断穿帮

- **实测证据**：
  - `checks/verify_1920_rail_edge0.png` 及前后差值图显示：`TramCrossing` 左右信号灯正下方各悬浮一块边缘生硬的粉红几何梯形，贴在主角脚边且与路面/积水视觉脱节；
  - `ZhiyongHome` 冰柜下方出现一块灰青色几何梯形，小卖部、餐桌、床头三处地板光斑在矩形底边齐平硬截断；
  - `StreetResidentialA` 夜间小卖部门前地面光斑在 `y = 1130` 上边界处被水平直线硬切开。
- **源码根因**：
  - `scripts/world/WorldLightingRig.gd`（L220–L236）创建固定高度（`116 / 160`）的 `ColorRect`，而 `shaders/sample_ground.gdshader`（L11–L20）使用 `width = mix(0.46, 1.0, UV.y)` 配合 `1.0 - smoothstep(0.16, 1.0, abs(p.y))`，在宽矩形内直接形成带斜腰与硬平底的几何梯形，边界处衰减未归零。
- **整改要求**：
  1. 废弃生硬梯形公式，改为柔和双轴高斯/非对称椭圆衰减，确保在矩形四条边界以内平滑衰减至 `0`，彻底消除上下水平切线与左右硬腰线。
  2. 区分场景受光形态：`StreetResidentialA` 小卖部门口光池须自然贴合门槛向外柔和扩散；`ZhiyongHome` 冰柜底光收窄柔和、地板光池顺滑溶入木地板透视；`TramCrossing` 信号灯下取消悬浮粉红梯形，改为极柔和宽幅的湿沥青暗红漫反射晕染（或与水洼红带协调衔接）。

---

### P0-3｜A 栋日间角色方向投影反向穿帮（逆光投向太阳）

- **实测证据**：
  - `calibration/sun.png` 明确标定 `StreetResidentialA` D1 时段 5 阳光方向为 **右上 `(2590, 16)` → 左下 `(1770, 1006)`**，建筑屋檐与树影全部向左下倾斜；
  - `pairs/clip_1920_day.png` 中所有角色的脚底方向投影却全部**向右（`+X`）延伸约 130px**，直接逆着阳光投向太阳方向。
- **源码根因**：
  - `scripts/world/WorldLightingRig.gd`（L204–L206）：
    ```gdscript
    elif not TimeSystem.is_night_slot() and not TimeSystem.is_rain_day():
        length_px = [0,105,83,65,96,130][TimeSystem.current_slot]
        opacity = 0.15
    ```
    未结合场景阳光水平分量（`beam` 矢量 `dx < 0` 时应向 `-X` 投射），且未对 `current_slot` 做下标边界保护。
- **整改要求**：
  1. 日间方向投影须按场景配置阳光矢量的水平方向自动定号（`StreetResidentialA` 午后应为负值向左投射），与墙面建筑/树影物理方向完全一致。
  2. 对 `TimeSystem.current_slot` 增加 `clampi` 安全索引保护；同时核查 `GroundContactShadow.gd` 在日间暖光下的阴影色温与柔和度，避免灰硬条感。

---

### P0-4｜D7 轻轨积水背景镜像 17:1 极端压缩，三段倒影层次偏弱

- **实测证据**：
  - 积水条带 2× 放大对比显示，新版积水均值反低于原版（`30.5 → 27.9`），建筑与暖窗镜像被碾成细碎水平杂纹，双红灯水面亮带在正常游玩视野中辨识度偏低。
- **源码根因**：
  - `shaders/sample_water.gdshaderinc`（L31）使用 `vec2 uv = SCREEN_UV + vec2(offset, -UV.y * (water_size.y + 940.0)) * scale;`，将仅 `58px` 高的水面线性映射去采样上方 `998px` 高度（**约 17:1 极端纵向压缩**），致使建筑窗格与黄黑栏杆失真压扁；同时 `SampleLightPasses.gd`（L136）为此多复制了高达 `940` 世界单位的源高度（1080p 下 `857,956 px`）。
- **整改要求**：
  1. 将背景镜像采样调整为写实物理比例（例如按水面位置向上映射 `2.0×–3.5×` 左右的合理倒影高度，重点映出铁道栏杆、低层暖窗与灯柱轮廓），同步收紧 `source_rect`（既提升建筑倒影清晰度，又能直接降低 `PuddleBackBufferCopy` 复制像素面积）。
  2. 在保持左右单开零串灯、不越出积水边界的前提下，适度提高 `band0 / band1` 红灯亮带在波纹波峰处的破碎高光层次与可见度，使雨夜湿路面具有应有的悬疑氛围锚点。

---

## 3. 建议本轮同步清理的工程隐患（P1 · 4 项）

### P1-1｜非 16:9 窗口黑边下的 `BackBufferCopy` 坐标偏移风险
- **位置**：`scripts/world/SampleLightPasses.gd`（L73–L88）使用 `Vector2(get_window().size)` 计算 `viewport` 与 `safe_rect`。
- **风险**：项目 `project.godot` 配置为 `stretch/aspect = "keep"`；在 16:10（如 `1920×1200`）或 21:9 屏幕下窗口带黑边，`get_window().size` 与实际渲染视口区域不等，会导致 `copy_rect` 与 `safe_rect` 错位。
- **建议**：核验非 16:9 窗口下 `BackBufferCopy` 与 `SCREEN_UV` 的真实像素坐标系，改用实际视口像素尺寸/内容区域计算，避免宽屏或 16:10 笔记本出现倒影/光束边缘偏移。

### P1-2｜`low` 档弹窗多余注入 `LightingModalCopy`
- **位置**：`scripts/world/SampleLightPasses.gd`（L164）：`if (earlier or rain) and UIManager.has_modal() ...`
- **现象**：`verify.log` 显示道口 `low` 档（`earlier == false`，新增世界读屏为 `0`）打开弹窗时仍多执行了一次 `LightingModalCopy`（`modal: 921600 / 2073600`）。
- **建议**：核实 `low` 档关闭 `LightingModalCopy` 后既有 `OutdoorRainTint` + `BlurDimBackdrop` 是否正常显示；若正常，则仅在 `earlier == true` 时注入 `LightingModalCopy`，同时处理场景退出时多层嵌套弹窗内残留 `LightingModalCopy` 的清理。

### P1-3｜渲染帧热路径冗余与后续扩展接口整理
- **位置**：`scripts/world/WorldVisualRig.gd`（L549–L554）、`scripts/world/WorldLightingRig.gd`（L44–L61、L123–L125、L150–L163）。
- **问题与建议**：
  1. 当前 `WorldVisualRig.update_frame()`（物理帧）与 `WorldLightingRig._process()`（渲染帧）每帧重复执行两次 `_sync_reflection()`；且 `bind_light()` 每帧对所有角色重复调用 `set_shader_parameter` 传静态参数与 `leaf_mask` 贴图，且每帧分配排序闭包。建议仅在变化时更新静态参数、避免双重 `_sync_reflection()`，减少 CPU 开销与帧耗时抖动。
  2. `MonitorLED` 应显式设置 `led.z_as_relative = false`；并将 `if kind == "StreetResidentialA"` 改为按 `narrative_indicators` 配置表遍历（同时显式校验 `forbid_world_kinds`），为 Step 5 接入 `StairwellA` 并严防同步至 `StairwellB` 做好结构准备。
  3. `bind_light()` 补充 `elif sprite is Sprite2D and sprite.texture is AtlasTexture` 兼容分支；`sample_character.gdshader` 对 `frame_size` 增加 `max(frame_size, vec2(0.0001))` 防除零保护，对 `clamp` 上界增加 `max(frame_origin + pixel * 0.5, last - pixel * 0.5)` 保护。

### P1-4｜剥离工作区无关修改
- **现象**：`git status` 中 `scripts/ui/SuspicionChaseOverlay.gd` 存在未列入本轮改动清单的未提交修改（移除了 `_inner_wall` 相关 4 处代码）。
- **建议**：在提交/合入光影改动前单独核查并剥离该文件，避免无关代码混入本阶段交付。

---

## 4. 返修约束与复审必交清单

1. **范围约束不变**：本轮返修仍**停驻在 Step 3**，不进入 Step 4（光粒子与远雷）与 Step 5（其余 7 场景、`StairwellA` 独立摄像头资产、`StartupScreen`、`SystemSettingsOverlay` UI）；不触碰任何历史只读锁文件、冻结底图、`.tscn` 或玩家存档字段。
2. **复审必交材料**：
   - 更新后的 4 组 `1920×1080` 与 `1280×720` 同机位前后对照图与 5 秒短片（重点核验：灯具氛围亮度回升且不烧高光、地面光斑无梯形硬边、A 栋日间角色影子向左顺光投射、轻轨积水建筑倒影清晰且双红灯波纹有辨识度）；
   - 更新后的 12 步 vs 8 步盲测对照图（在午后光束强度校准后重新生成）；
   - 保持 12 张两级零增量与双光束交换顺序差值图精确为 `0`、`tests/lighting_stage3.gd` 全项通过、以及 `tests/smoke_test.gd` 全量通过日志；
   - 更新后的分档性能与复制面积表（验证收紧积水 `source_rect` 与清理 `low` 档多余弹窗复制后的实际像素收益）；若条件允许，建议顺便做一次非 16:9 窗口测试及 `OutdoorRainTint` 免读屏方案的等价评估。
3. **后续门禁提示**：本轮 P0/P1 复审通过后，再放行启动 Step 4；而 `SystemSettings.gd` 运行时设置持久化与目标集显 P95 实测将继续作为 Step 5 全场景推广前的强制门禁。
