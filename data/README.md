# 游戏数据管理

每个菜系、每种食材、每种调料和每道菜谱均有独立的、强类型 Godot Resource 文件。运行时由索引引用这些资源，不再另存一份食材/菜谱数据。CSV 与 Resource 可双向同步。

## Resource 路径与类型

```text
data/
├── cuisines/         # 3 个菜系 .tres
│   ├── sichuan.tres
│   ├── cantonese.tres
│   └── shandong.tres
├── ingredients/      # 13 个主料和配菜 .tres
│   ├── tofu.tres
│   └── pork.tres
├── seasonings/       # 16 个调料 .tres
│   ├── salt.tres
│   └── beanpaste.tres
├── recipes/          # 55 道菜谱 .tres
│   ├── mapo.tres
│   ├── pork_paste.tres
│   └── advanced_mapo.tres
├── generated/
│   └── game_data.tres  # 资源索引、厨具/食客/切法/全局数值
└── tables/           # CSV 批量管理表
```

- `WokCuisineResource`：id、display_name、description。
- `WokIngredientResource`：id、display_name、cuisine_id、category、tags、color、flavor_prefix、in_supply、cuts（每种切法的 ID 和显示名）、icon。
- `WokRecipeResource`：id、display_name、cuisine_id、station、prerequisite（前置菜谱 Resource）、inputs（直接引用食材/调料 Resource 的要求及切法）、三个奖励字段、notes、icon。
- `WokGameDatabase`：引用 cuisine_entries、ingredient_entries、recipe_entries；运行时的 catalog、pools、recipes 等查询视图由这些 Resource 派生，不作为重复数据写入索引。
- `icon` 是可选的 Texture2D，直接在 Inspector 选择图片。实际食材/成品卡会使用配置的图片，未配置仍使用原有程序绘制图标。icon 不映射到 CSV，正常导入及回写会保留。

例如 `recipes/mapo.tres` 的两个 inputs 分别引用 `ingredients/tofu.tres`（block）和 `seasonings/beanpaste.tres`；`recipes/advanced_mapo.tres` 的 prerequisite 直接引用 `recipes/pork_paste.tres`。在 FileSystem 中双击文件即可在 Inspector 检查和修改资源，不需要打开整张数据库。

### 两种编辑方式

- **外部表格/菜谱编辑器 → Resource**：新增、删除、编辑菜谱或食材优先使用 CSV 或菜谱编辑器；导入器自动生成独立文件、前置引用和索引，删除索引已跟踪但不再需要的 Resource。未改动的文件保持原样。
- **Inspector → CSV**：打开独立 .tres，修改并保存 Resource（先确保已保存到磁盘），选择「项目 → 工具 → Wok Express：将 Resource 回写 CSV」。系统将菜系、食材、切法和菜谱四个 CSV 回写并重新校验、同步索引。随后重新打开游戏。可视化菜谱编辑器也提供直接打开菜谱和食材 Resource 的按钮。
- 新增/删除 Resource 建议通过 CSV，这样索引与路径会自动更新。若手工新建，需要把对应独立 .tres 加入 `game_data.tres` 的 cuisine_entries、ingredient_entries 或 recipe_entries 后回写 CSV，并确保引用和 ID 有效。
- 若 Resource 的表格字段已被 Inspector 修改，普通 CSV 导入与菜谱草稿保存会拒绝覆盖；若外部 CSV 已修改，Resource 回写也会拒绝覆盖。两端都修改时先人工处理冲突（保留备份）；明确以表格为准时可使用下述覆盖命令。不要直接手动修改索引内的派生/其他配置字段，后者仍由表格管理。
- 资源编辑即时影响下次游戏加载，但手动更改配方前建议回写，使数据经过校验并将 CSV 与资源一同提交。导入不会自动保留 CSV 管理字段的两套冲突值。

## Godot 可视化菜谱编辑器

在 Godot 编辑器顶部选择「菜谱」主屏幕，或打开「项目 → 工具 → Wok Express：打开菜谱编辑器」。

- 左侧菜谱库：按菜名/ID 搜索，按炒锅/炖锅筛选，新增、复制、删除菜谱。复制时自动生成新 ID，但原配方会与其他菜谱冲突，必须修改后才能保存。
- 中间配方：编辑菜名和 ID，选择所属菜系、最终烹饪工位及可选的前置菜谱，最多四个新增食材/调料位置，切法下拉框仅显示所选食材支持的形式。前置料理占一个锅位。
- 右侧实时预览：通过游戏实际烹饪逻辑计算料理名、分数、品质、标签、切配与复烹工序。对不限制切法的食材，选用一种能实际命中此菜谱的合法切法进行示例；被更具体配方完全覆盖时提示无法命中。组合搜索最多 10,000 种/阶段。
- 食客适配：展示所有原始模板（补给前）的满意度、预计上菜得分、满足/缺少的标签和忌口；70% 及以上算满意。
- 补给概率：初抽和锁列重抽后两种精确概率，并分列展示。前置成品所需原料与当前阶段原料合并计算。若要求同种食材两张、食材不在补给池等，明确指出不可制作原因。
- 顶部「平衡总览」对全部菜谱（含当前草稿）批量计算分数、初抽/锁列概率、满意食客人数与制作警告；可按低概率、高分或满意食客数量排序，双击菜谱跳回编辑。

编辑首先保存在内存中的草稿，不直接修改游戏资源。你可以先调整多道引用的菜谱，再按「保存全部并导入」。若校验失败，不会改写现有数据；若 CSV 被 Excel 或其他程序修改，保存会拒绝覆盖，需要先重新载入（重新载入会明确询问是否丢弃草稿）。修改 ID 后需要手动调整引用它的前置菜谱。

保存成功会同步写回 recipes.csv、独立菜谱 Resource 和 game_data.tres 索引，并保留 CSV 原有列顺序与额外的自定义列。运行游戏前按 F5；提交时包含 CSV、发生变化的独立资源及索引。其他数据表仍建议在外部软件编辑，然后导入并重新载入编辑器。

### 概率的含义

游戏每列从所选菜系加公共补给池不放回地抽取四张不同的卡，调料列若没抽中任何本菜系专属调料，会随机替换一张卡为该菜系的随机专属调料。专属菜谱按所属菜系计算，公共菜谱展示各菜系概率；总览公共菜采用首抽概率最低的菜系的首抽和锁列概率。分析器考虑这次替换既可能增加也可能移除目标调料的影响，以组合概率计算首抽。

对于已选目标菜谱，玩家知道完整需求，某列凑齐就锁定；基础重抽次数为 R，若该列首抽成功率为 p，则该列在 1+R 次机会内的成功率是 1-(1-p)^(1+R)，三列成功率相乘。不考虑其他菜品争抢食材、道具、升级、时间限制和实际操作水平。不可命中的菜谱会提示覆盖冲突，原料齐全概率与实际命中需区分。串行时间按基础设备总加工时间相加，仅用于比较，不是最短并行时间。

## 使用 Excel / WPS / LibreOffice

1. 打开 `data/tables/recipes.csv`（UTF-8，逗号分隔，首行为英文列名）。
2. 可以筛选、排序、修改单元格，或复制一行并给新菜谱一个唯一 ID。其他表的 ID 也保持稳定，不使用中文名称作为引用。
3. 保存为 **CSV UTF-8（逗号分隔）**，不要保存成 .xlsx、GBK 或制表符分隔文件。Excel 中若遇到乱码，可使用「数据 → 自文本/CSV」，选择 UTF-8。各个 CSV 分开保存，保留表头，不合并单元格。
4. 回到 Godot，停止正在运行的游戏，点击「项目 → 工具 → Wok Express：检查 CSV 游戏数据」，修正报错（输出包含 CSV 文件名和所在行）。
5. 点击「项目 → 工具 → Wok Express：导入 CSV 游戏数据」。通过校验后才生成 `data/cuisines/`、`data/ingredients/`、`data/seasonings/`、`data/recipes/` 及索引 `data/generated/game_data.tres`。
6. 按 F5 重新运行，料理指南、烹饪结果、分数等读取新资源。
7. 提交修改过的 CSV、所有变更的独立 .tres（含新增/删除）以及索引，使其他开发者无需重新导入即可运行。

项目已启用 Wok Data 插件。如果菜单未出现，请在「项目 → 项目设置 → 插件」中启用它。外部 CSV 不会自动热更新游戏；保存后必须重新导入。CSV 文件夹内的 .gdignore 用于避免 Godot 把作者数据当作翻译等资源进行默认导入。

也可以在命令行执行，或用于持续集成：

```sh
# 检查数据，不生成文件
godot --headless --path . --script res://tools/import_data.gd -- --check

# 检查并生成资源
godot --headless --path . --script res://tools/import_data.gd

# 检查 CSV 与已生成 .tres 完全一致（过期退出码 2，校验失败退出码 1）
godot --headless --path . --script res://tools/import_data.gd -- --verify

# Inspector 保存独立 Resource 后回写 CSV
godot --headless --path . --script res://tools/import_data.gd -- --export-resources

# 仅在已备份、确定以 CSV 为准时覆盖冲突的 Resource 表格字段
godot --headless --path . --script res://tools/import_data.gd -- --overwrite-resources
```

Windows 若未配置 PATH，用 Godot 可执行程序的完整路径替换 godot。

## 表格总览

| 表格 | 作用 |
| --- | --- |
| cuisines.csv | 菜系 ID、中文名称、描述 |
| recipes.csv | 菜谱名称、工位、前置菜、食材、切法、奖励、菜系归属 |
| ingredients.csv | 食材名称、类型、标签、颜色、创意菜风味前缀、是否参与补给、菜系归属 |
| ingredient_cuts.csv | 食材支持哪些切法、切后名称；行顺序决定菜板选项顺序 |
| cut_forms.csv | 切法名称、切配/炒制/炖煮时间倍率 |
| equipment.csv | 工位名称、基础时长、卡牌位置、升级成本与倍率 |
| guests.csv | 食客名称、种族、偏好、忌口、耐心、座位 |
| balance.csv | 全局料理分、重抽次数、食客到达、金币公式的数值 |

## recipes.csv：一行一道菜

| 列名 | 含义 |
| --- | --- |
| id | 唯一英文小写 ID（字母、数字、下划线，字母开头） |
| name | 游戏内菜名 |
| cuisine_id | 留空为公共菜谱；sichuan / cantonese / shandong 为专属所属菜系 |
| station | wok（炒锅）或 pot（炖锅） |
| prerequisite_recipe | 前置成品菜谱 ID；不复烹则留空 |
| ingredient_1 ~ ingredient_4 | 每个非空食材 ID 代表一张新增食材/调料卡 |
| shape_1 ~ shape_4 | 上方对应食材要求的切法 ID；留空为任意合法切法或无需切配 |
| bonus_base | 匹配经典菜谱时增加的固定料理分 |
| bonus_per_spice | 每种不同调味的经典菜谱额外分 |
| bonus_per_extra_heat | 每次额外热加工的经典菜谱额外分 |
| notes | 策划备注，不参与匹配与评分 |

例如（仅列主要字段，其余按实际 CSV 表头填写）：

| id | name | station | prerequisite_recipe | ingredient_1 | shape_1 | ingredient_2 | ingredient_3 | bonus_base |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| mapo | 麻婆豆腐 | wok | | tofu | block | beanpaste | | 8 |
| mapo_sichuan | 花椒麻婆豆腐 | wok | | tofu | block | beanpaste | pepper | 8 |

匹配要求完全相同的新增食材数量和种类（顺序无关），并满足指定切法。同一种食材可在多个位置重复填写，重复食材需要一致的切法要求。前置成品占用一个卡牌位置，所以四位置锅中复烹最多再添加三张卡；必须换锅，最多两次热加工。存在通用菜谱和指定切法的菜谱时优先匹配切法要求更多的菜谱；同等优先级冲突禁止导入。未命中经典菜谱时仍输出创意菜。

默认评分（改 balance.csv 或菜谱奖励即可调整）：

- 基础料理分 = 10 + 不同主料/配菜数 × 4 + 不同调味数 × 2 + 实际切配卡数 × 2 + 额外热加工次数 × 6。
- 命中经典菜谱再加 bonus_base + 不同调味数 × bonus_per_spice + 额外热加工次数 × bonus_per_extra_heat。
- 复烹计入前一道菜的实际食材和工序，但只使用最终匹配菜谱的奖励；不是把两道菜的分相加。
- 默认麻婆豆腐 30 分、花椒麻婆豆腐 36 分、椒香麻婆豆腐 42 分、麻婆豆腐煲 60 分。上菜时再由满意度折算。

## 菜系归属管理

`cuisines.csv` 中每行一个菜系（id,name,description）。`ingredients.csv` 和 `recipes.csv` 新增 `cuisine_id` 列，留空表示公共资源，填写菜系 ID 表示对应专属资源。真实食材引用与前置菜谱引用仍保存在每道菜的独立 .tres 中。公共菜只能使用公共原料与公共前置，专属菜可使用公共或所属菜系资源，跨菜系引用、未知菜系、同一可用菜谱池重叠配方会被校验拒绝。编辑器配方页提供菜系下拉框，食材和前置选项按归属筛选。

## 其他表格编辑规则

- 食材分类：main（主料）、side（配菜）、spice（调味）。tags 和食客 needs 用竖线 `|` 分隔，不同标签需与顾客需求使用相同文字。avoid 为单一忌口，可留空。颜色用 6 位 RGB 十六进制。
- in_supply 为 1 参与抽取，0 不参与。每个分类至少 4 个可抽取食材，每个菜系（公共加专属）的每个分类至少 4 种，且至少 1 种可抽取的专属调料。新增需切配的食材还需在 ingredient_cuts.csv 添加切法行；无切法的食材直接为就绪状态。
- cut_forms.csv 的 prep_multiplier、wok_multiplier、pot_multiplier 是对应处理时间倍率。切法 ID 与 recipe 表引用一致。
- 厨具当前只支持 board、wok、pot、supply；菜板 1 格，锅 1 至 4 格。升级每级耗时乘 time_multiplier，价格为基础成本加当前级数乘 upgrade_cost_step。
- 食客 first_day_seat 使用 1、2、3 或空白（前三个座位各一位）；portrait 选现有 0 至 4 号程序绘制形象。
- 人物姿态及胜负规则等仍由代码控制；食材和成品卡的可选 icon 由 Resource 设置；添加全新工位或第三次热加工需修改程序，而非仅增加一行。
- 目前支持 CSV，不直接读 .xlsx。可在外部工具使用额外列进行个人备注，但导入器只读取规定字段。

## 校验与测试

导入器检查必填字段、重复 ID、数值范围、引用、配方冲突、设备位置、补给池、前置菜与切法等。无效表格不会覆盖上次成功生成的资源。

```sh
godot --headless --path . --script res://tests/test_data_import.gd
godot --headless --path . --script res://tests/test_recipe_editor.gd
godot --headless --path . --script res://tests/test_individual_resources.gd
godot --headless --path . --script res://tests/test_cuisines.gd
```

专项测试在临时目录中验证表格导入、资源读取、菜谱名称和分数变化、设备时长、食客、错误定位与失败时的资源保护，不污染原始表格。

菜谱编辑器专项测试包含现有 55 道菜谱的实际规则预览、穷举校验调料列概率、草稿新增/复制/删除/下拉选择/保存、CSV 引号与换行、外部修改冲突防护。测试使用临时表格，不修改项目正式数据。

独立资源专项测试覆盖每个 .tres 的存在和真实引用、直接修改单个资源后实际烹饪分数变化、Inspector 回写/CSV 导入、图片保留、冲突保护与新增/删除资源。
