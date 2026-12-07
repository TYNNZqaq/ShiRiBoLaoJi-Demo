# 角色驻场接入与形象修复验收记录

完成 27 张单人 idle（512×768）与 4 张父母合图（768×768），全部使用 RGBA；单人内容高716、脚底边界748。重建23张1024×1024半身图和23张256×256头像。

## 修改的代码、场景与数据文件

- `data/npcs.json`
- `data/config.json`
- `scenes/entities/NpcAnchor.tscn`
- `scripts/entities/NpcAnchor.gd`
- `scripts/entities/InteractHotspot.gd`
- `scripts/world/WorldSceneBase.gd`
- `scripts/autoload/UIManager.gd`
- `tests/smoke_test.gd`

## 新增的驻场图与导入元数据

下列31张PNG均新增；各自同名 `.png.import` 由 Godot 4.7.2 生成，未复制任何源目录的 `.import`。

- `assets/characters/idle/cai_ayi_idle.png`
- `assets/characters/idle/chen_father_idle.png`
- `assets/characters/idle/chen_mother_idle.png`
- `assets/characters/idle/chen_parents_idle.png`
- `assets/characters/idle/chen_xiaowen_idle.png`
- `assets/characters/idle/doudou_idle.png`
- `assets/characters/idle/gu_yiwei_idle.png`
- `assets/characters/idle/gulin_idle.png`
- `assets/characters/idle/gulin_father_idle.png`
- `assets/characters/idle/gulin_mother_idle.png`
- `assets/characters/idle/gulin_parents_idle.png`
- `assets/characters/idle/he_zhiyong_idle.png`
- `assets/characters/idle/heyigang_idle.png`
- `assets/characters/idle/lao_wu_idle.png`
- `assets/characters/idle/li_jingguan_idle.png`
- `assets/characters/idle/tang_hui_idle.png`
- `assets/characters/idle/tram_driver_idle.png`
- `assets/characters/idle/wangxiufang_idle.png`
- `assets/characters/idle/wanqing_idle.png`
- `assets/characters/idle/xuya_idle.png`
- `assets/characters/idle/xuya_father_idle.png`
- `assets/characters/idle/xuya_mother_idle.png`
- `assets/characters/idle/xuya_parents_idle.png`
- `assets/characters/idle/zhang_shifu_idle.png`
- `assets/characters/idle/zhao_dazhuang_idle.png`
- `assets/characters/idle/zhaojianguo_idle.png`
- `assets/characters/idle/zhengxiuxiu_idle.png`
- `assets/characters/idle/zhou_father_idle.png`
- `assets/characters/idle/zhou_mother_idle.png`
- `assets/characters/idle/zhou_parents_idle.png`
- `assets/characters/idle/zhou_qingqing_idle.png`

## 重建的半身图与头像

- `assets/characters/portraits/cai_ayi_bust.png`
- `assets/characters/avatars/cai_ayi_avatar.png`
- `assets/characters/portraits/chen_father_bust.png`
- `assets/characters/avatars/chen_father_avatar.png`
- `assets/characters/portraits/chen_mother_bust.png`
- `assets/characters/avatars/chen_mother_avatar.png`
- `assets/characters/portraits/chen_parents_bust.png`
- `assets/characters/avatars/chen_parents_avatar.png`
- `assets/characters/portraits/chen_xiaowen_bust.png`
- `assets/characters/avatars/chen_xiaowen_avatar.png`
- `assets/characters/portraits/doudou_bust.png`
- `assets/characters/avatars/doudou_avatar.png`
- `assets/characters/portraits/gu_yiwei_bust.png`
- `assets/characters/avatars/gu_yiwei_avatar.png`
- `assets/characters/portraits/gulin_father_bust.png`
- `assets/characters/avatars/gulin_father_avatar.png`
- `assets/characters/portraits/gulin_mother_bust.png`
- `assets/characters/avatars/gulin_mother_avatar.png`
- `assets/characters/portraits/gulin_parents_bust.png`
- `assets/characters/avatars/gulin_parents_avatar.png`
- `assets/characters/portraits/he_zhiyong_bust.png`
- `assets/characters/avatars/he_zhiyong_avatar.png`
- `assets/characters/portraits/lao_wu_bust.png`
- `assets/characters/avatars/lao_wu_avatar.png`
- `assets/characters/portraits/li_jingguan_bust.png`
- `assets/characters/avatars/li_jingguan_avatar.png`
- `assets/characters/portraits/tram_driver_bust.png`
- `assets/characters/avatars/tram_driver_avatar.png`
- `assets/characters/portraits/xuya_father_bust.png`
- `assets/characters/avatars/xuya_father_avatar.png`
- `assets/characters/portraits/xuya_mother_bust.png`
- `assets/characters/avatars/xuya_mother_avatar.png`
- `assets/characters/portraits/xuya_parents_bust.png`
- `assets/characters/avatars/xuya_parents_avatar.png`
- `assets/characters/portraits/zhang_shifu_bust.png`
- `assets/characters/avatars/zhang_shifu_avatar.png`
- `assets/characters/portraits/zhao_dazhuang_bust.png`
- `assets/characters/avatars/zhao_dazhuang_avatar.png`
- `assets/characters/portraits/zhou_father_bust.png`
- `assets/characters/avatars/zhou_father_avatar.png`
- `assets/characters/portraits/zhou_mother_bust.png`
- `assets/characters/avatars/zhou_mother_avatar.png`
- `assets/characters/portraits/zhou_parents_bust.png`
- `assets/characters/avatars/zhou_parents_avatar.png`
- `assets/characters/portraits/zhou_qingqing_bust.png`
- `assets/characters/avatars/zhou_qingqing_avatar.png`

以上46张PNG已重新导入；其关联导入元数据及缓存由Godot正常维护。保护的8组半身图/头像没有覆盖。

## 两条指定命令的实际结果

引擎：Godot Engine v4.7.2.stable.official.ed1daf0bf。

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" --import
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

- 第一条：真实项目导入77张新建/重建PNG；退出码0，ERROR/WARNING均为0。完整输出：`tests/.runtime/character-import.log`。
- 第二条：初次运行暴露了新增测试的Autoload提前编译及自然透明区域误判；已修复新增测试并全量复跑。最终退出码0，ERROR/WARNING均为0。完整最终输出：`tests/.runtime/character-smoke.log`。

```text
[SMOKE] 11/11 角色 idle、修复头像与数据驱动驻场
[SMOKE] 角色验收：31 idle、23 bust/avatar、4父母合图、S0/S1/S12/S9
[SMOKE] 1691 ASSERTIONS PASSED
[SMOKE] ALL TESTS PASSED!
```

原第1–10组及断言与接入前最新快照逐字一致，仅追加第11组与调用。存档始终使用 `res://tests/.runtime/smoke_loop.json`。

## 保护边界与清理

- 四个源目录文件共190个（95份原图及95份原始.import）：文件集合与SHA256全部一致，新增/删除/改写均为0。
- 8组保护半身图/头像、2张主角序列帧、PlayerZhiyong.gd、DialogueOverlay.gd合计20个文件：SHA256全部一致。连同源目录共210个保护文件无变化。
- 原NPC字段、现有config配置段语义比对一致；只增加角色接入字段及scene_npcs配置。保留现有StartupScreen工作。
- 源目录旧元数据使用streamed_texture_2d；官方4.7.2导入时临时注册兼容导入器，并用只读文件句柄保护210个文件。导入后已还原project.godot原始字节并删除临时插件。直接再次执行官方导入仍需兼顾此旧元数据兼容问题。
- 一次性PowerShell图像脚本、隔离导入探针、预览脚本/场景已清理；保留日志、资产审计JSON与检查图。

## 街景实际画面核对

通过隔离预览装载已保存的Main.tscn与D1_5街景，使用IDE引擎4.7.1.rc捕获1280×720三帧；退出码0、运行错误0。已查看画面，儿童/成人高度、脚底基线与头顶caption符合配置。此截图检查不替代上述官方4.7.2命令。

![D1_5角色驻场检查](.runtime/character-world.png)
