# 食神号 · Wok Express

一个从零开始的 Godot 4.6 2D 星际料理经营肉鸽原型。玩家在每站营业前随机补给食材，在厨房并行切配、炒制、炖煮，通过拖放完成料理和上菜；营业所得金币用于升级厨具、补给能力，继续下一站。

## 运行

1. 下载或克隆本仓库（`main` 分支）。
2. 使用 **Godot 4.6** 打开项目根目录的 `project.godot`。
3. 按 **F5** 运行主场景（或打开 `scenes/main.tscn` 后按 F6）。

无需外部插件、外部图片、额外字体包或网络连接（项目自带 CSV 数据管理插件）。使用系统字体回退显示简体中文（Windows 推荐微软雅黑，Linux 推荐 Noto Sans CJK SC）。原型自绘食材、厨具和食客图标。

## 一场营业怎么玩

- **补给机**：三列独立转轮（主料、配菜、调味），每列四张。先查看两位食客的需求，最多重抽两次，锁定的整列不会更换。点击「确认补给」进入营业。
- **菜板**：拖入待切配的生料，选择该食材支持的切法（块、片、丝、末、丁、段、圈），然后点击「开始切配」。切法决定加工产物的名称、图标和时间。未开始前可更换切法或退回原料。切配后的卡牌可收取或直接拖至其他工位。鸡蛋与调味无需切配。
- **炒锅 / 炖锅**：放入最多四张已切配的食材和适用调味，至少一份非调味食材，点击「开始烹饪」。基础耗时分别 5 秒 / 8 秒。薄片、细丝、碎末等切法需要较多菜板时间，但能缩短后续烹饪；混合食材按耗时最慢的非调料食材计算。三个设备独立计时，可同时工作。未开始的锅可以退回全部材料。
- **料理**：经典菜谱匹配精确食材与指定切法。例如豆腐块 + 豆瓣酱做麻婆豆腐，再加花椒可做花椒麻婆豆腐，同时加入大蒜可做椒香麻婆豆腐。未匹配时仍生成具有实际食材、切法和调料名称的创意菜，每一种合法组合都可上菜。汤锅赋予「热汤」，麻辣去除「清淡」。锅内预览显示预计菜名和料理分。
- **复烹**：一次炒制或炖煮的成品既可直接上菜，也可转到另一口锅，与至少一份新食材或调料一起加工；最多两次热加工、一次只接收一道成品。例：炒制肉末 + 豆瓣酱获得酱香肉末；再与豆腐块、高汤、花椒同炖获得麻婆豆腐煲。全部历史食材和工序保留。
- **料理分**：不同食材/调料、实际切配与热加工工序、经典菜谱分别加分，经典菜谱按所需调料种类额外加分；重复同种调料本身不加分。没有调味容量系统，仍保留锅的 4 个卡牌位置。上菜得分按满意度折算，并影响金币收入、累计分与营业结算。
- **上菜**：拖动成品卡到等待中的食客（也可点击卡牌选择，再点击「上菜」）。预计满意度在选中料理后显示。70% 及以上算满意食客。成品停留在工位直到玩家拿走，不会烧焦。
- **调度**：每站先到两位客人，第三位 14 秒后到达。耐心减少，超时或低满意度会扣口碑。`Space` 暂停/继续，`Esc` 取消选中/关闭指南。打开料理指南亦暂停营业时钟。
- **航程**：3 站，每站 3 位客人，累计至少 6 位满意、口碑未耗尽即获胜。结算时可以购买菜板、炒锅、炖锅速度升级或补给重抽扩容，随航程保留金币与升级；下站重新抽取食材，未用库存清空。

## 内容与数据

- 19 种基础食材（5 种主料、5 种配菜、9 种调味），39 道经典菜谱及不限菜谱的创意组合。新增白糖、陈醋、生抽；每次补给保证至少有一种麻辣调料。
- 5 种食客模板，首站固定组合，后续站随机选择。
- 满意度由需求匹配、料理品质及忌口计算。升级每级令对应工位耗时乘 0.8；补给升级增加重抽次数。
- 原型的视觉资源为程序绘制，没有沿用旧项目的任何场景、脚本、资产或缓存。玩法数值是可继续调整的测试值。

## 表格数据管理

现在可以在 Excel、WPS 或 LibreOffice 中直接编辑 `data/tables/` 下的七张 UTF-8 CSV。菜谱每行一道菜，食材、切法、设备、食客和基础数值也已独立成表。保存后在 Godot 的「项目 → 工具 → Wok Express：导入 CSV 游戏数据」生成每种食材、调料和每道菜谱的独立 Resource，以及运行索引 `data/generated/game_data.tres`，然后重新运行游戏。独立 .tres、索引与表格一同提交。

食材位于 `data/ingredients/`，调料位于 `data/seasonings/`，菜谱位于 `data/recipes/`。可单独在 Inspector 修改 Resource、选择可选图片，并通过「项目 → 工具 → Wok Express：将 Resource 回写 CSV」同步回表格。若两种编辑方式发生冲突，工具拒绝自动覆盖。

在 Godot 顶部「菜谱」页面也可直接使用可视化编辑器（或「项目 → 工具 → Wok Express：打开菜谱编辑器」）：搜索、创建、复制和删除菜谱，通过食材/切法下拉框编辑，实时预览前置成品工序、评分、食客匹配以及首次补给和锁列重抽可制作概率。通过「平衡总览」对所有菜谱按概率、分数及食客适配排序。点击「保存全部并导入」写回 CSV、独立 .tres 和索引；若外部表格在此期间发生变化则拒绝覆盖。

具体字段、添加菜谱示例、概率假设、校验和命令行导入说明见 [数据管理手册](data/README.md)。

## 代码结构

| 文件 | 职责 |
| --- | --- |
| `project.godot` | Godot 4.6 兼容项目设置（GL Compatibility） |
| `scenes/main.tscn` | 主场景入口 |
| `scripts/main.gd` | 原生 Control 游戏界面、补给动画、工位进度、营收结算 |
| `scripts/food_data.gd` | 加工状态、菜谱匹配、风味、评分规则（读取数据资源） |
| `data/tables/` | 七张可编辑 CSV 源表 |
| `data/ingredients/` / `data/seasonings/` / `data/recipes/` | 独立的食材、调料、菜谱 Resource |
| `data/generated/game_data.tres` | 运行时 Resource 索引及其他配置数据 |
| `scripts/data/ingredient_resource.gd` / `scripts/data/recipe_resource.gd` | Inspector 可编辑的独立 Resource 类型 |
| `tools/resource_store.gd` / `tools/resource_csv_sync.gd` | 多资源事务写入、Resource 回写 CSV、冲突保护 |
| `tools/data_importer.gd` | 表格验证及资源编译器 |
| `addons/wok_data/` | Godot 可视化菜谱主屏幕及导入、校验菜单 |
| `tools/recipe_workspace.gd` | CSV 草稿、校验及保存事务 |
| `tools/recipe_analysis.gd` | 实际烹饪、工序及食客适配预览 |
| `scripts/data/supply_rules.gd` | 运行时补给抽取和精确目标配方概率 |
| `scripts/kitchen_model.gd` | 独立游戏状态、计时、随机补给、工位、食客及升级 |
| `scripts/item_card.gd` / `scripts/drop_target.gd` | Godot 原生拖放及点击选择 |
| `scripts/art.gd` | 原创程序绘制图标 |
| `tests/` | 无界面规则、界面、实际鼠标拖放的自动化测试 |

## 验证

在项目根目录执行（Windows 可以用本地 Godot 可执行程序路径替换 `godot`）：

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/test_model.gd
godot --headless --path . --script res://tests/test_ui.gd
godot --headless --path . --script res://tests/test_drag.gd
godot --headless --path . --script res://tests/test_recipes.gd
godot --headless --path . --script res://tests/test_data_import.gd
godot --headless --path . --script res://tests/test_recipe_editor.gd
godot --headless --path . --script res://tests/test_individual_resources.gd
godot --headless --path . --script res://tools/import_data.gd -- --verify
```

本次实现以 Godot 4.6 API 为目标；执行环境仅安装 Godot 4.8，因此实际自动化验证使用 4.8 的 headless 模式。未在 4.6 图形窗口中实机验证。后续可在 4.6 编辑器中运行上述测试并调试美术、节奏和平衡性。

## 原型边界

目前不含独立地图选择、存档、背景音乐、过场剧情、正式商用美术和大量菜谱；本版本优先验证食材随机获取、工位并行加工与食客服务这个完整循环。所有图片风格为原型阶段自绘图标。
