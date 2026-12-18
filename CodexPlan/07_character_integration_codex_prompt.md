# Codex 启动提示词 — 角色立绘包接入与破损立绘/头像修复

下方提示词已与 [06_character_integration_plan.md](./06_character_integration_plan.md) 完全对齐，可直接复制发送给 **Codex** 执行工程落地与验收。

---

## 直接复制发送给 Codex 的启动提示词

```text
请先阅读项目根目录 AGENTS.md 以及 CodexPlan/06_character_integration_plan.md，然后严格按照该方案在 Godot 4.7 项目中完成《十日伯劳记》「角色驻场/角色idle」立绘包接入、世界场景驻场站位优化与受损半身立绘/头像修复。

核心硬约束（务必逐条核对）：
1. 源目录绝对只读：严禁修改或删除 角色驻场/、角色基础形象/、美术/、智勇Sprite_Sheet/ 内的任何文件，也不要复制原 .import 文件。
2. 保留资产保护边界：
   - 保留 heyigang、zhengxiuxiu、gulin、xuya、wanqing、wangxiufang、zhaojianguo 这 7 名角色的现有 *_bust.png 与 *_avatar.png 不动；
   - 保留 tang_hui 的黑色剪影 *_bust.png 与 *_avatar.png 不动（仅补充其 idle 驻场立绘）；
   - 保留 assets/characters/player/zhiyong_*.png 与 PlayerZhiyong.gd 的 6/8/8 帧动画结构不动。
3. 使用 Windows PowerShell + .NET System.Drawing 编写一次性离线图像处理脚本（本机未安装 Python，勿依赖 python/PIL；临时脚本放 tests/.runtime/ 并在处理后清理）：
   - 将 角色驻场/角色idle/ 下 27 张透明 PNG 等比规范化导出至 assets/characters/idle/<npc_id>_idle.png（单人 512×768 RGBA，内容高 716 px、脚底固定对齐 y=748；注意 03郑秀秀 原图为 348×1017、01智勇 原图为 1664×2496，必须严格等比不拉伸）；
   - 由对应父母双方立绘左右并排合成为 4 张双人驻场图（chen_parents、zhou_parents、xuya_parents、gulin_parents，768×768 RGBA，脚底同样对齐 y=748）；
   - 使用 角色驻场/角色idle/ 的干净透明原图，裁切修复除上述 7 人与 tang_hui 之外其余 23 个角色破损的 assets/characters/portraits/*_bust.png（1024×1024）与 assets/characters/avatars/*_avatar.png（256×256），彻底消除米黄背景残片、横线与抠穿白洞。
4. 更新数据表与场景脚本：
   - 在 data/npcs.json 为全部 31 个 NPC 补充 idle_path、world_height_px（儿童约 240–286 px 对齐主角 282 px，成年女约 336–352 px，成年男约 356–374 px）、idle_facing（"left"/"right"）；
   - 在 data/config.json 新增 scene_npcs 配置段（各场景精确站位、安全兜底槽位与常驻/时段条件）；
   - 升级 scenes/entities/NpcAnchor.tscn 与 scripts/entities/NpcAnchor.gd：保留节点名 AvatarSprite，优先加载 idle_path 并按 world_height_px / 716.0 等比缩放、脚底对齐地面、caption 上移到头顶上方、放大全身碰撞盒、支持靠近面向玩家转向与昼夜/暴雨色调调制；
   - 升级 scripts/world/WorldSceneBase.gd：任务/事件优先占位 + 数据驱动常驻/时段 NPC 补充（如张师傅住院隐藏、玩耍时段玩伴、D10 电车道口警官与司机），防重叠微错开，并正确设置背景/角色 Y-Sort 层级与封条顶层层级，确保不抢占门口 E 键交互。
5. 扩展 tests/smoke_test.gd（保留原有第 1–10 组全部测试与 assertions 不动）：
   - 校验全部 31 个 NPC 的 idle_path、标准尺寸（512×768 / 768×768）、透明通道、儿童/成人身高分层、重建头像去底洁净度，以及 S0/S1/S12/S9 场景 NpcAnchor 加载与头顶 caption 位置；严格使用 res://tests/.runtime/smoke_loop.json 隔离存档。

完成后必须依次执行以下两条命令验证通过（使用项目旁边的 Godot 4.7.2 控制台版）：
1) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
2) & "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"

最终回复请列出修改与新增文件清单、两条命令的实际输出摘要以及 [SMOKE] 断言结果。
```
