extends "res://scripts/v03/matrix_restoration.gd"
const ReactionRules=preload("res://scripts/v04/reaction_rules.gd")
var reactor

func _init():
	super()
	reactor=ReactionRules.new(data,processes)
	archives.append_array([
		{"id":"fish_chips","name":"炸鱼薯条","code":"F-008","region":"英国","persona":"乔 · 港口饮食档案员","clue":"鱼片与马铃薯条经过油脂热反应，外层酥脆，带有鲜味和咸味。",
		"hints":["鳕鱼先切片，马铃薯先切条。","分别加入植物油，在热力反应舱煎制，然后混合装配。","目标：咸1–2、鲜1–3、香2–4；避免苦味。","多材料反应：鳕鱼片＋植物油；马铃薯条＋植物油。"],
		"op":"混合","roles":[role("鱼片",["fish_fillet"],["酥松"],"煎制"),role("薯条",["potato_sticks"],["清脆"],"煎制")],"flavor":{"sal":[1,2],"uma":[1,3],"aro":[2,4],"bit":[0,0]},"supply":{},"reaction":"一层酥脆之后还有柔软的鱼肉，原来质感也有记忆！","memory":"港口与马铃薯共同组成一份街头饮食。"},
		{"id":"fruit_yogurt","name":"水果酸奶杯","code":"F-009","region":"跨地区饮食","persona":"米拉 · 乳品档案员","clue":"柔滑的酸乳与果肉形成冷食，酸甜交织。",
		"hints":["牛乳使用生化反应罐发酵获得酸奶。","苹果切片作为果肉层，与酸奶分层装配。","目标：酸1–3、甜2–4；避免苦味。"],
		"op":"分层","roles":[role("酸乳",["b09_mea"],["顺滑"],"发酵"),role("果肉",["apple"],["清脆"],"薄片")],"flavor":{"sou":[1,3],"swe":[2,4],"bit":[0,0]},"supply":{},"reaction":"酸与甜并没有相互抵消，反而让每一口都变得不同。","memory":"发酵与水果带来清爽的餐桌体验。"},
		{"id":"icecream_cup","name":"芒果冰淇淋杯","code":"F-010","region":"跨地区饮食","persona":"凯 · 低温食品研究员","clue":"冷冻的乳脂基料配上芒果泥，细腻柔软，带有明显的甜味。",
		"hints":["牛乳、奶油、甜味元素进入融合反应炉乳化，再低温冷冻。","芒果研磨为果泥，与冰淇淋分层。","目标：甜3–5、香1–3；避免苦味。","先乳化得到冰淇淋基料，基料冷冻后才能装配。"],
		"op":"分层","roles":[role("冰淇淋",["icecream_base"],["软糯"],"冷冻"),role("果泥",["mango"],["顺滑"],"泥状")],"flavor":{"swe":[3,5],"aro":[1,3],"bit":[0,0]},"supply":{},"reaction":"冰冷的样品竟然这么柔软，甜味从舌尖慢慢散开。","memory":"未来人重新认识了冷冻甜食。"}
	])
	for a in archives:
		for id in Data.STRUCT:a.supply[id]=18
		for id in Data.FLAVOR:a.supply[id]=5

func process(id:String,op:String)->String:
	var p=reactor.plan([id],op)
	return p.get("primary","") if p.ok else ""
