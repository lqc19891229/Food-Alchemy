extends SceneTree
const Importer = preload("res://tools/data_importer.gd")
const Store = preload("res://tools/resource_store.gd")
const Sync = preload("res://tools/resource_csv_sync.gd")
func _initialize() -> void:
	var importer := Importer.new()
	var args := OS.get_cmdline_user_args()
	var check_only := "--check" in args or "--verify" in args
	var result: Dictionary = Sync.export_tables() if "--export-resources" in args else (importer.compile() if check_only else importer.import_tables(Importer.TABLE_DIR,Importer.OUTPUT,"--overwrite-resources" in args))
	if not result.errors.is_empty():
		for problem in result.errors: printerr(problem)
		printerr("CSV 校验失败；未覆盖上次有效游戏数据。")
		quit(1)
		return
	var db: Resource = result.data
	print("CSV 校验通过：%d 食材、%d 切法、%d 菜谱、%d 设备、%d 食客。" % [db.catalog.size(),db.cut_forms.size(),db.recipes.size(),db.equipment.size(),db.guest_templates.size()])
	if "--verify" in args:
		var saved := Store.load_index(Importer.OUTPUT)
		if saved==null or not matches_database(saved,db) or saved.mapped_signature!=saved.mapped_digest() or not Store.link_errors(saved,Importer.OUTPUT).is_empty():
			printerr("生成资源已过期，请重新导入 CSV。")
			quit(2)
			return
		print("生成资源与 CSV 源一致。")
	elif "--export-resources" in args: print("已将独立 Resource 回写到 CSV。")
	elif not check_only: print("已生成独立 Resource 与索引 " + Importer.OUTPUT)
	quit(0)

func matches_database(saved: Resource, expected: Resource) -> bool:
	for field in ["schema_version","cuisines","source_hashes","catalog","cut_forms","pools","spice_names","recipes","equipment","guest_templates","balance"]:
		if saved.get(field)!=expected.get(field): return false
	return true
