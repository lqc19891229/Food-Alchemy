extends "res://scripts/v10/program_canvas.gd"
func _ready():
	super._ready()
	resized.connect(clamp_nodes)
func clamp_nodes():
	for i in range(positions.size()):positions[i]=clamp_position(positions[i])
	queue_redraw()
func restore_snapshot(v:Dictionary):
	super.restore_snapshot(v);clamp_nodes()
func _gui_input(event):
	if event is InputEventMouseMotion and dragging<0:return
	super._gui_input(event)
