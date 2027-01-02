extends RefCounted
## Native OOXML exchange. No Excel installation, Python or external plugin required.
const ITEMS_SHEET="食材"
const RECIPES_SHEET="合成配方"
const ITEM_HEADERS=["原ID（改名时保留）","食材ID","名称","基础分类","打印分类","图片资源路径"]
const RECIPE_HEADERS=["食材ID","七格排列","料理用途"]
const NS="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
const REL="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
const PKG="http://schemas.openxmlformats.org/package/2006/relationships"
const DECL='<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
const MAX_XML=16*1024*1024
const MAX_ROWS=10000

static func failure(message:String)->Dictionary:return {"ok":false,"error":message}

static func escape(value:Variant)->String:
	return str(value).xml_escape(true)

static func column_name(index:int)->String:
	var s:String=""
	var n:int=index+1
	while n>0:
		n-=1
		s=char(65+n%26)+s
		n=int(n/26)
	return s

static func sheet_xml(rows:Array,widths:Array)->String:
	var out:PackedStringArray=[DECL,'<worksheet xmlns="'+NS+'"><sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>']
	for i in range(widths.size()):
		out.append('<col min="%d" max="%d" width="%d" customWidth="1"/>'%[i+1,i+1,widths[i]])
	out.append("</cols><sheetData>")
	for i in range(rows.size()):
		out.append('<row r="%d">'%(i+1))
		for j in range(rows[i].size()):
			out.append('<c r="%s%d" t="inlineStr" s="%d"><is><t xml:space="preserve">%s</t></is></c>'%[column_name(j),i+1,1 if i==0 else 2,escape(rows[i][j])])
		out.append("</row>")
	out.append('</sheetData><autoFilter ref="A1:%s%d"/></worksheet>'%[column_name(widths.size()-1),rows.size()])
	return "".join(out)

static func export_file(path:String,items:Dictionary,recipes:Array)->Dictionary:
	if not path.to_lower().ends_with(".xlsx"):return failure("请选择 .xlsx 文件。")
	var ingredients:Array=[ITEM_HEADERS]
	for id in items:
		var item:Dictionary=items[id]
		var image:Texture2D=item.get("image")
		if image!=null and (image.resource_path.is_empty() or not image.resource_path.begins_with("res://") or "::" in image.resource_path):
			return failure("食材 "+id+" 的图片不是独立项目资源，无法导出其路径。")
		ingredients.append([id,id,item.name,item.category,item.display_category,image.resource_path if image!=null else ""])
	var arrangements:Array=[RECIPE_HEADERS]
	for row in recipes:arrangements.append(row)
	var files:Dictionary={
		"[Content_Types].xml":DECL+'<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>',
		"_rels/.rels":DECL+'<Relationships xmlns="'+PKG+'"><Relationship Id="rId1" Type="'+REL+'/officeDocument" Target="xl/workbook.xml"/></Relationships>',
		"xl/workbook.xml":DECL+'<workbook xmlns="'+NS+'" xmlns:r="'+REL+'"><sheets><sheet name="'+ITEMS_SHEET+'" sheetId="1" r:id="rId1"/><sheet name="'+RECIPES_SHEET+'" sheetId="2" r:id="rId2"/></sheets></workbook>',
		"xl/_rels/workbook.xml.rels":DECL+'<Relationships xmlns="'+PKG+'"><Relationship Id="rId1" Type="'+REL+'/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="'+REL+'/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="'+REL+'/styles" Target="styles.xml"/></Relationships>',
		"xl/styles.xml":DECL+'<styleSheet xmlns="'+NS+'"><fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF35645D"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="49" fontId="1" fillId="2" borderId="0" xfId="0" applyNumberFormat="1"/><xf numFmtId="49" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>',
		"xl/worksheets/sheet1.xml":sheet_xml(ingredients,[26,24,22,20,20,55]),
		"xl/worksheets/sheet2.xml":sheet_xml(arrangements,[24,18,60])
	}
	var temp:String=path+".tmp"
	if FileAccess.file_exists(temp):return failure("临时文件已存在："+temp)
	var pack=ZIPPacker.new()
	var err:Error=pack.open(temp)
	if err!=OK:return failure("无法创建 Excel："+error_string(err))
	for name in files:
		err=pack.start_file(name)
		if err==OK:err=pack.write_file(str(files[name]).to_utf8_buffer())
		if err==OK:err=pack.close_file()
		if err!=OK:break
	var close_err:Error=pack.close()
	if err!=OK or close_err!=OK:
		DirAccess.remove_absolute(temp)
		return failure("写入 Excel 失败。")
	err=DirAccess.rename_absolute(temp,path)
	if err!=OK:
		DirAccess.remove_absolute(temp)
		return failure("无法保存 Excel，文件可能正在被其他程序占用："+error_string(err))
	return {"ok":true}

static func part(zip:ZIPReader,path:String)->XMLParser:
	if not zip.file_exists(path):return null
	var data:PackedByteArray=zip.read_file(path)
	if data.is_empty() or data.size()>MAX_XML:return null
	var parser=XMLParser.new()
	if parser.open_buffer(data)!=OK:return null
	return parser

static func attr(p:XMLParser,name:String)->String:
	return p.get_named_attribute_value_safe(name)

static func tag(p:XMLParser)->String:return p.get_node_name().get_slice(":",p.get_node_name().get_slice_count(":")-1)

static func target_path(path:String)->String:
	var dest:String=path.trim_prefix("/") if path.begins_with("/") else "xl/"+path
	if not dest.begins_with("xl/") or ".." in dest.split("/") or "\\" in dest:return ""
	return dest

static func shared_strings(p:XMLParser)->Dictionary:
	if p==null:return failure("无法读取 Excel 共享字符串。")
	var values:Array=[]
	var value:String=""
	var in_text:bool=false
	var in_item:bool=false
	var err:Error=p.read()
	while err==OK:
		if p.get_node_type()==XMLParser.NODE_ELEMENT:
			if tag(p)=="si":
				value=""
				in_item=true
				if p.is_empty():values.append("");in_item=false
			elif tag(p)=="t" and in_item:in_text=not p.is_empty()
		elif p.get_node_type()==XMLParser.NODE_TEXT and in_text:value+=p.get_node_data()
		elif p.get_node_type()==XMLParser.NODE_ELEMENT_END:
			if tag(p)=="t":in_text=false
			elif tag(p)=="si":values.append(value);in_item=false
		err=p.read()
	if err!=ERR_FILE_EOF:return failure("共享字符串 XML 无效。")
	return {"ok":true,"values":values}

static func column_index(ref:String)->int:
	var n:int=0
	for c in ref:
		if c<"A" or c>"Z":break
		n=n*26+c.unicode_at(0)-64
		if n>64:return -1
	return n-1

static func sheet_rows(p:XMLParser,strings:Array,width:int)->Dictionary:
	if p==null:return failure("工作表缺失或过大。")
	var rows:Array=[]
	var row:Array=[]
	var current:int=-1
	var row_number:int=0
	var value:String=""
	var kind:String=""
	var reading:bool=false
	var in_row:bool=false
	var err:Error=p.read()
	while err==OK:
		var node:int=p.get_node_type()
		if node==XMLParser.NODE_ELEMENT:
			match tag(p):
				"row":
					row_number=int(attr(p,"r")) if attr(p,"r").is_valid_int() else row_number+1
					row=[]
					row.resize(width)
					row.fill("")
					in_row=not p.is_empty()
					if rows.size()>MAX_ROWS or row_number>MAX_ROWS:return failure("工作表超过 %d 行。"%MAX_ROWS)
				"c":
					if in_row:
						current=column_index(attr(p,"r"))
						if current<0:return failure("第 %d 行单元格地址无效。"%row_number)
						kind=attr(p,"t")
						value=""
						if p.is_empty():current=-1
				"f":
					if in_row:return failure("第 %d 行含公式，请粘贴为值后载入。"%row_number)
				"v","t":
					if current>=0:reading=not p.is_empty()
		elif node==XMLParser.NODE_TEXT and reading:value+=p.get_node_data()
		elif node==XMLParser.NODE_ELEMENT_END:
			match tag(p):
				"v","t":reading=false
				"c":
					if current>=0:
						if kind=="s":
							if not value.is_valid_int() or int(value)<0 or int(value)>=strings.size():return failure("第 %d 行共享字符串索引无效。"%row_number)
							value=str(strings[int(value)])
						elif kind=="e":return failure("第 %d 行含 Excel 错误值。"%row_number)
						if current<width:row[current]=value
						elif not value.strip_edges().is_empty():return failure("第 %d 行存在额外数据列，请保留导出表结构。"%row_number)
					current=-1
					reading=false
				"row":
					if in_row and row.any(func(v):return not str(v).strip_edges().is_empty()):rows.append({"line":row_number,"cells":row})
					in_row=false
		err=p.read()
	if err!=ERR_FILE_EOF:return failure("工作表 XML 无效。")
	return {"ok":true,"rows":rows}

static func read_file(path:String)->Dictionary:
	if not path.to_lower().ends_with(".xlsx"):return failure("仅支持 .xlsx，请先另存为 Excel 工作簿。")
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null:return failure("无法打开 Excel 文件。")
	var length:int=file.get_length()
	file.close()
	if length>MAX_XML:return failure("Excel 文件过大。")
	var zip=ZIPReader.new()
	if zip.open(path)!=OK:return failure("不是有效的 .xlsx 文件，或文件正在被占用。")
	var result:Dictionary=read_package(zip)
	zip.close()
	return result

static func read_package(zip:ZIPReader)->Dictionary:
	var book=part(zip,"xl/workbook.xml")
	var rels=part(zip,"xl/_rels/workbook.xml.rels")
	if book==null or rels==null:return failure("Excel 缺少工作簿结构。")
	var paths:Dictionary={}
	var shared_path:String=""
	while rels.read()==OK:
		if rels.get_node_type()==XMLParser.NODE_ELEMENT and tag(rels)=="Relationship":
			if attr(rels,"TargetMode")=="External":continue
			var target:String=target_path(attr(rels,"Target"))
			if attr(rels,"Type").ends_with("/worksheet"):paths[attr(rels,"Id")]=target
			elif attr(rels,"Type").ends_with("/sharedStrings"):shared_path=target
	var sheets:Dictionary={}
	while book.read()==OK:
		if book.get_node_type()==XMLParser.NODE_ELEMENT and tag(book)=="sheet":
			sheets[attr(book,"name")]=paths.get(attr(book,"r:id"),"")
	if not sheets.has(ITEMS_SHEET) or not sheets.has(RECIPES_SHEET):return failure("找不到「食材」和「合成配方」工作表，请使用管理器导出的模板。")
	var strings:Array=[]
	if not shared_path.is_empty():
		var parsed:Dictionary=shared_strings(part(zip,shared_path))
		if not parsed.ok:return parsed
		strings=parsed.values
	var output:Dictionary={"ok":true}
	for spec in [[ITEMS_SHEET,ITEM_HEADERS,"items"],[RECIPES_SHEET,RECIPE_HEADERS,"recipes"]]:
		var parsed:Dictionary=sheet_rows(part(zip,sheets[spec[0]]),strings,spec[1].size())
		if not parsed.ok:return failure(spec[0]+"："+parsed.error)
		var rows:Array=parsed.rows
		if rows.is_empty() or rows[0].line!=1 or rows[0].cells!=spec[1]:return failure(spec[0]+"：表头不匹配，请保留导出的列名和顺序。")
		rows.pop_front()
		output[spec[2]]=rows
	return output
