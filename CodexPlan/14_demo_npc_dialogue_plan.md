# 《十日伯劳记》Demo 暂替 NPC 对话内容设计与 Codex 接入方案

> **文档定位**：供 **Codex** 在项目根目录直接落地的 Godot `4.7.2` 数据表与 UI 接入规范。  
> **核心目标**：为当前 **C 类任务 Demo 体验版**提供一套**符合 90 年代末老厂家属院生活质感、与 C 类线索（模糊信息 / 烟雾弹）严丝合缝、全交互入口零遗漏**的暂替 NPC 对话文本（独立存放于 `res://data/demo_dialogues.json`），并在 `DialogueOverlay.gd` 中通过特性开关 `demo_mode.use_temp_dialogues` 动态启用；后期正式剧本实装或关闭 Demo 模式时可 **1 秒一键取缔、零残留**。

---

## 1. 设计原则与「一键取缔」隔离架构

### 1.1 内容创作准则（合理、克制、零剧透）
1. **时代口吻贴合**：采用 1999–2000 年前后国企老厂家属院熟人邻里与 9 岁男孩何智勇对话的自然口吻（攒零花钱买磁带机、汽水冰柜、水仙花盆、新华字典、旧报纸废品、搪瓷缸与睡前甜牛奶），不出现违和的网络用语。
2. **任务与线索精准咬合**：
   - **14 项 C 类零工（`C-01` ~ `C-14`）**均提供 **「首次完成台词（`first`）」** 与 **「次日复刷台词（`repeat`）」**：首次完成采用 **2 拍短对话**（第 1 拍交代干活日常并发放零花钱，第 2 拍顺嘴带出对应 `CLUE_C01`~`CLUE_C14` 的模糊异样或邻里烟雾弹）；复刷采用 **1 拍简短寒暄**（符合复刷只给钱不重复给线索的机制）。
   - **全场景常驻交互全覆盖**：覆盖全部驻场与室内户主 NPC 的 `visit`（日常拜访）、`inquiry`（打听）、`play_talk`（玩耍时段小伙伴闲聊），以及 `meal`（午/晚饭）、`sleep`（睡觉）、`monitor`（监控）、`buy_tape`（二手店买磁带机）、`hospital`（探望张师傅）和可选热点事件（`A_1`、`A_3`~`A_8`），确保玩家在 Demo 任意角落点击任何交互均不会撞见突兀的 `"无"`。
3. **严格适配羊皮纸对话框安全区（防溢出硬指标）**：
   - 经对 `res://assets/ui/widgets/dialogue_panel_full.png`（渲染框 `Rect2(448, 800, 1024, 203)`）像素级测量，顶部暗红皮革名牌下方的泛黄撕边羊皮纸安全正文区为 **`Rect2(556, 876, 780, 78)`**；
   - 使用主字体 `LXGWWenKai-Regular.ttf`（`24px`，深褐墨水色 `#322820`）时，单行容纳 `31` 个汉字、两行容纳 `60` 个汉字；本表**每一拍（每一页）严格控制在 `24 ~ 52` 字以内**，从根源上杜绝文字压名牌、出撕边或撞右下角确认提示。

### 1.2 物理隔离架构（不污染正式数据表）
- **不改写** `data/tasks_c.json`、`data/events_d1_d4.json` 中原有的 `"dialogue_text": "无"` 字段；
- **独立新建** `res://data/demo_dialogues.json` 存放全部 Demo 暂替对白；
- **双轨无损测试**：
  - 当 `GameConfig.is_demo_dialogue_enabled() == false`（如 `smoke_test.gd` 第 1~12 组正式管线调用 `set_demo_mode_override(false)` 时）：`DialogueOverlay.gd` **100% 保持原有 `36px` 居中单字 `"无"`**（既有第 9 组 `BodyLabel.text == "无"` 断言零改动通过）；
  - 当 `GameConfig.is_demo_dialogue_enabled() == true`（Demo 默认运行态）：`DialogueOverlay.gd` 自动加载 `demo_dialogues.json` 对应台词并支持多拍点击翻页。

---

## 2. 完整暂替对话表（直接写入 `data/demo_dialogues.json`）

新建 [data/demo_dialogues.json](../data/demo_dialogues.json)，完整写入以下 JSON 内容：

```json
{
  "schema_version": "1.0-demo-temp",
  "note": "Demo 阶段暂替 NPC 对话表；正式版开发时可将 config.json 中 demo_mode.use_temp_dialogues 设为 false 或直接删除本文件。",
  "tasks": {
    "C-01": {
      "speaker_id": "heyigang",
      "title": "在家看店",
      "first": [
        "冰柜里的汽水摆齐就行，别乱翻账本底下的抽屉。诺，两块五拿去，别全买零食。",
        "这小卖部咱家守了整八年，街坊买包盐都顺手……谁也别想劝咱搬走。去玩吧，别在花坛边疯跑。"
      ],
      "repeat": [
        "今天货架擦得挺利索。这两块五揣好，门口花坛刚浇过水，离远点走。"
      ]
    },
    "C-02": {
      "speaker_id": "cai_ayi",
      "title": "替蔡姨取物",
      "first": [
        "多亏你替姨跑这一趟，刚下夜班腿都快断了。三块五零钱拿着，攒你的磁带机去吧。",
        "啧，袖口又蹭上暗印子了……三楼顾家那丫头大清早就在弹琴，吵得人脑仁疼，早晚得上去说说。"
      ],
      "repeat": [
        "包裹放鞋柜上就行，省得姨再下楼。这三块五拿着，下回见着顾家丫头替姨劝她小点声。"
      ]
    },
    "C-03": {
      "speaker_id": "wanqing",
      "title": "陪万青买花",
      "first": [
        "谢谢你帮姐姐拎花桶，小琳最喜欢新鲜玫瑰了。这两块五给你买汽水喝。",
        "说起来……你们院门口那个旧花坛修得真厚实，每次路过总觉得那块土色和别处不太一样。"
      ],
      "repeat": [
        "今天花店挑的洋桔梗真精神，辛苦小帮手啦，这两块五收好。"
      ]
    },
    "C-04": {
      "speaker_id": "zhang_shifu",
      "title": "整理维修工具",
      "first": [
        "六角扳手和绝缘胶布分格放好就行，你小子手脚比大壮麻利多了。这三块钱拿去攒着。",
        "对了，铁盒角上那半截旧女式发卡别扔——前阵子修院里花坛排水沟从深土里翻出来的，怪邪门。"
      ],
      "repeat": [
        "零件盒归置得清清楚楚，帮了大忙喽。拿着这三块钱，下楼慢点别踩空。"
      ]
    },
    "C-05": {
      "speaker_id": "gulin",
      "title": "陪顾琳练琴",
      "first": [
        "这首练习曲总算没弹错音！谢谢你帮我翻谱子，妈妈给的零花钱分你两块五。",
        "刚才四楼蔡阿姨又在门外重重跺脚敲门，脸色凶得很……我明明已经踩了弱音踏板嘛。"
      ],
      "repeat": [
        "有你在旁边记节拍稳多了，这两块五归你啦，等买到磁带机记得借我听一首！"
      ]
    },
    "C-06": {
      "speaker_id": "chen_parents",
      "title": "卖旧报废品",
      "first": [
        "这几捆旧晚报和纸壳沉得很，多亏智勇搭把手抬到收购站。给，分你三块二辛苦费！",
        "翻旧报还看到九八年厂报呢——当年厂里那位顶优秀的单身女大学生说辞职南下，之后就再没音讯喽。"
      ],
      "repeat": [
        "阳台空瓶子和废纸板总算清干净了，这三块二拿好，替叔叔阿姨谢谢你爸妈。"
      ]
    },
    "C-07": {
      "speaker_id": "zhaojianguo",
      "title": "替赵爷跑腿",
      "first": [
        "劳驾你小子替爷爷把修好的收音机电池捎回来，腿脚不饶人喽。这两块二拿去买冰棍。",
        "听听外头电车哐当哐当吵得哟……也就你爸妈怪脾气，八年前偏偏挑这儿盘下小卖部，一天没挪过窝。"
      ],
      "repeat": [
        "茶叶包捎到了，还是老街坊的孩子懂事。这两块二揣兜里，过道口看清红绿灯啊。"
      ]
    },
    "C-08": {
      "speaker_id": "zhou_parents",
      "title": "搬快递上楼",
      "first": [
        "三楼没电梯，这两箱日用品可算搬上来了。来，智勇拿着这两块五跑腿费！",
        "最近天黑可别在院里瞎转——前两晚我们下班瞧见花坛边蹲着个矮个子黑影乱刨土，八成是外头流窜的小贼。"
      ],
      "repeat": [
        "这趟邮包轻省不少，多谢智勇帮忙搭手，两块五零钱拿好啊。"
      ]
    },
    "C-09": {
      "speaker_id": "cai_ayi",
      "title": "商业街看摊",
      "first": [
        "替姨盯了半天杂货摊，嗓子都干了吧？这三块三拿着，比在你爸店里看柜台大方多了吧。",
        "这两天街口不太平，听说有外地贼摸进院里偷金耳环；昨晚下过露水路滑，害得姨这双胶靴底全是烂泥。"
      ],
      "repeat": [
        "账目一分不差，智勇真靠得住。这三块三收好，天快黑了早点回家。"
      ]
    },
    "C-10": {
      "speaker_id": "wangxiufang",
      "title": "帮奶奶择菜",
      "first": [
        "嫩豆角掐头去筋就行，你这小手还挺巧。来，一块五零花钱拿去，奶奶不白使唤你。",
        "也是你比你爸妈好说话——上回豆豆追球踩了花坛一脚，你爸冲出来吼得整栋楼都听见，护得跟命根子似的。"
      ],
      "repeat": [
        "一把青菜眨眼就择干净喽，拿着这一块五，回去别跟你爸提奶奶念叨他啊。"
      ]
    },
    "C-11": {
      "speaker_id": "zhao_dazhuang",
      "title": "帮大壮找卡",
      "first": [
        "哇！这张闪卡真卡在石缝底下！谢啦智勇，我攒的一块三硬币全归你了！",
        "刚才小雅一直蹲在花坛边盯着泥土发呆……你说大人们死活不让碰花坛，底下是不是埋着金银财宝？"
      ],
      "repeat": [
        "又帮我找回一张水浒卡，太够意思了！这一块三给你凑磁带机的钱！"
      ]
    },
    "C-12": {
      "speaker_id": "chen_xiaowen",
      "title": "帮小雯查字",
      "first": [
        "部首检字表翻得我眼都花了，还好有你帮忙核完生字词。这一块三零花钱分你！",
        "跟你说个秘密——上次顾琳分花故意落下许雅，我瞧见许雅在走廊攥着拳头盯她背影，像憋着劲要报复呢。"
      ],
      "repeat": [
        "今天的摘抄作业也顺利搞定啦，这一块三给你，离五十块的目标又近一步喽！"
      ]
    },
    "C-13": {
      "speaker_id": "zhou_qingqing",
      "title": "陪青青喂猫",
      "first": [
        "小橘把小鱼干全吃光啦，有你在它一点都不怕生。这一块三给你当跑腿费。",
        "不过好奇怪……这几晚只要小橘走到花坛靠窗那块土堆旁边，就会突然弓起背炸毛乱叫，怎么哄都不肯靠近。"
      ],
      "repeat": [
        "今天小花猫也来蹭裤腿啦，谢谢你陪我换水盆，这一块三收好哦。"
      ]
    },
    "C-14": {
      "speaker_id": "xuya",
      "title": "帮许雅浇花",
      "first": [
        "窗台这两盆太阳花浇透水就精神多了，谢谢你来帮我。这一块八硬币给你。",
        "要是能像顾琳那样每天插真玫瑰就好了……对了智勇，你家小卖部晚上一般几点锁门熄灯呀？"
      ],
      "repeat": [
        "花盆底碟的水也倒干净了，谢谢你智勇，这一块八拿好。"
      ]
    }
  },
  "play_talks": {
    "gulin": [
      "表姐送我的花插在玻璃瓶里可香了，等练完这几页琴谱就能下楼跳皮筋啦。"
    ],
    "xuya": [
      "院里花坛的月季开得真好……不过你爸总隔着玻璃往外盯，我都不敢凑近看。"
    ],
    "doudou": [
      "奶奶不让我往小卖部那边踢球了，说再蹭掉花坛一块砖皮就要打手心。"
    ],
    "zhao_dazhuang": [
      "二手店橱窗里那台银色随身听太帅了！等你凑够五十块买回来，我拿两盒动画磁带找你蹭听！"
    ],
    "chen_xiaowen": [
      "最近院里大人神神秘秘的，一提到拆迁公告就压低嗓门，连我爸妈关起门都在叹气。"
    ],
    "zhou_qingqing": [
      "我把吃剩的火腿肠藏在楼梯口纸盒里了，嘘，别让四楼怕猫的阿姨看见。"
    ]
  },
  "visits": {
    "heyigang": [
      "没接活就别在柜台跟前晃悠，外头日头毒，早点回屋写作业。"
    ],
    "zhengxiuxiu": [
      "跑了一身汗吧？晚上妈给你热杯甜牛奶，喝完踏踏实实睡一觉，别瞎操心大人的事。"
    ],
    "lao_wu": [
      "老厂区管网老化严重，拆迁摸底迟早要推进，可院里几户老住户抵触情绪还是大得很呐。"
    ],
    "cai_ayi": [
      "大白天的困得眼皮打架，上夜班的人最怕楼上楼下折腾动静了。"
    ],
    "wanqing": [
      "这院子还跟几年前一样安静，就是空气里总有一股潮湿的老青苔味。"
    ],
    "wangxiufang": [
      "智勇来啦？天热别乱喝生水，有空来B栋院里帮奶奶搭把手择菜。"
    ],
    "zhaojianguo": [
      "这副老骨头就爱在乒乓球台边晒晒太阳，老厂子这十来年的事儿，爷爷心里都记着呢。"
    ],
    "zhang_shifu": [
      "修理铺里满地电烙铁和旧显像管，进来走路留神脚下，有零活随时找张叔。"
    ],
    "chen_parents": [
      "小雯就在院里温书呢，你们几个孩子一块儿玩归玩，天黑前可得准时回家。"
    ],
    "chen_mother": [
      "最近收拾旧衣柜翻出一堆九十年代的老厂报，搁着占地方，正打算捆一捆卖废品。"
    ],
    "chen_father": [
      "听说前街二手店进了台成色挺新的磁带机？靠自己做零工攒钱买，有志气。"
    ],
    "zhou_parents": [
      "B栋楼梯灯接触不良，晚上上下楼黑漆漆的，你搬东西可得扶稳栏杆。"
    ],
    "zhou_mother": [
      "青青天天惦记院里那几只野猫，也不知道最近夜里猫儿发什么疯，总在A栋花坛边叫唤。"
    ],
    "zhou_father": [
      "邮局包裹单又到了两张，等会儿还得下楼往三楼扛，老楼没电梯真够呛。"
    ],
    "xuya": [
      "爸妈白天上班不在家，屋里闷得很，还是窗台这几盆小花好看。"
    ],
    "xuya_mother": [
      "小雅这孩子心思重，智勇平时在院里多带她一块儿玩，别总闷在屋里。"
    ],
    "xuya_father": [
      "桌上的纸箱还没拆完呢，你要找小雅浇花的话她就在里屋窗台边。"
    ],
    "xuya_parents": [
      "智勇来找小雅玩呀？桌上洗了苹果，自己拿一个吃。"
    ],
    "gulin": [
      "今天手指都快弹酸了，还好表姐买的鲜花放在床头，闻着心情就好。"
    ],
    "gulin_mother": [
      "小琳考级就差这半个月了，智勇要是不嫌闷，正好进屋陪她把琴谱顺两遍。"
    ],
    "gulin_father": [
      "楼下蔡姐睡眠浅，我已经拿厚毛毡把钢琴脚垫起来了，邻里住着总得多担待。"
    ],
    "gulin_parents": [
      "智勇来啦，小琳和她表姐都在屋里呢，快进来吹吹电扇凉快会儿。"
    ],
    "gu_yiwei": [
      "好久没回老厂家属院了，院门口那座石砌花坛看着倒是一点没变。"
    ],
    "li_jingguan": [
      "平交道口正在做例行安全排查，小朋友别越过黄黑警戒栏杆。"
    ],
    "tram_driver": [
      "老有轨电车刹车距离长，每次经过家属院道口我都得提前鸣笛减速。"
    ]
  },
  "actions": {
    "meal_lunch": [
      "午饭焖了豆角肉末面，趁热吃。吃完少在太阳底下疯跑，小心中暑。"
    ],
    "meal_dinner": [
      "晚饭熬了绿豆粥配咸菜丝。早点洗漱，睡前妈再给你端杯温牛奶过来。"
    ],
    "sleep": [
      "把床头这杯温牛奶喝干净再睡……乖，闭上眼就不困了，明天又是新的一天。"
    ],
    "monitor": [
      "老黑白监控雪花点直闪，镜头正好对着门外花坛，只拍到风吹树影晃个不停。"
    ],
    "buy_tape": [
      "五十块一分不少！这台九成新的随身听磁带机终于到手了，快看看里面有没有夹着旧磁带。"
    ],
    "hospital": [
      "老毛病犯了在医院挂两天水，修理铺抽屉里的工具你帮张叔多照看着点。"
    ]
  },
  "events": {
    "A_1": [
      "居委会刚贴出来的拆迁摸底通知，各家各户都来看看啊，字迹未干别上手揭！"
    ],
    "A_2": [
      "快看表姐刚买回来的花！一人分一朵——哼，上次谁去老师那儿告状，今天可没她的份。"
    ],
    "A_3": [
      "这通知贴到脸上了我也不签！花坛和店面都在这儿，搬走了要是让人翻出底朝天怎么办？！"
    ],
    "A_4": [
      "瞧见没？一提拆迁老何两口子脸都白了，前两年管网改造他们也是这么拼命拦着不让挖。"
    ],
    "A_5": [
      "上次顾琳拿了许雅的文具被当场告到班主任那儿，两个人梁子结大喽。"
    ],
    "A_6": [
      "我听爸妈讲，何叔两口子已经是第三次带头抵制拆迁了，谁劝就跟谁急眼。"
    ],
    "A_7": [
      "九年前咱院里住过一位姓唐的女大学生，人善心好，可惜后来突然说去南方，再没回来过。"
    ],
    "A_8": [
      "清点货箱的时候别挡着窗玻璃……没事，爸就是顺眼看看外头花坛边有没有生人乱转。"
    ],
    "A_9": [
      "哪个不长眼的倒车撞塌了花坛角？！快！趁没人围过来赶紧拿水泥堵死，谁也不许往里扒！"
    ]
  },
  "fallback": [
    "院里蝉鸣声一阵接一阵，街坊们各忙各的家务，去别处看看有没有零工可搭把手吧。"
  ]
}
```

---

## 3. 配置与代码改造规范（逐文件最小侵入改造）

### 3.1 `data/config.json`：在 `"demo_mode"` 下新增子开关 `"use_temp_dialogues"`

在 [data/config.json](../data/config.json) 的 `"demo_mode"` 块内新增 2 个字段（保持 `"dialogue_hard_constraint": {"fixed_body_text": "无"}` 原封不动，供正式模式回退使用）：

```json
  "demo_mode": {
    "enabled": true,
    "use_temp_dialogues": true,
    "temp_dialogues_table": "demo_dialogues",
    ...
```

### 3.2 `scripts/autoload/GameConfig.gd`：加载暂替对话表与统一解析函数

在 [scripts/autoload/GameConfig.gd](../scripts/autoload/GameConfig.gd) 中新增只读缓存 `demo_dialogues: Dictionary = {}` 及解析接口：

1. **`_ready()`**：
   ```gdscript
   var temp_table: String = String(config_data.get("demo_mode", {}).get("temp_dialogues_table", "demo_dialogues"))
   if FileAccess.file_exists("res://data/" + temp_table + ".json"):
   	demo_dialogues = load_table(temp_table)
   ```
2. **新增开关判定与台词解析方法**：
   ```gdscript
   func is_demo_dialogue_enabled() -> bool:
   	return is_demo_mode() and bool(config_data.get("demo_mode", {}).get("use_temp_dialogues", true)) and not demo_dialogues.is_empty()


   func resolve_demo_dialogue_pages(speaker_id: String, payload: Dictionary, is_repeat_task: bool = false) -> Array[String]:
   	if not is_demo_dialogue_enabled():
   		var fixed: String = String(config_data.get("dialogue_hard_constraint", {}).get("fixed_body_text", "无"))
   		return [fixed]
   	var kind: String = String(payload.get("kind", ""))
   	var raw_pages: Array = []
   	match kind:
   		"task":
   			var task_id: String = String(payload.get("id", ""))
   			var entry: Dictionary = demo_dialogues.get("tasks", {}).get(task_id, {})
   			var key: String = "repeat" if (is_repeat_task and entry.has("repeat")) else "first"
   			raw_pages = entry.get(key, [])
   		"event":
   			var event_id: String = String(payload.get("id", ""))
   			raw_pages = demo_dialogues.get("events", {}).get(event_id, [])
   		"play_talk":
   			var target_npc: String = String(payload.get("npc_id", speaker_id))
   			raw_pages = demo_dialogues.get("play_talks", {}).get(target_npc, [])
   			if raw_pages.is_empty():
   				raw_pages = demo_dialogues.get("visits", {}).get(target_npc, [])
   		"visit", "inquiry":
   			var visit_npc: String = String(payload.get("npc_id", speaker_id))
   			raw_pages = demo_dialogues.get("visits", {}).get(visit_npc, [])
   		"meal":
   			var meal_key: String = "meal_" + String(payload.get("meal", "lunch"))
   			raw_pages = demo_dialogues.get("actions", {}).get(meal_key, [])
   		"sleep", "monitor", "buy_tape", "hospital":
   			raw_pages = demo_dialogues.get("actions", {}).get(kind, [])
   	if raw_pages.is_empty() and not speaker_id.is_empty():
   		raw_pages = demo_dialogues.get("visits", {}).get(speaker_id, [])
   	if raw_pages.is_empty():
   		raw_pages = demo_dialogues.get("fallback", ["今天院里挺忙的，去别处转转吧。"])
   	var pages: Array[String] = []
   	for line: Variant in raw_pages:
   		var text: String = String(line).strip_edges()
   		if not text.is_empty():
   			pages.append(text)
   	if pages.is_empty():
   		pages.append("今天院里挺忙的，去别处转转吧。")
   	return pages
   ```

### 3.3 `scripts/ui/DialogueOverlay.gd`：双模排版、多拍翻页与自动化测试 `confirm()` 直通兼容

改造 [scripts/ui/DialogueOverlay.gd](../scripts/ui/DialogueOverlay.gd)，同时满足**玩家丝滑阅读翻页**与**既有无头脚本单次 `confirm()` 结算**：

1. **状态字段扩展**：
   ```gdscript
   var pages: Array[String] = ["无"]
   var page_index: int = 0
   var confirm_hint: Label
   ```
2. **`display_dialogue(speaker_id: String, speaker_name: String, payload: Dictionary)`**：
   - 判断是否为本轮已首做过的复刷 C 类任务：
     `var is_repeat: bool = (String(payload.get("kind", "")) == "task") and (String(payload.get("id", "")) in TaskManager.first_done_in_loop_ids)`
   - **当 `not GameConfig.is_demo_dialogue_enabled()`（正式原型约束模式）**：
     - 保持原有布局一字不改：`body_label.position = Vector2(510, 854)`、`body_label.size = Vector2(880, 100)`、字号 `36`、水平垂直居中，`pages = ["无"]`，`body_label.text = "无"`，`confirm_hint.text = "点击 / Enter 确认"`；
   - **当 `GameConfig.is_demo_dialogue_enabled()`（Demo 暂替对话模式）**：
     - 将 `body_label` 精准落入 `dialogue_panel_full.png` 撕边羊皮纸安全区内：
       - `body_label.position = Vector2(556, 876)`
       - `body_label.size = Vector2(780, 78)`
       - `body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT`
       - `body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP`
       - `body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART`
       - `body_label.add_theme_font_size_override("font_size", 24)`
       - `body_label.add_theme_color_override("font_color", Color("322820"))`
     - 调用 `pages = GameConfig.resolve_demo_dialogue_pages(speaker_id, payload, is_repeat)`，`page_index = 0`，调用 `_render_current_page()`。
3. **翻页与确认分离（关键兼容设计）**：
   - 新增 `_render_current_page()`：
     ```gdscript
     func _render_current_page() -> void:
     	body_label.text = pages[clampi(page_index, 0, pages.size() - 1)]
     	if is_instance_valid(confirm_hint):
     		if pages.size() > 1 and page_index < pages.size() - 1:
     			confirm_hint.text = "点击 / Enter 继续 (%d/%d)" % [page_index + 1, pages.size()]
     		else:
     			confirm_hint.text = "点击 / Enter 确认"
     ```
   - 新增 `advance_or_confirm()`（绑定在玩家鼠标左键 `_on_gui_input` 与键盘 `ui_accept` `_unhandled_key_input` 上）：
     - 若 `page_index < pages.size() - 1`：`page_index += 1` 并 `_render_current_page()`；
     - 否则调用 `confirm()`！
   - **保留公开方法 `confirm()` 直接结算不翻页**：
     - 任何自动化测试调用 `dialogue.call("confirm")` 时，依然立即将 `confirmed = true` 并调用 `UIManager.confirm_dialogue(context)`，保证既有及新增无头测试无需循环连点即可一次性完成结算！

---

## 4. 后期正式开发一键取缔清单（Teardown Checklist）

当 Demo 体验结束、正式多周目剧本准备接入时，提供两级零风险取缔方式：

1. **配置级秒关（1 秒恢复 `"无"` 占位或切换正式管线）**：
   - 将 `data/config.json` 中的 `"demo_mode.use_temp_dialogues"` 改为 `false`（或将 `"demo_mode.enabled"` 改为 `false`），`DialogueOverlay.gd` 立即 100% 恢复 `36px` 居中单字 `"无"`。
2. **物理级彻底移除（3 步零残留）**：
   - 删除 `data/demo_dialogues.json`（因从未改动 `tasks_c.json` / `npcs.json` / `events_*.json` 的正式字段，主数据表无需任何清理）；
   - 删除 `GameConfig.gd` 中的 `demo_dialogues`、`is_demo_dialogue_enabled()` 与 `resolve_demo_dialogue_pages()`；
   - 删除 `DialogueOverlay.gd` 中的 `if GameConfig.is_demo_dialogue_enabled()` 分支即可。

---

## 5. `tests/smoke_test.gd` 双轨自动化验收方案

在严格保持 `save_mgr.storage_path = "res://tests/.runtime/smoke_loop.json"` 隔离存档的前提下，更新/扩展 [tests/smoke_test.gd](../tests/smoke_test.gd)：

1. **正式模式硬约束回归（既有第 1 ~ 12 组）**：
   - 在 `config_mgr.set_demo_mode_override(false)` 下运行既有第 9 组 `_test_scenes_and_ui()`，验证 `DialogueOverlay` 的 `BodyLabel.text == "无"` 依然 **100% 原样通过**。
2. **若仓库已存在第 13 组 `_test_demo_c_task_pipeline()`**：
   - 若其中原先包含一条 `DialogueOverlay` 在 Demo 模式下仍为 `"无"` 的旧断言，将其更新为断言 Demo 模式下 `BodyLabel.text != "无"` 且非空。
3. **新增 Demo 暂替对话专项验收断言（`_test_demo_npc_dialogues()` 或并入 Demo 测试组）**：
   - 恢复 `config_mgr.clear_demo_mode_override()`，验证 `config_mgr.call("is_demo_dialogue_enabled") == true`；
   - **全量覆盖与防溢出字数校验**：
     - 遍历全部 `14` 项 C 类任务（`C-01`~`C-14`）：校验 `first`（`== 2` 拍）与 `repeat`（`>= 1` 拍）均非空、不等于 `"无"`，且**每一拍长度 `<= 56` 个字符**（严格适配 `780×78` 撕边羊皮纸安全区）；
     - 遍历全部 `scene_npcs.ambient_residents` 中出现的常驻/玩伴/询问 NPC：校验 `resolve_demo_dialogue_pages` 返回非空台词且不等于 `"无"`；
   - **UI 实机翻页、复刷切换与一键取缔校验**：
     - 在 `Main.tscn` 绑定状态下打开 `C-01` 对话框（首做）：验证 `BodyLabel.position == Vector2(556, 876)`、第 1 拍含 `"两块五"` 且 `ConfirmHint.text` 含 `"(1/2)"` → 调用 `dialogue.call("advance_or_confirm")` 后翻至第 2 拍（含 `"八年"` / `"花坛"`）且弹窗未提前关闭 → 再调用 `dialogue.call("advance_or_confirm")` 正式完成 `C-01` 并发放 `2.50` 元与 `CLUE_C01`；
     - 次日再次打开 `C-01` 对话框（复刷）：验证自动切换至 `repeat` 单拍台词；
     - 调用 `config_mgr.set_demo_mode_override(false)` 后再打开对话框：验证 `BodyLabel.text == "无"` 立即无损回退！

---

## 6. 验收命令与交付标准

Codex 实施完毕后，必须在项目根目录执行以下无头验收命令并确认 **0 报错、退出码 `0`**：

```powershell
& "c:\Users\muzimizhang\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\muzimizhang\Desktop\ShiRiBoLaoJi-Demo" -s "res://tests/smoke_test.gd"
```

交付报告须包含：
1. 新增 `data/demo_dialogues.json` 与修改脚本清单；
2. 14 项 C 类任务（首做/复刷）+ 全场景常驻 NPC 台词覆盖率与单页字数（`<= 56` 字防溢出）核验结果；
3. Demo 翻页阅读 + 正式模式 `"无"` 一键取缔回归的实际断言通过总数与 `[SMOKE] ALL TESTS PASSED!` 输出。
