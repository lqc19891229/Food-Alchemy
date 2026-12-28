# 游戏数据管理

**CSV 是唯一的编辑源**，`generated/game_data.tres` 是导入器生成的 Godot Resource 数据库。不要手动编辑生成文件，也不需要为每道菜写 GDScript 或建立一个单独的 .tres。

## 使用 Excel / WPS / LibreOffice

1. 打开 `data/tables/recipes.csv`（UTF-8，逗号分隔，首行为英文列名）。
2. 可以筛选、排序、修改单元格，或复制一行并给新菜谱一个唯一 ID。其他表的 ID 也保持稳定，不使用中文名称作为引用。
3. 保存为 **CSV UTF-8（逗号分隔）**，不要保存成 .xlsx、GBK 或制表符分隔文件。Excel 中若遇到乱码，可使用「数据 → 自文本/CSV」，选择 UTF-8。各个 CSV 分开保存，保留表头，不合并单元格。
4. 回到 Godot，停止正在运行的游戏，点击「项目 → 工具 → Wok Express：检查 CSV 游戏数据」，修正报错（输出包含 CSV 文件名和所在行）。
5. 点击「项目 → 工具 → Wok Express：导入 CSV 游戏数据」。通过校验后才生成 `data/generated/game_data.tres`。
6. 按 F5 重新运行，料理指南、烹饪结果、分数等读取新资源。
7. 提交修改过的 CSV 和生成的 .tres，使其他开发者无需重新导入即可运行。

项目已启用 Wok Data 插件。如果菜单未出现，请在「项目 → 项目设置 → 插件」中启用它。外部 CSV 不会自动热更新游戏；保存后必须重新导入。CSV 文件夹内的 .gdignore 用于避免 Godot 把作者数据当作翻译等资源进行默认导入。

也可以在命令行执行，或用于持续集成：

```sh
# 检查数据，不生成文件
godot --headless --path . --script res://tools/import_data.gd -- --check

# 检查并生成资源
godot --headless --path . --script res://tools/import_data.gd

# 检查 CSV 与已生成 .tres 完全一致（过期退出码 2，校验失败退出码 1）
godot --headless --path . --script res://tools/import_data.gd -- --verify
```

Windows 若未配置 PATH，用 Godot 可执行程序的完整路径替换 godot。

## 表格总览

| 表格 | 作用 |
| --- | --- |
| recipes.csv | 菜谱名称、工位、前置菜、食材、切法、奖励 |
| ingredients.csv | 食材名称、类型、标签、颜色、创意菜风味前缀、是否参与补给 |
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

## 其他表格编辑规则

- 食材分类：main（主料）、side（配菜）、spice（调味）。tags 和食客 needs 用竖线 `|` 分隔，不同标签需与顾客需求使用相同文字。avoid 为单一忌口，可留空。颜色用 6 位 RGB 十六进制。
- in_supply 为 1 参与抽取，0 不参与。每个分类至少 4 个可抽取食材，且调味池至少一个带「麻辣」标签。新增需切配的食材还需在 ingredient_cuts.csv 添加切法行；无切法的食材直接为就绪状态。
- cut_forms.csv 的 prep_multiplier、wok_multiplier、pot_multiplier 是对应处理时间倍率。切法 ID 与 recipe 表引用一致。
- 厨具当前只支持 board、wok、pot、supply；菜板 1 格，锅 1 至 4 格。升级每级耗时乘 time_multiplier，价格为基础成本加当前级数乘 upgrade_cost_step。
- 食客 first_day_seat 使用 1、2、3 或空白（前三个座位各一位）；portrait 选现有 0 至 4 号程序绘制形象。
- 人物姿态、食材图标、胜负规则等仍由代码控制；添加全新工位或第三次热加工需修改程序，而非仅增加一行。
- 目前支持 CSV，不直接读 .xlsx。可在外部工具使用额外列进行个人备注，但导入器只读取规定字段。

## 校验与测试

导入器检查必填字段、重复 ID、数值范围、引用、配方冲突、设备位置、补给池、前置菜与切法等。无效表格不会覆盖上次成功生成的资源。

```sh
godot --headless --path . --script res://tests/test_data_import.gd
```

专项测试在临时目录中验证表格导入、资源读取、菜谱名称和分数变化、设备时长、食客、错误定位与失败时的资源保护，不污染原始表格。
