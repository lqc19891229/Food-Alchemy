# V0.22 美食推理与感官鉴定

## 调查档案
10 个委托分别配置四类初始现存记录（外观、口感、感官、地域）和四个顾客追问主题（香味、外观口感、制作过程、地域记忆）。共 40 条初始记录、40 条顾客回答。问答为原创角色叙事和该游戏代表配方的线索，不是考证现实全部地区做法。顾客肖像使用统一高清像素图集 `assets/pixel/customers.png`（2×5，与菜品索引对应）。

- 工坊选择开放/已完成委托后可打开调查档案；工作台左侧随时打开。未开放委托不可访问；提问免费、不消耗打印原料；已问过的回答直接记录，重复提问不计数。
- 调查档案不更换当前目标、库存或设备。已交付委托也可回看。初始线索不显示谜底菜名。

## 模拟品鉴
V20 原有路线和交付判定不变。将实际选中成品的诊断结构化为缺失主材、调味、额外材料、份量、工序/依赖缺失及最终组合状态。V22 由这些实际规则结果估算外观、食材构成、风味、口感四项，使用缺失要素的间接提示而非虚构真实试吃。四项是游戏提示估算，不是物理/生化模拟，也不是四项平均决定交付。复原度仍采用 V20 原有评分。
- 例如缺花椒时出现缺麻感，而不是默认直接说花椒；可主动查看含具体工艺/材料的详细诊断。
- 成功显示原菜品图与复原成功结果；交付仍再次核验，直接提交也会记录一个鉴定实验；已经鉴定成功的同一成品交付不重复记录。

## 实验笔记
每次所选成品实际鉴定保存序号、材料份量、实际祖先加工事件、原复原度、四维分数、完成状态与品鉴发现，独立于未选库存。可选择 A/B 两个历史实验，展示分数变化、材料增减以及最早变化的加工工序，同时查看两次原始记录。旧存档只有累计成绩，没有明细记录，故迁移时不伪造历史。

## 存档与版本范围
默认入口 `scenes/investigation_workshop.tscn`，独立 `user://food_alchemy_workshop_v22.json`，迁移 V21/V20/V19 工坊及更旧图鉴，保留所有原存档；调查回答与实验笔记随 V22 保存。自由料理发现、开放式定制、额外食材获取和真实感官模拟暂缓。

## 验证
```
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_investigation_v22.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_refinement_v20.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_pixel_workshop_v21.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_custom_workshop_v19.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_culinary_workflow_v18.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tests/test_culinary_archive_v17.gd
```
