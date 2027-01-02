# 食物炼金术 / Food Alchemy — V0.28

公元 2367 年，传统料理已成为稀缺的文化记忆。玩家从深空食品店与研发工坊起步，探索食材、研发打印蓝图，根据历史美食资料与顾客的记忆复原料理，逐步发展为地球美食餐厅。未来经营收入用于购买原料、食材与料理资料及设备升级，特殊订制委托保留，遗迹探索计划已放弃。本游戏的合成方法为虚构游戏规则，而非现实食品工程。

## 当前：V0.28 架构整理版（单格玩法不变）

- 九种基础物质各对应一种初级食材，研发一次永久解锁打印蓝图。目前只开放中心 1 号位。
- 使用食品打印机 → 备料台 → 料理机完成料理，共享库存，支持批量打印、加工、撤销、鉴定及交付。
- 目前只有糖水和标准营养羹两份训练委托；第 2–7 格、正式美食委托、菜单经营与资料交易暂未开放。
- 已有 9 张独立食材 PNG，当前九种食材均已绑定图片。新图标准为 128×128 PNG，旧 126×126 图兼容。
- 旧 66 项完整食材配方保留在 `data/archives/position_recipes_v027_full.json`，不进入当前配方管理器或游戏目录。

## 运行及开发

1. 用 Godot 4.6 导入根目录 `project.godot`。
2. F5 启动 `scenes/workshop.tscn`，建议分辨率 1360×820。
3. 项目 → 工具 → 食物炼金术：食材管理器，或打开 `scenes/recipe_manager.tscn` 按 F6，可新建、编辑、复制、删除食材，调整合成位置并选择独立图片；支持导出与载入 .xlsx（先预览应用草稿，再保存至游戏）。
4. 管理器保存每种食材至 `data/ingredients/<id>.tres`（含合成排列），游戏通过 `data/ingredient_registry.tres` 统一读取。数据冲突阻止保存，进度警告可确认后保存；图片规格提醒不阻止合法配方草稿。保存后重新运行游戏。
5. 当前独立存档 `user://food_alchemy_workshop_v27_stage1.json`，不自动导入或覆盖旧版本存档。

## 核心文档

以这六份文档作为当前维护标准，新功能持续更新对应文档，不为每个版本新增重复说明。

| 文档 | 用途 |
| --- | --- |
| [GAME_DESIGN.md](docs/GAME_DESIGN.md) | 世界观、核心乐趣、设计约束、当前方向 |
| [CORE_GAMEPLAY.md](docs/CORE_GAMEPLAY.md) | 食材研发、三设备料理流程、鉴定、委托、经济、运行维护 |
| [STAGE1_INGREDIENTS.md](docs/STAGE1_INGREDIENTS.md) | 当前九种单格食材配方与训练委托 |
| [ASSET_ART_STANDARD.md](docs/ASSET_ART_STANDARD.md) | 图片文件规格、美术风格、容器、生成提示词 |
| [RECIPE_MANAGER.md](docs/RECIPE_MANAGER.md) | Godot 食材管理器使用与保存校验 |
| [FUTURE_PLANS.md](docs/FUTURE_PLANS.md) | 后续阶段、饭店经营、资料交易、待办和历史研发入口 |

历史参考：[V0.27 清理前完整快照](https://github.com/lqc19891229/Food-Alchemy/tree/ff16d751496b6143eefa80c15a0ba2bed468384b)。旧原型和设计文档可从 Git 历史恢复。

## 项目目录

- `project.godot`：当前场景入口及窗口、插件配置。
- `scenes/`：游戏场景及独立食材管理器。
- `scripts/core/`：食材资源与基础料理数据/模型；`scripts/research/`：合成及研发；`scripts/cooking/`：三设备、库存、工艺；
- `scripts/commissions/`：委托、经济、调查数据及模型；`scripts/workshop/`：工坊界面与导航；`scripts/ui/`：美术资源接口。
- `scripts/tools/`、`addons/food_recipe_manager/`：食材管理器和 Godot 工具菜单。
- `data/`：游戏配方及历史数据；Excel 可双向交换草稿，不自动同步。
- `assets/`：独立食材图片、工坊、菜品和角色等资源。
- `docs/`：现行六份设计与维护文档。
- `tests/`：自动化回归测试。

## 回归验证

在项目根目录运行；Linux 请使用隔离的存档目录，避免覆盖正常游玩进度。

```bash
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/test_position_v27.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/test_ingredient_manager.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/test_recipe_manager.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/test_ingredient_excel.gd
```

仍被现行逻辑继承的模块回归测试位于 `tests/`，测试专用场景位于 `tests/fixtures/`。早期原型已从主分支移除。V0.28 不改变 V0.27 单格存档文件名、格式或现有玩法。
