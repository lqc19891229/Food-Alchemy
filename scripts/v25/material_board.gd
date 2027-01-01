extends "res://scripts/v24/structure_board.gd"
const Materials=preload("res://scripts/v25/material_data.gd")

func token_name(token:String)->String:return Materials.label(token)
func token_color(token:String)->Color:return Materials.family(token)
