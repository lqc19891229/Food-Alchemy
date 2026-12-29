# 食物炼金术 Food Alchemy — V0.3

公元2367年，人类只依靠营养液与营养棒，失去了饮食文化。玩家是一位食品炼金术士，从残存档案复原全球美食。

## 运行
使用 Godot 4.6 导入 project.godot，F5 启动 V0.3。建议 1360×820。
旧版场景仍保留：F6 运行 main.tscn（V0.1 订单）、restoration.tscn（V0.2 食品复原）。三版玩法数据和存档独立。

## V0.3：多基质炼金
- 5种结构元素、8种基础风味，15种基础结构基质，10种复合制剂。
- 70种首批合成食材，覆盖畜禽、水产、蛋乳、谷物、豆类、根茎、蔬果、坚果种子、菌类和油脂。
- 不再消耗特征编码。以2–4份基质组成无序配方，基质种类和相对数量决定食材；等比例整数倍输入获得等比例产量。
- 首次成功合成解锁永久蓝图。预览未知食材不泄露真实身份；部分基质的结构扫描显示可达候选数；配方图鉴显示已发现的食材与各类别进度。
- 开始拥有3槽；成功复原麻婆豆腐解锁第4槽。四槽可以用于更复杂配方或批量合成。
- 7种加工工艺，11种加工产物，混合、包裹、分层三种装配工艺。
- 7份档案：麻婆豆腐、饺子、红烧肉、鲑鱼寿司、汉堡、鹰嘴豆泥、牛肉塔可。按顺序复原解锁；扫描分析不消耗，试吃成功才消耗。
- 反复领取原料，允许自由研究；永久保存 V0.3 库存、蓝图及档案进度。

## 操作示例
蛋白质＋淀粉→软质蛋白；纤维＋水分→水合纤维；软质蛋白×2＋水合纤维→豆腐。切分成豆腐丁，再加入风味。根据档案配齐辅料、选择装配方式，扫描并试吃。

## 文件
- matrix_data.gd：多基质配方、比例归一化、批量产量及候选匹配。
- matrix_restoration.gd：全球饮食档案、工艺、评估与线索。
- matrix_main.gd / matrix.tscn：V0.3 界面与存档。
- restoration_data.gd / restoration_main.gd / restoration.tscn：V0.2。
- data.gd / main.gd / main.tscn：基础数据及 V0.1。
- docs/GAME_DESIGN.md：设计方向。
- tests/：自动测试。

## 验证
先导入，然后执行：
```
godot --headless --path . --script res://tests/test_matrix.gd
godot --headless --path . --script res://tests/test_restoration.gd
godot --headless --path . --script res://tests/test_alchemy.gd
godot --headless --path . --script res://tests/test_playthrough.gd
godot --headless --path . --script res://tests/test_layout.gd
```
Linux 请使用独立 XDG_DATA_HOME 运行测试，以免清空正常游玩存档。
目标 Godot 4.6；实际测试引擎为 4.8，无 4.6 实机或真人窗口试玩。

## 规划边界
253种基础食材、500+料理是后续内容规模目标，不是 V0.3 已实现内容。当前先验证70种不同配方和7道料理。
高级3/4元素基质、连续比例自定义、完整博物馆、复杂反应链和资源经济留待下一阶段。全部配方为虚构游戏规则。
