extends RefCounted
## Small, self-contained OOXML writer. ZIP entries stay in the virtual disk.
const Grid := preload("res://scripts/office_grid.gd")
const XML := '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
const REL := "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
const SHEET := "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
const MIME := "application/vnd.openxmlformats-officedocument."
const COLORS := ["202C41","2057A8","137956","B83935"]
const FILLS := ["FFFFFF","DBEAFE","D0F1E1","FFE8BF"]
const REL_START := '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'

static func _relation(id: int,kind: String,path: String) -> String:
	return '<Relationship Id="rId%d" Type="%s/%s" Target="%s"/>' % [id,REL,kind,path]

static func _type(path: String,kind: String) -> String:
	return '<Override PartName="/%s" ContentType="%s%s+xml"/>' % [path,MIME,kind]

static func encode(model: Dictionary) -> PackedByteArray:
	var parts := {}
	var word := model.has("blocks")
	var main := "word/document.xml" if word else "xl/workbook.xml"
	var types := '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
	parts["_rels/.rels"] = REL_START+_relation(1,"officeDocument",main)+"</Relationships>"
	if word:
		types += _type(main,"wordprocessingml.document.main")
		var body := '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>'
		for block in model.blocks:
			var style := '<w:sz w:val="%d"/><w:color w:val="%s"/>' % [block.pt*2,COLORS[block.color]]
			if block.bold:
				style += "<w:b/>"
			if block.italic:
				style += "<w:i/>"
			if block.underline:
				style += '<w:u w:val="single"/>'
			var text: String = ("•  " if block.bullet else "")+block.text.xml_escape()
			body += '<w:p><w:pPr><w:jc w:val="%s"/></w:pPr><w:r><w:rPr>%s</w:rPr><w:t xml:space="preserve">%s</w:t></w:r></w:p>' % [["left","center","right"][block.align],style,text]
		parts[main] = body+'<w:sectPr><w:pgSz w:w="11906" w:h="16838"/></w:sectPr></w:body></w:document>'
	else:
		types += _type(main,"spreadsheetml.sheet.main")+_type("xl/worksheets/sheet1.xml","spreadsheetml.worksheet")+_type("xl/styles.xml","spreadsheetml.styles")
		parts[main] = '<workbook xmlns="%s" xmlns:r="%s"><sheets><sheet name="Arkusz1" sheetId="1" r:id="rId1"/></sheets></workbook>' % [SHEET,REL]
		parts["xl/_rels/workbook.xml.rels"] = REL_START+_relation(1,"worksheet","worksheets/sheet1.xml")+_relation(2,"styles","styles.xml")+"</Relationships>"
		parts["xl/styles.xml"] = _styles()
		parts["xl/worksheets/sheet1.xml"] = _worksheet(model.cells)
	parts["[Content_Types].xml"] = types+"</Types>"
	return _zip(parts)

static func _styles() -> String:
	var xml := '<styleSheet xmlns="'+SHEET+'"><numFmts count="1"><numFmt numFmtId="164" formatCode="0.00 &quot;zł&quot;"/></numFmts><fonts count="2"><font><sz val="11"/></font><font><b/><sz val="11"/></font></fonts>'
	xml += '<fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
	for i in range(1,4):
		xml += '<fill><patternFill patternType="solid"><fgColor rgb="FF'+FILLS[i]+'"/></patternFill></fill>'
	xml += '</fills><borders count="1"><border/></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="24">'
	for fmt in [0,164,10]:
		for fill in [0,2,3,4]:
			for bold in 2:
				xml += '<xf xfId="0" numFmtId="%d" fontId="%d" fillId="%d" borderId="0" applyNumberFormat="1" applyFont="1" applyFill="1"/>' % [fmt,bold,fill]
	return xml+'</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>'

static func _worksheet(cells: Dictionary) -> String:
	var grid := Grid.new()
	grid.cells = cells
	var xml := '<worksheet xmlns="'+SHEET+'"><cols><col min="1" max="26" width="18" customWidth="1"/></cols><sheetData>'
	for r in Grid.ROWS:
		var row := ""
		for c in Grid.COLS.length():
			var ref := Grid.reference(c,r)
			if not cells.has(ref):
				continue
			var item: Dictionary = cells[ref]
			var style: int = item.format*8+item.fill*2+int(item.bold)
			var cell := '<c r="%s" s="%d"' % [ref,style]
			var value := grid.value(ref).replace(",",".")
			if value.is_valid_float():
				var formula := ""
				if item.text.begins_with("="):
					formula = "<f>"+Grid.standard(item.text.substr(1)).xml_escape()+"</f>"
				row += cell+">"+formula+"<v>"+value+"</v></c>"
			else:
				row += cell+' t="inlineStr"><is><t xml:space="preserve">'+grid.value(ref).xml_escape()+'</t></is></c>'
		if row:
			xml += '<row r="%d">' % (r+1)+row+"</row>"
	return xml+"</sheetData></worksheet>"

static func _crc(data: PackedByteArray) -> int:
	var crc := 0xffffffff
	for byte in data:
		crc = crc ^ byte
		for i in 8:
			crc = (crc>>1) ^ (0xedb88320 if (crc & 1) else 0)
	return crc ^ 0xffffffff

static func _fields(values: Array) -> PackedByteArray:
	var result := PackedByteArray()
	for v in values:
		result.append(v & 255)
		result.append((v>>8) & 255)
	return result

static func _zip(parts: Dictionary) -> PackedByteArray:
	var output := PackedByteArray()
	var directory := PackedByteArray()
	for path in parts:
		var data := (XML+str(parts[path])).to_utf8_buffer()
		var crc := _crc(data)
		var n := data.size()
		var start := output.size()
		var head := _fields([20,0,0,0,33,crc,crc>>16,n,n>>16,n,n>>16,path.length(),0])
		directory.append_array(_fields([0x4b50,0x0201,20]))
		directory.append_array(head)
		directory.append_array(_fields([0,0,0,0,0,start,start>>16]))
		directory.append_array(path.to_utf8_buffer())
		output.append_array(_fields([0x4b50,0x0403]))
		output.append_array(head)
		output.append_array(path.to_utf8_buffer())
		output.append_array(data)
	var offset := output.size()
	output.append_array(directory)
	output.append_array(_fields([0x4b50,0x0605,0,0,parts.size(),parts.size(),directory.size(),directory.size()>>16,offset,offset>>16,0]))
	return output
