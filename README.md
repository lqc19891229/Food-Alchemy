# 食物炼金术 Food Alchemy — V0.4

公元2367年，人类只依靠营养液和营养棒，忘记了传统食品。食品炼金术士通过多基质合成、加工反应和料理复原重新发现全球饮食文化。

## 运行
Godot 4.6 导入 project.godot，F5 启动 reaction.tscn。建议1360×820。
V0.1、V0.2、V0.3 仍可在编辑器打开 main.tscn、restoration.tscn、matrix.tscn 按 F6 运行，存档各自独立；V0.4 不自动导入旧版存档。

## V0.4：加工反应实验室
- 继承 V0.3 的5结构元素、8风味元素、15基质、70种基础食材、10种复合制剂和多基质比例合成。
- 独立加工反应终端：六类设备、12项工艺（切分、压延、嫩化、蒸煮、烘焙、煎制、研磨、发酵、脱水、分离、乳化、冷冻）。
- 124条材料与工艺匹配的反应规则，131种命名衍生食材（含11种旧加工产物、参数分支及副产物），另有焦化残样。
- 加工产物可再次输入反应。例：面团→发酵面团→发酵面包→面包片→吐司。
- 结构属性：五元素组成、形态、质感、含水、紧实、孔隙及风味。属性为离散配方和虚构数值，并非连续真实物质模拟。
- 热力、发酵、脱水和冷冻可调能量强度、反应周期、舱内湿度；预览显示条件不匹配或产出。高能量热力反应产出焦化残样；牛肉的焙烤有标准、深焙、湿热三个分支。
- 多材料反应：例如蛋黄＋油＋酸乳化成蛋黄酱；牛乳＋奶油＋甜味乳化成冰淇淋基料，再冷冻。
- 分离可产生多个输出（牛乳、豆乳、苹果、葡萄、柠檬）；副产物支持后续加工。分离在抽象结构单位上划分组成；风味集中到主产物，强化容量不足时拒绝反应。
- 反应预览免费、不消耗；执行前检查库存及参数，一次消耗输入，发放所有输出，记录蓝图与库存。已发现蓝图可填料并跳回对应工艺。
- 继承7份档案，新增炸鱼薯条、水果酸奶杯、芒果冰淇淋杯，共10份；现有复原评分和解锁流程延续。
- 免费领取原料，支持自由实验，不引入实时等待或资源压力。

## 操作
合成基质与基础食材 → 切换加工反应 → 投入1–4个材料（首份档案完成后解锁第4槽）→ 选择设备/工艺 → 调节可用参数 → 查阅预测 → 执行 → 将产物继续加工或用于料理装配。
反应参数均为虚构游戏单位；没有现实食品加工指导。

## 文件
- reaction_rules.gd：反应匹配、衍生品属性、参数分支、多产物规则。
- reaction_restoration.gd：复用V0.3 数据及旧档案，新增3个反应导向档案。
- reaction_main.gd / reaction.tscn：V0.4 操作界面和独立存档。
- matrix_data.gd / matrix_restoration.gd / matrix_main.gd / matrix.tscn：V0.3。
- restoration_data.gd / restoration_main.gd / restoration.tscn：V0.2。
- data.gd / main.gd / main.tscn：V0.1。

## 验证
导入后在项目根目录运行（Linux 建议设置独立 XDG_DATA_HOME，以免测试重置正常游玩的存档）：
```
godot --headless --path . --script res://tests/test_reaction.gd
godot --headless --path . --script res://tests/test_matrix.gd
godot --headless --path . --script res://tests/test_restoration.gd
godot --headless --path . --script res://tests/test_alchemy.gd
godot --headless --path . --script res://tests/test_playthrough.gd
godot --headless --path . --script res://tests/test_layout.gd
```
项目目标为 Godot 4.6；实际使用4.8做无显示测试，未在4.6实体窗口进行真人试玩。

## 原型边界
高级设备树、连续物理化学模拟、更多反应条件、自动化工厂及真实经济压力留待后续。253种基础食材、500+道料理仍是长期目标。
