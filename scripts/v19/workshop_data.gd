extends RefCounted
# All missions refer to the existing archive IDs; no answer is shown before discovery.
const ORDERS=[
	{"id":"mapo","title":"故乡的红色晚餐","customer":"林岚 · 货运领航员","type":"记忆委托","dialogue":"我从祖母的终端里找到了这张照片。她说那种又麻又辣的味道，能让人想起家乡。可以替我复原它吗？","reward":110,"rep":1,"unlock":0},
	{"id":"dumpling","title":"最后一张团圆照","customer":"周宁 · 维修工程师","type":"私人委托","dialogue":"家族聚会的照片只剩这一张。我记得柔软的外皮和咸香的馅料，想在纪念日前再吃一次。","reward":125,"rep":1,"unlock":0},
	{"id":"pork","title":"旧地球家常菜","customer":"乔伊 · 民俗档案员","type":"档案复原","dialogue":"资料里说肉块要慢慢变得软糯而红亮。我们缺少实际样本，请按残存记录复原。","reward":140,"rep":1,"unlock":1},
	{"id":"sushi","title":"海的颜色","customer":"澪 · 航站医师","type":"记忆委托","dialogue":"家里留下的照片上有橙色鱼片和白色米粒。祖父总说那份微酸的清爽味道像海风。","reward":135,"rep":1,"unlock":1},
	{"id":"burger","title":"便携的地球午餐","customer":"埃利斯 · 古物收藏家","type":"收藏委托","dialogue":"听说古地球曾把一整顿饭夹在面包之间。我想收藏一份真正的复原品，而不是模型。","reward":150,"rep":1,"unlock":2},
	{"id":"hummus","title":"共享餐桌","customer":"萨米拉 · 文化研究员","type":"文化研究","dialogue":"这份浅色豆泥曾放在家族共餐的桌上。我们正在重建传统饮食档案，需要一份真实样本。","reward":145,"rep":1,"unlock":2},
	{"id":"taco","title":"薄饼里的节日","customer":"伊内斯 · 空间站居民","type":"特殊庆典","dialogue":"我要给朋友准备生日惊喜。这张图是她最珍惜的故乡食物，薄饼上有肉和鲜辣的配料。","reward":165,"rep":1,"unlock":3},
	{"id":"fish_chips","title":"港口的金色记忆","customer":"诺亚 · 退休船长","type":"记忆委托","dialogue":"老港口的食物是金黄色的，鱼片和薯块刚出锅时格外酥脆。能让我再尝一次吗？","reward":175,"rep":1,"unlock":3},
	{"id":"fruit_yogurt","title":"透明杯中的清晨","customer":"安雅 · 植物学家","type":"私人委托","dialogue":"照片里有柔滑的白色食物和鲜亮果肉。我想复原这份清爽的早餐，作为温室开幕礼物。","reward":160,"rep":1,"unlock":4},
	{"id":"icecream_cup","title":"冷冻的夏天","customer":"阿克塞尔 · 博物馆策展人","type":"文化研究","dialogue":"古地球曾有一种绵密的冷冻甜品。这张影像来自夏日档案，请替博物馆复原它。","reward":180,"rep":1,"unlock":4},
]
static func find(id:String)->Dictionary:
	for o in ORDERS:
		if o.id==id:return o
	return {}
