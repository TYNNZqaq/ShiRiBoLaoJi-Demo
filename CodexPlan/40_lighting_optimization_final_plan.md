# 《十日伯劳记》光线效果优化最终实施设计方案（V5.1 合并定稿版）

> **引擎与渲染环境**：Godot `4.7`（`GL Compatibility`）｜基准画幅 `1920×1080`（窗口调试 `1280×720`）  
> **美学定标**：20 世纪 90 年代末中国老厂家属院「**克制写实 × 电影级明暗纵深与光粒子生命力**」  
> **文档角色**：完整收口 **V5 主方案** 与 **V5.1 全部 11 条工程修订条款**（含实装时钟与模态冻结对接细节）的单一权威实施蓝本；所有数据字段均已明确契约，可按第 7 节直接启动 **3 场景正交样板** 开发与验收。

---

## 0. 实施门禁与核心定稿总览

### 0.1 三级实施门禁（P0 / P1 / P2）

| 优先级 | 完成时点 | 门禁要求 | 主责与交付物 |
| :---: | :--- | :--- | :--- |
| **P0** | 接入雨天倒影前 | **条款 01（双灯反射解耦）、条款 02（`draw/source/copy` 采样源范围与读屏时序）** | 程序与场景美术输出双灯反射标定图、源采样区域图与读屏复制时序表 |
| **P0** | 叠加多个局部光效前 | **条款 03（重叠光束统一合成）** | 渲染程序确定重叠区单次写回合成架构并提供双光束交换顺序对照图 |
| **P1** | 建立基线及角色开发时 | **条款 04（两级零增量）、05（半纹素内缩）、06（面部最低树影乘数）、07（单帧统一状态更新）** | 程序与测试固化现版运行基线，验证跨行零杂边、暗处不发白与零滞后同步 |
| **P1** | 接入光粒子前 | **条款 08（全场景共享粒子上限池 `160 / 100 / 45`）** | 特效与程序给出各场景分档粒子分配表 |
| **P2** | 样板调优及全场景推广前 | **条款 09（飞蛾防干扰初值）、10（维修火花动作绑定）、11（暂停/切画质/释放生命周期）** | 美术、策划与测试确认 720p 可玩性、修理铺动作前置与无资源泄漏 |

> P0 仅约束对应高级渲染特性；**建立现版录屏基线、开发角色受光与室内隔墙样板可先行并行启动**。

### 0.2 已锁定的全局设计边界
- **底层渲染**：采用**零失真局部增量重光照 + 局部包围盒抖动步进光束 + 三段式 D7 积水倒影**（`high / medium` 启用，`low` 档新增光效零读屏）；**取消全屏 ACES 改色与全屏 Sobel 伪法线**。
- **粒子体系**：保留 **3+1 精简核心体系**（穿光金尘微絮、夏夜飞蛾微虫、D7 灯锥雨帘晶点、修理铺偶发微火花——其中修理铺火花按条款 10 首轮暂关）；全场景共享上限 `160 / 100 / 45`；明确裁剪 4 类易干扰粒子。
- **系统设置**：接入两个正交开关——**「光影画质（高 / 中 / 低）」**（`medium` 为测试起点，出厂默认档由集显实测决定）与独立无障碍开关**「减弱闪烁（标准 / 减弱）」**。
- **资产与范围**：第一版 **0 外部 PNG 依赖**纯程序化落地，通过 `WorldLightingAssets` 预留 `res://assets/visual_polish/lighting/` 4 个热插拔贴图接口；**先做 3 场景正交样板（家属院 A 日夜 + 智勇家夜 + 轻轨道口 D7 夜）**，通过后再推广至其余 7 场景与 `StartupScreen`。

---

## 1. 读屏安全、采样源复制与零失真原画保护

### 1.1 按采样源界定屏幕复制范围（条款 02）

屏幕上绘制效果的区域与着色器实际读取源像素的区域**必须严格区分计算**（适用于积水镜像与局部步进光束）：

| 区域 | 工程定义 | 边界处理铁律 |
| :--- | :--- | :--- |
| **`draw_rect`** | 最终绘制到屏幕的目标区域（可见积水或光束范围） | 决定片元输出边界 |
| **`source_rect`** | 由垂直镜像拉伸或光束上游步进反推得到的全部源采样点包围矩形 | 不可直接拿 `draw_rect` 冒充 |
| **`copy_rect`** | 在 `source_rect` 四周补足水波偏移、双线性滤波与模糊余量后，换算至复制坐标系并与当前视口求交 | 仅能读取 `copy_rect` 内像素；屏外缺失源像素以柔和淡出或预设环境色兜底，**严禁采样未复制区域** |

- 同一屏幕存在多处积水共用快照时，`copy_rect` 须覆盖全部源区域；若合并后的 `copy_rect` 面积接近整个视口，须实测对比局部复制与全视口复制的真实耗时；
- 分档性能报告必须记录**实际屏幕复制次数与实际复制像素面积**，并区分「既有系统开销」「新增光效开销」「弹窗模糊开销」（不能以局部绘制面积替代复制面积）。

### 1.2 显式读屏与 `BackBufferCopy` 时序表

针对项目既有读屏点 `scripts/world/WorldWeatherRig.gd`（`OutdoorRainTint z = 1410`）与 `UILayer (layer = 50)` 的 `shaders/gaussian_blur_darken.gdshader`，强制锁定如下顺序：

| 顺序 | 节点 / 层级 | 作用与必须读到的画面 | 启用与安全控制 |
| :---: | :--- | :--- | :--- |
| **①** | `ScopedRelightLayer`（新增 `z = -89`） | 读取 `BackgroundDay/Night (-100)` + `BasemapPatchLayer (-98)` + `SlotGradeOverlay (-95)` + `LightingFXBack (-90)` | 仅 `high / medium` 且场景有激活局部光束/重光照时按 `copy_rect` 启用；`low` 档关闭（新增复制 `0` 次）。 |
| **②** | `PuddleBackBufferCopy (z = -52)` → `PuddleLayer (z = -50)` | 仅 D7 室外雨天（`high / medium`）读取阶段 ① 之后的静态建筑、栏杆与 `ambient_windows` | 复制范围按条款 02 `copy_rect` 覆盖水面上方源像素；动态红灯亮带走第 2 节状态合成，不依赖读屏。 |
| **③** | `RainGradeCopy (z = 1405)` → `OutdoorRainTint (z = 1410)` | **必须读到含全部角色、NPC、`SplitDepthLayer`、`LightingFXFront (1350)`、光粒子与 `ForegroundParallax (1400)` 的完整帧** | **防吞人红线**：只要本帧启用了前置新增读屏（① 或 ②）且 `OutdoorRainTint.visible == true`，必须在 `z = 1405` 显式执行 `BackBufferCopy (COPY_MODE_VIEWPORT)` 刷新缓冲（样板阶段同步评估将 `OutdoorRainTint` 改为免读屏方案以省 1 次全屏复制）。 |
| **④** | `UILayer` 弹窗模糊（既有 `CanvasLayer 50`） | 打开弹窗前含雨天调色与 `RainNear (1420)` 在内的完整画面 | 实机核验 Godot 4.7 跨 `CanvasLayer` 缓冲刷新行为，连续开关手账与二级嵌套弹窗均不得缺层或黑屏。 |

> **低档「零读屏」精确定义**：仅指**新增光效本身不产生任何屏幕复制**，既有 `OutdoorRainTint`（D7 室外）与弹窗模糊维持原机制。

### 1.3 重叠光束统一合成与两级零增量原画保护（条款 03、04）

1. **单层零增量恒等式（跳过色彩往返）**：
   - 在局部重光照着色器中，先计算总光照增量 `delta_lin`；**当 `max(delta_lin.r, max(delta_lin.g, delta_lin.b)) <= 0.0001` 时，直接原样返回输入 `base_srgb`，完全跳过 `pow(2.2)` / `pow(1/2.2)` 往返**，消除 8-bit 1-LSB 量化误差，确保单层差值图绝对全黑；
   - 仅当 `delta_lin > 0` 时执行：
     ```glsl
     float base_luma_srgb = dot(base_srgb, vec3(0.299, 0.587, 0.114));
     float headroom = 1.0 - smoothstep(0.58, 0.90, base_luma_srgb); // 感知空间原画高光余量
     vec3  base_lin = pow(max(base_srgb, vec3(0.0)), vec3(2.2));
     vec3  capped   = delta_lin * mix(1.0, headroom, highlight_guard_weight);
     vec3  comp     = capped / (vec3(1.0) + capped * knee);
     vec3  out_srgb = pow(clamp(base_lin + comp, vec3(0.0), vec3(1.0)), vec3(1.0 / 2.2));
     ```
2. **重叠区域统一合成（条款 03）**：
   - 凡局部光束或局部重光照区域发生几何重叠，必须在**同一合成 Shader 通道**内基于同一 `base_srgb` 累加所有重叠光源的独立增量（`delta_total = delta_a + delta_b + ...`），再统一施加一次 `headroom` 限制与软膝盖压缩并**单次写入**；
   - **严禁**两个重叠重光照节点各自读取同一旧快照后用不透明输出互相覆盖；互不重叠的局部区共享快照时须保证 `copy_rect` 完整覆盖全部采样点；
   - 高光保护需同时约束后画的前景 `LightingFXFront` 叠加强度，避免后续加法层绕过护栏烧穿柜台标签或水泥纹理。
3. **两级零增量对照验收（条款 04）**：
   - **单层验证**：关闭增量（`delta = 0`），同输入下该层前后差值图必须全黑；
   - **整体验证**：关闭全部 V5 新增开关，在锁定场景、时段、天气、剧情状态、机位、角色动画帧与动态相位下，与**现版完整运行画面**（保留既有树影、灯晕、补丁与前景，不拿原始静态底图代替）做差值对照，逐项解释可重复差异。
4. **取消全屏伪法线与局部步进光束参数**：
   - 第一轮关闭墙面/招牌文字/铁窗区 4-tap Sobel 伪法线，仅在湿地面、钢轨、玻璃柜台、水面等明确反光材质区测试平滑亮度光泽并保留关闭对照版；
   - 局部包围盒抖动步进光束（Interleaved Gradient Noise 起点抖动 + 双线性采样）首轮按 **`high = 12 步 / medium = 8 步`** 实测对比（`low` 退回纯解析柔光束）；仅在盲看确有可辨收益且不超预算时才评估上调；
   - 全部新阳光倾角记作**候选初值**（`StreetResidentialA +34°`、`StreetResidentialB +30°`、`SecondhandShop +34°`、`TramCrossing -22°`、`ZhiyongHome +45° [clip 1460,290,2902,1035]`、`GulinHome/XuyaHome +36°/+42°`），落地前在原画逐图标定「透光点 → 落地点」并核对旋转枢轴（`centered = false`）与缩放。

### 1.4 完整零破坏 Z-Index 渲染管线

```mermaid
flowchart TB
    subgraph BASE["基础与局部重光照层 (z = -100 .. -80)"]
        B1["BackgroundDay / BackgroundNight (z=-100, 只读 WHITE)"]
        B2["BasemapPatchLayer (z=-98) & SlotGradeOverlay (z=-95)"]
        B3["LightingFXBack (z=-90): 世界坐标树影 / 门框地面光斑遮罩 / 克制居民活窗"]
        B4["ScopedRelightLayer (新增 z=-89, high/med局部盒): 重叠统一合成增量重光照 + 局部步进光束"]
        B5["NarrativeStateLayer (z=-85) & LightParticlesBack (新增 z=-82): 远景穿光微尘"]
    end

    subgraph GROUND["三段式积水与双层投影层 (z = -60 .. -38)"]
        G1["RainFar (z=-60) → PuddleBackBufferCopy (z=-52, 按copy_rect, 仅D7室外high/med)"]
        G2["PuddleLayer (z=-50): 建筑窗灯背景镜像 + 独立绑定的统一光源状态亮带"]
        G3["WetReflection (z=-45, 角色倒影) → GroundFeedbackLayer (z=-40) → GroundContactShadow (z=-38)"]
    end

    subgraph ACTORS["2.5D 角色与室内剖面层 (z = 960 .. 1320)"]
        A1["PlayerZhiyong / NpcAnchors / SplitDepthLayer (动态 Y-Sort)"]
        A2["character_env_light.gdshader: 半纹素内缩帧内UV + 顶/双侧连续光 + 实墙/门洞隔离 + 树影最低乘数0.84"]
        A3["CutawayOcclusionLayer (z=1320 室内剖面遮挡)"]
    end

    subgraph HERO_FX["前景灯芯、共享池光粒子与雨天刷新层 (z = 1350 .. 1420)"]
        H1["LightingFXFront (z=1350): 三阶灯芯 / 柔羽灯锥 / 细长日光灯管 / 轻轨微眩光(<=0.22)"]
        H2["LightParticlesFront (新增 z=1362): 共享池光粒子 (金尘微絮 / 克制飞蛾 / D7灯锥雨帘晶点)"]
        H3["AtmosphereLightWrap (新增 z=1385): 极克制暗角 & D7远雷闷闪(受减弱闪烁开关控)"]
        H4["ForegroundParallax (z=1400) → RainGradeCopy (z=1405, 仅前置读屏+暴雨) → OutdoorRainTint (z=1410) → RainNear (z=1420)"]
    end

    subgraph TOP["世界交互签与 UI 模态层"]
        T1["Prompt (z=1500) → SealOverlay (z=2000) → UILayer (CanvasLayer 50: MainHUD / 弹窗模糊)"]
    end

    BASE --> GROUND --> ACTORS --> HERO_FX --> TOP
```

---

## 2. 统一光源状态更新顺序与轻轨双灯三段积水

### 2.1 单帧确定性更新管线与托管时钟（条款 07、11）

现有 `scripts/world/WorldSceneBase.gd` 在 `_physics_process` 调用 `visual_rig.update_frame(camera)`，而着色器视觉在渲染帧呈现；且 `scripts/autoload/UIManager.gd` 打开手账等弹窗时未设置 `SceneTree.paused`，仅用 `has_modal()` 阻断交互。为此统一时钟与更新顺序如下：

1. **脚本托管唯一时钟 `light_clock`（替代各着色器内置 `TIME`）**：
   - `WorldLightingRig` 维护单调浮点 `light_clock`，遵循 `SceneTree.paused`（以及可选配置 `freeze_on_modal`，默认遵循现有世界时钟，需要打开手账冻结波动或条款 04 锁帧比对时可精确暂停）；
   - 切换 `lighting_quality` **绝不重置 `light_clock` 与灯光相位**；开启 `reduce_flicker` 立即禁止新增强闪，并在 `0.25s` 内将当前波动系数平滑插值至低对比稳态；
   - `0.45s` 时段切换中，持续跨时段点亮的光源（如全天开启的小卖部内灯）保持原相位连续不断，新激活光源按确定性配置 `phase`（无则按 `id.hash()` 派生）初始化。
2. **单帧先算后推顺序（杜绝 1 帧滞后）**：
   - 每帧按严格先后顺序执行：
     `① 确认时间/天气/剧情状态与角色最终位置、朝向、动画帧` → `② WorldLightingRig 在统一渲染帧 _process 入口一次性刷新本帧 _live_lights 权威状态表` → `③ 同帧依次派发至：角色受光 → 方向投影 → 前景灯芯与灯锥 → 地面光斑 → D7 雨帘 → 积水水面亮带`；
   - 基础强度、继承系数与反射倍率**各应用一次**，严禁在脚本与着色器两侧重复乘入波动系数。
3. **退出释放规范（条款 11）**：
   - `WorldLightingRig` 与 `WorldLightParticlesRig` 在 `_exit_tree()` 中彻底断开对 `SystemSettings`、`TimeSystem` 等全局单例的全部信号连接并清空节点引用与状态字典，保证反复切场景与开关手账无重复创建、瞬间强闪或内存增长。

### 2.2 轻轨积水双灯解耦绑定与三段倒影架构（条款 01）

针对现行 `data/config.json` 中轻轨积水 `[900, 1236, 1200, 58, ""]`（横向 `900–2100`，绑定为空）与左右红灯 `floor_x`（`660` / `2533`）全部落在积水区外的真实问题：

1. **数据结构解耦**：
   - 原有光源字段 `lamp_pos` 与 `floor_x` 含义保持绝对不变（不迁就水面移动灯芯或人物受光中心）；
   - 积水配置在兼容旧版 5 元组 `[x, y, w, h, light_id]`（空 `""` 不自动猜灯）的同时，支持按积水扩展 `reflections` 数组（每处 `0–2` 条记录）：
     ```json
     {
       "puddle_index": 0,
       "reflections": [
         {"light_id": "signal_left",  "reflection_x": 1060.0, "reflection_width": 240.0, "reflection_length": 54.0, "reflection_strength": 0.90},
         {"light_id": "signal_right", "reflection_x": 1940.0, "reflection_width": 220.0, "reflection_length": 52.0, "reflection_strength": 0.85}
       ]
     }
     ```
   - `reflection_x / width / length` 均使用场景世界单位（`strength >= 0`），按轻轨底图透视与有效水面目测标定，**禁止机械夹到积水左右边界**；
2. **三段式倒影合成（`PuddleLayer z = -50`）**：
   - **段 1 · 建筑与亮窗背景镜像**：仅 `high / medium` 且 D7 室外启用，按条款 02 `copy_rect` 采样积水上方已绘好的静态背景与 `ambient_windows`；
   - **段 2 · 角色倒影**：继续沿用现有 `WetReflection (z = -45)`，严禁重复绘制产生双影；
   - **段 3 · 状态驱动动态灯带**：`world_puddle_ripple.gdshader` 直接读取同帧 `_live_lights` 中绑定的 0–2 盏灯颜色与实时波动，在各自世界坐标 `reflection_x` 处渲染随水波破碎的亮带；**`low` 档关闭建筑镜像时仍保留该状态亮带**，镜头横移严丝合缝锚定地面，绝无越界与左右串灯。

---

## 3. 角色半纹素帧内 UV、面部树影保护、实墙隔墙与双层投影

严格保持 `avatar.modulate` 与 `PlayerZhiyong/AnimatedSprite2D.modulate` 测试契约色零改动，升级 `shaders/character_env_light.gdshader` 与 `scripts/entities/GroundContactShadow.gd`：

### 3.1 半纹素内缩单帧局部坐标（条款 05）

`PlayerZhiyong`（`2560×896` 多行图集）与含 `action_sheets` 的 `NpcAnchor`（如 `heyigang`）在**初始化、动画替换、切帧、场景重建**时均同步更新 `frame_origin` / `frame_size`（单张立绘为 `(0,0)` / `(1,1)`）：

```glsl
uniform vec2 frame_origin = vec2(0.0, 0.0);
uniform vec2 frame_size   = vec2(1.0, 1.0);
uniform vec2 upper_range  = vec2(0.24, 0.84); // 允许按不同 NPC 身高与留白独立标定
uniform vec2 face_range   = vec2(0.08, 0.34); // 帧内脸部保护区间

// 先判定采样点是否越出当前帧（越界透明），帧内再向四边内缩 0.5 纹素防双线性跨行渗色
float sample_alpha_in_frame(vec2 uv) {
    vec2 f_min = frame_origin;
    vec2 f_max = frame_origin + frame_size;
    float inside = step(f_min.x, uv.x) * step(uv.x, f_max.x)
                 * step(f_min.y, uv.y) * step(uv.y, f_max.y);
    vec2 half_texel = TEXTURE_PIXEL_SIZE * 0.5;
    vec2 safe_uv = clamp(uv, f_min + half_texel, max(f_min + half_texel, f_max - half_texel));
    return texture(TEXTURE, safe_uv).a * inside;
}

vec2  frame_uv     = (UV - frame_origin) / max(frame_size, vec2(0.0001));
float upper_weight = 1.0 - smoothstep(upper_range.x, upper_range.y, frame_uv.y); // GLSL ES3 正序
```

- 角色 `flip_h` 时综合修正水平采样方向，原地转身保持世界光源方向稳定、亮边绝不跳侧。

### 3.2 顶光与双侧光连续过渡 + 实墙隔离与显式门洞
- **顶光主导过渡**：增加上方采样 `top_rim`（通过 `sample_alpha_in_frame`）；按 $u_x = \text{clamp}\!\left(\frac{x_{\text{lamp}} - x_{\text{actor}}}{0.28\,R}, -1, 1\right)$ 连续过渡——远处侧光主导、灯下（$|u_x| \to 0$）侧光渐弱转头顶受光主导；双灯交界连续混合双灯颜色与方向并对总亮度软限幅；
- **保留 A 栋 `115px` 斜向出光偏移**：`store_bulb`（`lamp.x=845`, `floor_x=960`）在地面亮区中心允许鞋面/小腿承接极少量暖底反光（`<= 0.14`），头肩仍由左上方照亮；
- **实墙禁混光 + 显式门洞**：室内 `room_zones` 明确划分实墙边界（严禁隔墙混光）与显式门洞 `doorways`（仅门洞过渡带平滑混入邻室光），覆盖 `ZhiyongHome`、`GulinHome`、`XuyaHome` 并补全 `StairwellA / B` 二维分区。

### 3.3 面部树影最低衰减乘数（条款 06）与分级方向投影
- **树影世界坐标与面部最低乘数**：以顶点 `world_pos` 与统一风场相位采样同源世界树影（镜头平移不跟屏、停步有风动）；脸部保护区（`face_mask` 边缘平滑羽化）**仅限制树影衰减乘数最低为 `0.84`**，绝不抬高绝对 RGB 亮度：
  ```glsl
  float raw_shadow_mul = mix(1.0, shadow_darkness, leaf_mask);
  float final_shadow_mul = mix(raw_shadow_mul, max(raw_shadow_mul, 0.84), face_mask);
  c.rgb *= final_shadow_mul; // 暗处 0.40 最低降为 0.336，绝不发白
  ```
- **双层脚底投影（按 720p 可见度校标世界单位）**：保留脚底接触影不动，另加柔和方向投影（`alpha 0.12–0.24`），长度分级设定：**室内 `15–45`、午后室外 `65–130`、夜间路灯 `35–100` 世界单位**；双灯交界按两灯加权向量平滑过渡主影方向；灯下最短、离开渐隐、遇墙体与台阶边界自动裁短不穿墙。

---

## 4. 全场景共享粒子池（条款 08–10）、6 类灯具与 7 时段剧本

### 4.1 全场景共享上限池与 3+1 精简光粒子分配

高、中、低档**新增光粒子全场景并发硬上限**统一为 **`160 / 100 / 45`**（前后景、全部灯具与瞬时爆发共享同一预算，含画质切换时仍存活的旧粒子；现有基础降雨与脚步粒子单独统计并计入总帧耗时）。预算不足时优先保留主光源核心效果，先缩减远处微虫与装饰微絮：

| 高档典型场景分配示例（合计 `<= 160`） | 具体配额分配 |
| :--- | :--- |
| **D7 轻轨道口夜间** | 双信号灯共享雨帘 `110` 条 + 路面晶点 `40` 个 + 动态预留 `10` = **`160`** |
| **晴天多灯夜景（如 B 栋前院）** | 穿光浮尘 `55` + 飞蛾与微虫合计 `85` + 动态预留 `20` = **`160`** |
| **晴天日间室外（如 A 栋前街）** | 远景微尘 `35` + 穿光显亮金尘与微絮 `105` + 动态预留 `20` = **`160`** |

各体系约束（基于 `CPUParticles2D` + 自定义 `CanvasItem` ShaderMaterial）：
1. **A. 双景深穿光显亮金尘与微絮（`BackDust z=-82` + `BeamSparkDust z=1362`）**：世界坐标采样活跃光体积，暗部隐没、入光点亮（72% 细尘 + 28% 夏末细絮），室内严格裁切在楼板断面之上。
2. **B. 克制夏夜绕灯飞蛾与微虫（条款 09，`z=1362`）**：`slot >= 6` 且非暴雨室外主灯与楼道壁灯启用；**首轮每盏主灯严格按 `2–4` 只明显飞蛾 + `6–12` 只微虫、关闭弧形尾迹起调**，亮部贴近灯光色温；在 `1280×720` 正常游玩距离验清不似闪点、不挡人、不误导交互后再决定是否微调；`low` 档关闭。
3. **C. D7 暴雨灯锥银/红雨帘与路面晶点（`z=1364` & `-38`）**：高斯径向衰减无硬边界，亮度由第 2 节统一状态同频驱动；路面叠精细圆点微溅与水平水光晶点；`FootstepPool` 踩水继承水洼灯色。
4. **D. 修理铺测电微火花（条款 10 · 首轮暂关）**：**仅在张师傅实际维修动作关键帧或指定事件中触发并同步音效**，严禁空屋（如 D3+ 住院期）自燃；鉴于当前仓库 `zhang_shifu` 为静态立绘尚无动作表，**首轮关闭，待推广至修理铺并补齐动作/事件钩子后再单独验收**；`low` 档与 `reduce_flicker == true` 时恒闭。
5. **明确裁剪 4 类**：叙事焦点微芒引导粒、室内冰柜/饭桌微雾、主角穿光惊尘尾流、修理铺常驻焊烟与 D7 贴地扩散红雾。

### 4.2 6 类灯具完整物理原型与默认配置表

**配置生效优先级（世界场景与 `StartupScreen` 严格共用）**：`单灯条目覆盖 > fixture_defaults[fixture_type] > global_fallback`。

| `fixture_type` | 光学形态与动态（已取消 50Hz 混叠与信号提速） | 默认继承（`actor / ground / rain / puddle`） | `reduce_flicker` 行为 | 典型挂载与补全 |
| :--- | :--- | :---: | :--- | :--- |
| **`tungsten_pendant`**（默认） | 三阶暖芯 + 平方柔羽锥 + 门框高光保护地面池 + 极柔低频呼吸 | `0.20 / 0.25 / 0.30 / 0.30` | 锁定 `1.0` 恒定 | 智勇/顾琳/许雅家吊灯床头灯（补全顾琳家右床头灯 `2885, 710`）、A 栋小卖部、二手店 4 灯、张师傅桌灯 |
| **`fluorescent_tube`** | 细长胶囊 SDF 光管（管核 `28–34px`）+ 冷白下照光幕 + 顶板 `clip_rect` 零漏光；**常态稳定（取消 50Hz 模拟），故障闪动仅留给剧情事件** | `0.25 / 0.30 / 0.35 / 0.35` | 锁定 `1.0` 恒定 | 张师傅修理铺顶部与补全下层工作台灯管（`1155, 610`）、悬垂泡（`1070, 474`） |
| **`mercury_streetlamp`** | 冷青白高悬灯芯（无十字星芒，柔雾 `<= 0.05`）+ 宽幅柔羽斜锥 | `0.20 / 0.25 / 0.30 / 0.30` | 锁定 `1.0` 恒定 | B 栋前院左上高压汞灯 |
| **`rail_signal`** | 灼亮猩红核心 + 写实 35mm 横向微眩光（`<= 0.22`）+ **全程恒定 `1.0Hz` 交替脉动**（D8–D10 不提速） | `0.85 / 0.90 / 1.00 / 0.95` | 转为低对比舒缓交替（保留左右辨识度） | 轻轨道口左/右双红警示灯 |
| **`crt_bounce`** | 柔和冷蓝/冷绿扇形散射，模拟电视缓慢明暗起伏（冰柜保持稳态） | `0.65 / 0.70 / 0.00 / 0.00` | 抑制切镜突变，仅留极缓微呼吸 | 顾琳家/许雅家 CRT 电视、智勇家冷饮冰柜（单灯覆盖 `0.20`） |
| **`unstable_corridor`** | 昏黄旧裸泡 + 低频短暂暗闪（不暗示不存在的热区） | `0.75 / 0.75 / 0.00 / 0.00` | 关闭断闪，保持昏黄稳态 | A/B 栋单元楼道壁灯 |

> **居民亮窗基线**：B 栋首轮试 `3–5` 扇亮窗、轻轨试 `2–3` 扇亮窗。

### 4.2.1 A 栋监控摄像头红灯（已确认纳入 · 叙事状态指示灯）

A 栋监控摄像头红灯作为独立**叙事状态指示灯**正式纳入，严格执行以下 9 条契约：
1. **唯一状态依据**：仅读取现有 `LoopSaveManager` 标记 `monitor_broken` 与 `zhang_repaired_monitor`，不引入其它判断条件；
2. **亮灭规则**：初始正常状态（双 `false`）为**微弱红灯常亮**；监控损坏（`monitor_broken == true`）后**完全熄灭**；张师傅修复（`monitor_broken == false && zhang_repaired_monitor == true`）后**恢复微弱红灯常亮**；
3. **冲突优先级**：当 `monitor_broken` 与 `zhang_repaired_monitor` 异常同时为 `true` 时，**优先执行损坏熄灭逻辑**（与既有 `narrative_states.monitor` 规则顺序完全一致）；
4. **全路径自动同步**：在**周目重启（`loop_restarted`）、读档（`save_loaded`）、场景切换、时间/事件刷新及剧情标记变更**时自动刷新同步（建议在 `LoopSaveManager.set_flag()` 补发轻量化只读信号 `flag_changed(key, value)`，监听方在 `_exit_tree()` 彻底断连）；
5. **全画质保留**：属于叙事状态指示灯，**高、中、低三档画质均保留**；
6. **视觉与系统隔离**：**不参与**人物受光、方向投影、地面/积水反射与交互提示（不入 `_live_lights` 照明计算，不挂热区），**不采用周期性闪烁**（恒定微弱红点）；
7. **与小卖部监控一致**：共用同一状态解析函数，确保与 `ZhiyongHome` 小卖部监控设备（`NarrativeStateLayer/MonitorState`）状态时刻完全一致；
8. **实装位置核对与 B 栋绝对隔离**：
   - **`StreetResidentialA`（A 栋室外）**：已核对冻结底图 `building_a_{day,night}.png`，右侧石阶旁电线杆上存在实绘白色枪式摄像头，镜头中心约 `(2886, 366)`（红灯候选锚点 `(2890, 364)`，Step 0 实机微调确认后直接挂载微弱常亮红点）；
   - **`StairwellA`（A 栋楼道）**：已核对冻结底图 `stairwell_unit_{day,night}.png`（与 `StairwellB` 共用），底图**缺少摄像头主体**；推广至 `StairwellA` 时须补充独立摄像头主体资产并仅在 `world_kind == "StairwellA"` 动态挂载，**严禁修改共享底图或配置在 `@StairwellA` 复用段中，禁止误同步至 `StairwellB`**；
9. **零存档/剧情侵扰**：**不新增任何存档字段**，**不修改**现有监控维修条件与剧情推进逻辑。

### 4.3 7 时段光色剧本、D1–D10 节奏与 `StartupScreen` 联动
- **常规切换守住 `0.45s`**：兼顾时间循环手感与 `smoke_test.gd` 0.55s 快照释放断言；
- **7 时段分层**：`Slot 1` 清冷晨曦 → `Slot 2` 中性上午 → `Slot 3` 明朗正午（影最短）→ `Slot 4` 微暖斜光 → `Slot 5` 暖金午后（影适度拉长）→ **`Slot 6` 蓝调暮色（留微天光、突出店铺亮灯）** → **`Slot 7` 冷靛蓝晚间（收窄局部暖光、留居民生活灯、防过早深夜感）**；
- **D1–D10 节奏**：D1–D3 温暖日常；D4–D6 仅指定事件短暂遮光、无常驻误导；D7 统一冷色防肤色发灰 + 湿地面三段反射 + 受控远雷双峰闷闪（天际上限 `<= 0.20`，室内仅窗洞切影）；D8–D10 仅在关键处收窄暖光范围，**绝不全局压黑影响找线索**；
- **`StartupScreen`**：在 `WorldBackdrop` 下挂载 `StartupLightingFX`（严夹在 `ReadabilityDim` 与 `ForegroundPoles` 之间），复用统一灯具默认表并实时响应 `lighting_quality` 与 `reduce_flicker`。

---

## 5. `SystemSettings` 双独立开关与纯程序化贴图热插拔接口

### 5.1 `SystemSettings` 与「画面」次级页布局（零新 UI 美术依赖）
- **`scripts/autoload/SystemSettings.gd`**（保持 `version: 1` 原子落盘与旧存档 `user://system_settings.json` 缺键自动补全，100% 兼容 `SETTINGS 01..08`）：
  1. `lighting_quality: String`（`"high" / "medium" / "low"`；测试起点 `"medium"`，出厂默认档由目标集显实测定）+ `signal lighting_quality_changed(quality: String)`；
  2. `reduce_flicker: bool`（默认 `false`）+ `signal reduce_flicker_changed(enabled: bool)`（与性能解耦的独立无障碍开关）。
- **`scripts/ui/SystemSettingsOverlay.gd`**（`DisplaySubPanel`，复用 `bar_clue_strip.png` 与铜拨片）：
  - `display_row`: `[410, 224, 840, 108]`（窗口 / 全屏）
  - **`lighting_row`**: `[410, 344, 840, 108]`（光影画质：高 / 中 / 低，切换不重置灯闪相位）
  - **`flicker_row`**: `[410, 464, 840, 108]`（减弱闪烁：标准 / 减弱，开启立即禁新强闪并平滑过渡）
  - `display_hint`: `[420, 586, 820, 84]`（合并画幅、当前画质与护眼动态说明）。

### 5.2 分档能力矩阵与建议 GPU 耗时参考目标

| 指标 / 特性 | `high`（高） | `medium`（中 · 测试起点） | `low`（低） |
| :--- | :---: | :---: | :---: |
| 新增光效 GPU 耗时参考目标（60 FPS = `16.67ms`） | `<= 3.0 ms` | `<= 1.5 ms` | `<= 0.5 ms` |
| 新增光效屏幕复制次数（晴天 / D7 室外） | `1` / `2–3` | `1` / `2–3` | **`0` / `0`**（不计既有雨罩） |
| 局部包围盒遮挡步进光束 | `12` 步抖动（盲测有收益再评上调） | `8` 步抖动 | 纯解析柔光束（无读屏） |
| 零失真局部增量重光照 + 重叠统一合成 | 开启（含局部微溢光） | 开启（无溢光采样） | 关闭 |
| D7 三段式积水倒影 | 建筑镜像（5-tap）+ 状态亮带 | 建筑镜像（3-tap）+ 状态亮带 | 仅涟漪 + 状态亮带 |
| 全场景共享光粒子并发硬上限 | **`<= 160` 颗** | **`<= 100` 颗** | **`<= 45` 颗**（关飞蛾/雨帘） |
| 角色半纹素帧内 UV + 顶/双侧光 + 实墙隔墙 + 世界树影 | 全开启 | 全开启 | 留双光与隔墙，关树影采样 |
| A 栋监控摄像头红灯（叙事状态指示灯） | **保留**（微弱常亮，不闪烁） | **保留**（微弱常亮，不闪烁） | **保留**（微弱常亮，不闪烁） |

### 5.3 纯程序化落地 + 4 大外部贴图热插拔接口（`WorldLightingAssets.gd`）
第一版 **0 外部 PNG 依赖**纯程序化直接落地；`data/config.json -> world_visual.lighting_v2.texture_overrides` 预留 4 个插槽指向 `res://assets/visual_polish/lighting/`（严禁改动冻结的 `assets/scenes/fx/fx_*.png`）：
- `dust_particle`（`32×32` RGBA，回退程序化径向高斯亮核）
- `fluff_particle`（`32×16` RGBA，回退程序化柔和细絮）
- `moth_sprite`（`64×32` 2 帧 RGBA，回退解析 V 翅拍动 SDF）
- `spark_streak`（`16×64` RGBA，回退程序化白热尖端细条）

---

## 6. `data/config.json` 建议增量数据结构（尚未写入仓库）

```json
"world_visual": {
  "version": 1,
  "lighting_v2": {
    "enabled": true,
    "freeze_on_modal": false,
    "highlight_guard_range_srgb": [0.58, 0.90],
    "face_shadow_min_mul": 0.84,
    "rail_streak_max": 0.22,
    "thunder_interval_sec": [14.0, 28.0],
    "thunder_max_alpha": 0.20,
    "texture_overrides": {
      "dust_particle": "",
      "fluff_particle": "",
      "moth_sprite": "",
      "spark_streak": ""
    },
    "global_fallback": {
      "fixture_type": "tungsten_pendant",
      "inherit": {"actor": 0.20, "ground": 0.25, "rain": 0.30, "puddle": 0.30}
    },
    "fixture_defaults": {
      "tungsten_pendant":   {"inherit": {"actor": 0.20, "ground": 0.25, "rain": 0.30, "puddle": 0.30}},
      "fluorescent_tube":   {"inherit": {"actor": 0.25, "ground": 0.30, "rain": 0.35, "puddle": 0.35}},
      "mercury_streetlamp": {"inherit": {"actor": 0.20, "ground": 0.25, "rain": 0.30, "puddle": 0.30}},
      "rail_signal":        {"inherit": {"actor": 0.85, "ground": 0.90, "rain": 1.00, "puddle": 0.95}},
      "crt_bounce":         {"inherit": {"actor": 0.65, "ground": 0.70, "rain": 0.00, "puddle": 0.00}},
      "unstable_corridor":  {"inherit": {"actor": 0.75, "ground": 0.75, "rain": 0.00, "puddle": 0.00}}
    },
    "particle_budgets": {
      "high":   {"max_total": 160, "moth_per_lamp": [2, 4], "midge_per_lamp": [6, 12], "moth_trails": false, "enable_rain_cones": true,  "enable_thunder": true},
      "medium": {"max_total": 100, "moth_per_lamp": [2, 3], "midge_per_lamp": [4, 8],  "moth_trails": false, "enable_rain_cones": true,  "enable_thunder": true},
      "low":    {"max_total": 45,  "moth_per_lamp": [0, 0], "midge_per_lamp": [0, 0],  "moth_trails": false, "enable_rain_cones": false, "enable_thunder": false}
    },
    "room_zones": {
      "ZhiyongHome": {
        "rooms": [{"id": "shop", "x": [330, 1410]}, {"id": "living_bed", "x": [1410, 2930]}],
        "doorways": [{"between": ["shop", "living_bed"], "x": 1410, "half_width": 65}]
      },
      "GulinHome": {
        "rooms": [{"id": "main", "x": [140, 2060]}, {"id": "bedroom", "x": [2060, 2890]}],
        "doorways": [{"between": ["main", "bedroom"], "x": 2060, "half_width": 65}]
      },
      "XuyaHome": {
        "rooms": [{"id": "main", "x": [150, 2060]}, {"id": "bedroom", "x": [2060, 2866]}],
        "doorways": [{"between": ["main", "bedroom"], "x": 2060, "half_width": 65}]
      },
      "StairwellA": {
        "rooms": [{"id": "entry_corridor", "rect": [120, 280, 1420, 820]}, {"id": "stair_bay", "rect": [1540, 240, 1340, 860]}],
        "doorways": [{"between": ["entry_corridor", "stair_bay"], "x": 1540, "half_width": 85}]
      },
      "StairwellB": "@StairwellA"
    },
    "puddle_reflections": {
      "TramCrossing": [
        {
          "puddle_index": 0,
          "reflections": [
            {"light_id": "signal_left",  "reflection_x": 1060.0, "reflection_width": 240.0, "reflection_length": 54.0, "reflection_strength": 0.90},
            {"light_id": "signal_right", "reflection_x": 1940.0, "reflection_width": 220.0, "reflection_length": 52.0, "reflection_strength": 0.85}
          ]
        }
      ]
    },
    "narrative_indicators": {
      "building_a_cctv_outdoor": {
        "world_kind": "StreetResidentialA",
        "kind": "monitor_camera_led",
        "led_pos": [2890.0, 364.0],
        "led_radius_px": 5.0,
        "led_color": "#d6362e",
        "steady_alpha_day": 0.42,
        "steady_alpha_night": 0.78,
        "requires_body_asset": false,
        "preserve_all_quality_tiers": true,
        "affects_lighting_or_interaction": false,
        "status_flags": {"broken": "monitor_broken", "repaired": "zhang_repaired_monitor"}
      },
      "building_a_cctv_stairwell": {
        "world_kind": "StairwellA",
        "kind": "monitor_camera_led",
        "requires_body_asset": true,
        "body_asset_path": "",
        "preserve_all_quality_tiers": true,
        "affects_lighting_or_interaction": false,
        "forbid_world_kinds": ["StairwellB"],
        "status_flags": {"broken": "monitor_broken", "repaired": "zhang_repaired_monitor"}
      }
    }
  }
}
```

---

## 7. 三场景正交样板实施路径、验收标准与回归红线

### 7.1 三大样板验证矩阵（通过后再决定推广其余 7 场景与启动页）

| 样板 | 必做固定动作与对照 | 对应核心条款 |
| :--- | :--- | :---: |
| **样板 1：家属院 A（日 + 夜）** | 暗处进灯 → `x≈845` 原地转身 → 经 `x≈960` 地面亮区走向楼梯 → 原路折返；切换待机/侧跑/正背向/持杯并对照一名成人 NPC；核验右侧电线杆摄像头红灯 4 种标记组合（正常/损坏/修复/双 `true` 损坏优先）及高中低三档均保留、不闪烁、不参与受光投影；如无自然双光束重叠则临时安排双光束交换绘制顺序对照 | 条款 `03–09` + 监控红灯 9 条 |
| **样板 2：智勇家（夜间）** | 货架、实墙两侧、门洞、餐桌与床头折返；核验小卖部监控状态与样板 1 室外红灯在切场景、读档、周目重启、标记变更时完全一致；反复切场景、开关手账、切换画质与减弱闪烁 | 条款 `04–07、11` + 监控一致性 |
| **样板 3：轻轨道口（D7 暴雨夜）** | 分别单开左灯、单开右灯、双灯交替；镜头左右极限横移；与 NPC 同框进出积水；连续开关手账与二级弹窗；记录各档粒子峰值与复制面积 | 条款 `01、02、04、07、08、11` |

### 7.2 单变量实施顺序与交付清单

```mermaid
flowchart LR
    S0["Step 0: 基线与前置\n录制现版运行基线与帧耗时\n敲定帧坐标/光源状态/读屏与反射标定"]
    S1["Step 1: 角色受光与隔墙\n半纹素帧内UV / 顶+双侧光 / 实墙门洞\n通过两级零增量对照"]
    S2["Step 2: 方向投影与地面光斑\n分级世界单位长度 / 双灯投影平滑\n高光保护门框遮罩"]
    S3["Step 3: 树影、局部光束与三段积水\n重叠统一合成 / 12vs8步盲测\nD7读屏刷新与弹窗回归"]
    S4["Step 4: 共享池光粒子与远雷\n飞蛾2-4初值 / 160-100-45硬控\n减弱闪烁开关 + 目标集显P95实测"]
    S5["Step 5: 三样板评审通过后\n推广其余7场景 + StartupScreen\n+ SystemSettings UI + smoke_test全量回归"]
    S0 --> S1 --> S2 --> S3 --> S4 --> S5
```

- **推广前必交材料**：每个样板提交「同机位前后截图 + 短录屏 + 已知问题清单 + 分档性能表」；
- **性能实测记录口径**：覆盖 `1280×720`（游玩可读性）、`1920×1080`（发丝/衣边/文字边缘）与至少一台目标集显设备；记录硬件、画质、垂直同步状态、固定路线、**帧耗时中位数与 P95、可获得的 GPU 耗时（缺计时标注未测，不用总帧耗时替代）、单独标记的首次加载峰值、实际屏幕复制次数与复制面积**；
- **取舍与降级优先级**：
  1. 若出现角色消失、跨帧杂边、反射越界或重叠光束互相覆盖 → 立即阻断并先修复对应模块；
  2. 若地面光斑致底图发白 → 优先减弱或撤除该处光斑；若投影穿墙 → 先缩长度再评估逐场景遮罩；
  3. 若超 GPU 参考目标（`3.0 / 1.5 / 0.5 ms`）→ 依次「收紧光束包围盒 → 关局部微溢光 → 降步进采样数」，始终保人物受光、隔墙与探索可读性；
- **仓库与测试红线**：0 修改 16 张世界底图与 `assets/scenes/` 46 个冻结文件；0 修改 10 个 `scenes/world/*.tscn`；保持既有节点名、灯芯居中、绝对 Z 值、`BackgroundDay/Night.modulate == WHITE`、角色 `modulate` 契约、`0.45s` 快照释放、`SETTINGS 01..08` 旧设置兼容及隔离存档运行 `tests/smoke_test.gd` 全部通过。
