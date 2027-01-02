# V0.21 高清像素工坊

## 艺术方向
原创深空定制工坊：高清像素画、暖铜设备、深青金属与琥珀照明、窗外星空。游戏内使用最近邻纹理采样、清晰方形描边及像素风插图。中文界面保持原有易读字体，不强制以像素字损害可读性。旧版工坊和图片不删除。

## 图集及操作
- `assets/pixel/workshop.png`：工坊背景，沿用三设备与委托终端可点击区域；设备界面采用同一背景中的设备特写。
- 历史 `ingredients.png`：8×7 图集，56 个食材。当前版本已裁剪为 `assets/ingredients/<id>.png` 独立图片；旧场景也通过独立文件读取，原图集仅作历史源素材。
- `dishes.png`：2×5 图集，原10道料理的对应像素档案图。
- `states.png`：4×4 图集，16种复用加工图，例如豆腐片/丁/块、切碎肉类、豆泥、面坯、裹粉、米饭、煎制、炖煮、油炸和烘焙。图像仅为已发生状态的视觉示意，不用于鉴定，不代表真实温度或精确外观。没有对应状态图的样品用实际材料图标、加工名称和完整材料名称显示。
- 食品打印机支持图片卡片选择、分类及别名搜索、实时队列、批量打印结果。库存每项皆独立，保持原有成本、撤销与移除行为。
- 备料及料理设备显示选中样品、工艺可执行条件和最后一次成功操作的真实输入/输出；变动后立即更新，高亮结果，不增加真实时间等待。未通过鉴定的样品不会显示目标菜品作为实际成品。
- 工艺记录、鉴定及交付逻辑沿用 V20。无新增食材、菜谱、经营机制或解锁小游戏。未做逐帧设备动画、拖拽操作、所有组合的专属图像、连续物理模拟；这避免素材组合爆炸。

## 存档
新场景 `scenes/pixel_workshop.tscn` 默认启动；`user://food_alchemy_workshop_v21.json` 独立保存。优先迁移 V20，再迁移 V19 的在制品、撤销栈、经济与图鉴；无工坊存档则兼容 V18/V17 图鉴。视觉过程预览不写入存档，恢复时以真实库存、工序重新显示。旧版本不覆盖。

## 验证
```
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_pixel_workshop_v21.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_refinement_v20.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_custom_workshop_v19.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_culinary_workflow_v18.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_culinary_archive_v17.gd
```
