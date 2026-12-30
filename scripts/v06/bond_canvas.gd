extends Control
signal changed
const Model=preload("res://scripts/v06/bond_model.gd")
const COLORS={"C":Color("#617385"),"H":Color("#dbeafe"),"O":Color("#d95f5f"),"N":Color("#9179d3"),"P":Color("#d59a49"),"S":Color("#58a886")}
var atoms:Array=[]
var edges:Array=[]
var positions:Array=[]
var selected:int=-1
var tool:String="move"
var bond_order:int=1
var atom_type:String="C"
var dragging:int=-1
var model=Model.new()
func _ready():
	custom_minimum_size=Vector2(340,260);mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
func graph()->Dictionary:return {"atoms":atoms.duplicate(),"edges":edges.duplicate(true)}
func set_graph(g:Dictionary):
	atoms=g.atoms.duplicate();edges=g.edges.duplicate(true);positions.clear();selected=-1;dragging=-1
	# Arrange a connected skeleton in a serpentine grid, with no clipped nodes.
	var columns=mini(9,maxi(2,ceili(sqrt(float(atoms.size())*1.7))))
	var rows=maxi(1,ceili(float(atoms.size())/columns))
	var w=maxf(size.x,340);var h=maxf(size.y,260)
	for i in range(atoms.size()):
		var r=int(i/columns);var c=i%columns
		if r%2==1:c=columns-1-c
		positions.append(Vector2(28+(w-56)*float(c)/maxi(1,columns-1),35+(h-70)*float(r)/maxi(1,rows-1)) if atoms.size()>1 else Vector2(w/2,h/2))
	queue_redraw();changed.emit()
func set_tool(t:String):
	tool=t;selected=-1;queue_redraw();changed.emit()
func set_atom(el:String):
	atom_type=el;set_tool("atom")
func set_bond(n:int):
	bond_order=n;set_tool("bond")
func nearest(pos:Vector2)->int:
	var result=-1;var best=21.0
	for i in range(positions.size()):
		var dist=positions[i].distance_to(pos)
		if dist<best:best=dist;result=i
	return result
func remove_atom(i:int):
	atoms.remove_at(i);positions.remove_at(i)
	var next=[]
	for e in edges:
		if i in [e[0],e[1]]:continue
		next.append([e[0]-int(e[0]>i),e[1]-int(e[1]>i),e[2]])
	edges=next;selected=-1
func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:dragging=-1;return
		var i=nearest(event.position)
		match tool:
			"atom":
				if i<0 and atoms.size()<32:
					atoms.append(atom_type);positions.append(clamp_position(event.position));selected=atoms.size()-1
				elif i>=0:atoms[i]=atom_type
			"bond","erase_bond":
				if i>=0:
					if selected<0:selected=i
					elif selected!=i:
						var index=-1
						for j in range(edges.size()):
							if [edges[j][0],edges[j][1]].has(selected) and [edges[j][0],edges[j][1]].has(i):index=j;break
						if tool=="erase_bond":
							if index>=0:edges.remove_at(index)
						elif index>=0:edges[index][2]=bond_order
						else:edges.append([selected,i,bond_order])
						selected=-1
			"delete":
				if i>=0:remove_atom(i)
			"move":
				selected=i;dragging=i
		queue_redraw();changed.emit();accept_event()
	elif event is InputEventMouseMotion and dragging>=0:
		positions[dragging]=clamp_position(event.position);queue_redraw();accept_event()
func clamp_position(p:Vector2)->Vector2:
	return Vector2(clampf(p.x,23,maxf(23,size.x-23)),clampf(p.y,23,maxf(23,size.y-23)))
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101c27"))
	for x in range(16,int(size.x),24):
		for y in range(16,int(size.y),24):draw_circle(Vector2(x,y),1,Color("#293c49"))
	for e in edges:
		var a:Vector2=positions[e[0]];var b:Vector2=positions[e[1]]
		var normal=(b-a).normalized().orthogonal()
		for j in range(e[2]):
			var offset=normal*(j-(e[2]-1)*0.5)*5
			draw_line(a+offset,b+offset,Color("#bdd4df"),2.5,true)
	var degree=[]
	degree.resize(atoms.size());degree.fill(0)
	for e in edges:degree[e[0]]+=e[2];degree[e[1]]+=e[2]
	var font=ThemeDB.fallback_font
	for i in range(atoms.size()):
		var p:Vector2=positions[i];var el=atoms[i]
		var remaining=int(Model.VALENCE[el])-degree[i]
		draw_circle(p,19,COLORS[el])
		if selected==i:draw_arc(p,22,0,TAU,32,Color("#72dfb6"),2,true)
		if remaining<0:draw_arc(p,21,0,TAU,32,Color("#ff7777"),3,true)
		draw_string(font,p+Vector2(-font.get_string_size(el,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x/2,6),el,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color("#122335") if el=="H" else Color.WHITE)
		if remaining>0 and el!="H":
			draw_string(font,p+Vector2(13,20),"H"+str(remaining),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("#dbeafe"))
