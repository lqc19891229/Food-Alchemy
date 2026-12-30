extends Control
const Bond=preload("res://scripts/v06/bond_canvas.gd")
var molecule:Dictionary={}
func _ready():
	custom_minimum_size=Vector2(260,215);size_flags_horizontal=Control.SIZE_EXPAND_FILL;mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func set_reference(g:Dictionary):
	molecule=g.duplicate(true);queue_redraw()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101c27"))
	var font=get_theme_default_font()
	if molecule.is_empty():
		draw_string(font,Vector2(14,size.y/2),"尚未选择参考分子",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#91a9ae"));return
	var atoms=molecule.atoms;var n=atoms.size();var positions=[]
	var columns=mini(7,maxi(2,ceili(sqrt(float(n)*1.5))));var rows=maxi(1,ceili(float(n)/columns))
	for i in range(n):
		var r=int(i/columns);var c=i%columns
		if r%2==1:c=columns-1-c
		positions.append(size/2 if n==1 else Vector2(22+(size.x-44)*float(c)/maxi(1,columns-1),22+(size.y-48)*float(r)/maxi(1,rows-1)))
	for e in molecule.edges:
		var a:Vector2=positions[e[0]];var b:Vector2=positions[e[1]];var normal=(b-a).normalized().orthogonal()
		for j in range(e[2]):
			var off=normal*(j-(e[2]-1)*0.5)*3.5
			draw_line(a+off,b+off,Color("#b7cdd4"),1.7,true)
	for i in range(n):
		var p:Vector2=positions[i];var el=atoms[i]
		draw_circle(p,12,Bond.COLORS.get(el,Color("#607d8b")))
		draw_string(font,p+Vector2(-font.get_string_size(el,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x/2,4),el,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#122335") if el=="H" else Color.WHITE)
		draw_string(font,p+Vector2(-11,24),"#"+str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#a9c8d3"))
