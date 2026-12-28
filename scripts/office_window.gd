extends "res://scripts/desktop_window.gd"
## Virtual office workspace. All keyboard, pointer, clipboard and file operations
## are routed through the current host desktop, including KVM sessions.
const Files := Session.Files
const Software := Session.Software
var entered_key := ""
var key_error := ""
const Grid := preload("res://scripts/office_grid.gd")
const Writer := preload("res://scripts/office_files.gd")
const DOC := "docx"
const BOOK := "xlsx"
const BLUE := Color("2056a4")
const GREEN := Color("126846")
const ORANGE := Color("bd4927")
const WORD_TOOLS := ["B","I","U","−","","+","Kolor","Do lewej","Środek","Do prawej","• Lista"]
const GRID_TOOLS := ["B","Tło","Ogólne","Waluta","Procent","Σ Suma","Średnia","Min","Max","Wyczyść"]
var kind := ""
var file := {}
var revision := 0
var dirty := false
var read_only := false
var prompt := ""
var filename := ""
var destination := 0
var replace_name := true
var pending := {}
var notice := ""
var blocks := []
var grid := Grid.new()
var cursor := Vector2i.ZERO
var edit := false
var buffer := ""
var select_all := false
var history := []
var redo := []
var first := Vector2i.ZERO
var shift_y := 0.0
var lines := []
var follow := true
var italic_font := FontVariation.new()
var bold_italic := FontVariation.new()

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	minimum = Vector2(940,534)
	size = Vector2(1096,614)
	position = (shell.work.get_center()-size/2).round()
	italic_font.base_font = ThemeDB.fallback_font
	italic_font.variation_transform = Transform2D(Vector2.RIGHT,Vector2(-0.2,1),Vector2.ZERO)
	bold_italic.base_font = ThemeDB.fallback_font
	bold_italic.variation_transform = italic_font.variation_transform
	bold_italic.variation_embolden = 0.8
	if not Software.activated(session.config,app.to_lower()):
		prompt = "activation"
	else:
		start("" if app=="ONLYOFFICE" else (DOC if app=="Word" else BOOK))

func block(text := "") -> Dictionary:
	return {"text":text,"bold":false,"italic":false,"underline":false,"pt":12,"bullet":false,"align":0,"color":0}

func blank_cell() -> Dictionary:
	return {"text":"","bold":false,"fill":0,"format":0}

func title_name() -> String:
	return file.get("name","Dokument1.docx" if kind==DOC else "Arkusz1.xlsx")

func start(type: String,item := {}) -> void:
	file = item
	kind = type
	prompt = ""
	dirty = false
	notice = ""
	read_only = false
	blocks = [block()]
	grid = Grid.new()
	cursor = Vector2i.ZERO
	first = Vector2i.ZERO
	shift_y = 0
	history.clear()
	redo.clear()
	edit = false
	select_all = false
	follow = true
	if file:
		revision = file.get("revision",0)
		if kind==DOC:
			blocks = file.model.blocks.duplicate(true)
		else:
			grid.cells = file.model.cells.duplicate(true)
		check_access()
	queue_redraw()

func check_access() -> void:
	if not file:
		return
	var info := Files.locate(ui.host,file)
	if not Files.readable(info):
		pending.clear()
		start(kind)
		notice = "Utracono dostęp do pliku."
	elif read_only!=(not Files.writable(info)):
		read_only = not Files.writable(info)
		queue_redraw()

func can_close() -> bool:
	commit_cell()
	if not dirty:
		return true
	request("close")
	return false

func request(operation: String,item := {}) -> void:
	if prompt=="activation":
		if operation=="open":
			pending = {"op":operation,"item":item}
			queue_redraw()
		return
	if file and item and is_same(file,item) and revision==file.get("revision",0):
		return
	commit_cell()
	pending = {"op":operation,"item":item}
	if dirty:
		prompt = "confirm"
		notice = ""
	else:
		proceed()
	queue_redraw()

func proceed() -> void:
	prompt = ""
	if not pending:
		return
	var next := pending
	pending = {}
	match next.op:
		"open":
			if not Files.readable(Files.locate(ui.host,next.item)):
				notice = "Brak dostępu do pliku."
				return
			start(next.item.kind,next.item)
		"close":
			dirty = false
			shell.hide_app(id,true)
		"new": start("" if app=="ONLYOFFICE" else kind)

func save_as() -> void:
	commit_cell()
	destination = 0
	prompt = "name"
	replace_name = true
	filename = title_name().get_basename()
	notice = ""
	queue_redraw()

func save(copy := false) -> void:
	commit_cell()
	if not copy and (not file or read_only):
		save_as()
		return
	if file and not Files.readable(Files.locate(ui.host,file)):
		check_access()
		return
	var model := {"blocks":blocks.duplicate(true)} if kind==DOC else {"cells":grid.cells.duplicate(true)}
	var bytes := Writer.encode(model)
	if copy:
		var parent := Files.named(session.disk.root,["Dokumenty","Pulpit"][destination])
		var name_text := filename.strip_edges().trim_suffix("."+kind)
		if not name_text or not Files.valid_name(name_text+"."+kind):
			notice = "Podaj poprawną nazwę."
			return
		var item := {"name":name_text+"."+kind,"kind":kind,"model":model,"data":bytes,"revision":1}
		notice = Files.put(ui.host,parent,item) if parent else "Brak folderu docelowego."
		if notice:
			return
		file = item
	else:
		var info := Files.locate(ui.host,file)
		if not Files.writable(info) or file.get("revision",0)!=revision:
			save_as()
			notice = "Plik zmienił się lub jest chroniony. Zapisz kopię."
			return
		if info.media.has("gb") and Files.available_bytes(info.media)+Files.byte_size(file)<bytes.size():
			notice = "Brak miejsca na partycji."
			return
		file.model = model
		file.data = bytes
		file.revision = revision+1
	revision = file.revision
	read_only = false
	dirty = false
	notice = "Zapisano   •   "+file.name
	shell.files_changed()
	proceed()
	queue_redraw()

func text_content() -> String:
	if kind==BOOK:
		return grid.as_text()
	var result := PackedStringArray()
	for paragraph in blocks:
		result.append(("•  " if paragraph.bullet else "")+paragraph.text)
	return "\n".join(result)

func print_current() -> void:
	commit_cell()
	var content := text_content()
	if not content.strip_edges():
		notice = "Brak treści do wydrukowania."
		return
	var printer: Dictionary = shell.Printers.preferred(session.disk)
	if not printer:
		shell.show_queue("","Najpierw dodaj drukarkę.")
		return
	shell.printing.open(printer,title_name(),shell.Printers.document_pages(content),file)

func snapshot() -> Dictionary:
	return {"data":blocks.duplicate(true) if kind==DOC else grid.cells.duplicate(true),"cursor":cursor}

func remember() -> void:
	history.append(snapshot())
	if history.size()>50:
		history.pop_front()
	redo.clear()
	dirty = true
	grid.cache.clear()
	notice = ""

func restore(source: Array,target: Array) -> void:
	if read_only or not source:
		return
	target.append(snapshot())
	var saved: Dictionary = source.pop_back()
	cursor = saved.cursor
	if kind==DOC:
		blocks = saved.data
	else:
		grid.cells = saved.data
		grid.cache.clear()
	edit = false
	dirty = true
	select_all = false
	follow = true

func ref() -> String:
	return Grid.cell_id(cursor.x,cursor.y)

func cell() -> Dictionary:
	return grid.cells.get(ref(),blank_cell())

func commit_cell() -> void:
	if kind!=BOOK or not edit:
		return
	edit = false
	select_all = false
	if not read_only and buffer!=cell().text:
		remember()
		var item := cell()
		item.text = buffer
		grid.cells[ref()] = item

func format_item(i: int) -> void:
	if read_only:
		return
	commit_cell()
	if kind==BOOK and i in [5,6,7,8]:
		if cursor.y==0:
			notice = "Umieść kursor pod kolumną liczb."
			return
		var top := cursor.y-1
		while top>0 and grid.value(Grid.cell_id(cursor.x,top-1)).replace(",",".").is_valid_float():
			top -= 1
		buffer = "="+["SUMA","ŚREDNIA","MIN","MAX"][i-5]+"("+Grid.cell_id(cursor.x,top)+":"+Grid.cell_id(cursor.x,cursor.y-1)+")"
		edit = true
		commit_cell()
		return
	remember()
	if kind==BOOK:
		var item := cell()
		match i:
			0: item.bold = not item.bold
			1: item.fill = (item.fill+1)%4
			2,3,4: item.format = i-2
			9: item = blank_cell()
		grid.cells[ref()] = item
	else:
		var current: Dictionary = blocks[cursor.y]
		for paragraph in (blocks if select_all else [current]):
			match i:
				0: paragraph.bold = not paragraph.bold
				1: paragraph.italic = not paragraph.italic
				2: paragraph.underline = not paragraph.underline
				3,5: paragraph.pt = clampi(paragraph.pt+(1 if i==5 else -1),8,32)
				6: paragraph.color = (paragraph.color+1)%4
				7,8,9: paragraph.align = i-7
				10: paragraph.bullet = not paragraph.bullet
	follow = true

func insert_text(value: String) -> void:
	if read_only:
		return
	if kind==BOOK:
		if not edit or select_all:
			buffer = ""
		edit = true
		select_all = false
		buffer = (buffer+value.replace("\n"," ")).left(256)
		return
	if (0 if select_all else text_content().length())+value.length()>32000:
		notice = "Limit dokumentu wynosi 32 000 znaków."
		return
	remember()
	if select_all:
		blocks = [block()]
		cursor = Vector2i.ZERO
		select_all = false
	var current: Dictionary = blocks[cursor.y]
	var suffix: String = current.text.substr(cursor.x)
	var pieces := value.split("\n")
	current.text = current.text.left(cursor.x)+pieces[0]
	cursor.x = current.text.length()
	for i in range(1,pieces.size()):
		var paragraph := current.duplicate()
		paragraph.text = pieces[i]
		cursor.y += 1
		blocks.insert(cursor.y,paragraph)
		cursor.x = pieces[i].length()
	blocks[cursor.y].text += suffix
	follow = true

func erase_text(back: bool) -> void:
	if read_only:
		return
	if kind==BOOK:
		if edit and back and not select_all:
			buffer = buffer.left(-1)
		else:
			buffer = ""
			edit = true
			commit_cell()
		return
	if select_all:
		insert_text("")
		return
	var current: Dictionary = blocks[cursor.y]
	var at := cursor.x-int(back)
	if at>=0 and at<current.text.length():
		remember()
		current.text = current.text.erase(at,1)
		cursor.x = at
	elif (back and cursor.y>0) or (not back and cursor.y+1<blocks.size()):
		remember()
		cursor.y -= int(back)
		cursor.x = blocks[cursor.y].text.length()
		blocks[cursor.y].text += blocks[cursor.y+1].text
		blocks.remove_at(cursor.y+1)
	follow = true

func move_cursor(dx: int,dy: int) -> void:
	commit_cell()
	select_all = false
	cursor.y = clampi(cursor.y+dy,0,(Grid.ROWS if kind==BOOK else blocks.size())-1)
	cursor.x = clampi(cursor.x+dx,0,Grid.COLS.length()-1 if kind==BOOK else blocks[cursor.y].text.length())
	follow = true

func header(i: int) -> Rect2:
	return Rect2(16+i*99,57,93,35)

func tool(i: int) -> Rect2:
	var count := WORD_TOOLS.size() if kind==DOC else GRID_TOOLS.size()
	var span := (size.x-32)/count
	return Rect2(16+i*span,111,span-5,35)

func pick(i: int) -> Rect2:
	return Rect2(size.x/2-318+i*328,240,308,174)

func dialog() -> Rect2:
	return Rect2((size-Vector2(566,270))/2,Vector2(566,270))

func command(i: int) -> Rect2:
	return Rect2(dialog().position+Vector2(27+i*174,203),Vector2(165,43))

func license_button(i: int) -> Rect2:
	return Rect2(size.x/2-288+i*196,size.y/2+113,184,46)

func draw_activation() -> void:
	accent = BLUE if app=="Word" else GREEN
	var x := size.x/2-288
	var y := size.y/2
	box(Rect2(x-36,y-175,648,370),panel,12,rule,10)
	box(Rect2(x-36,y-175,648,8),accent,4)
	icon(app,Vector2(x+30,y-105),59)
	label(x+81,y-112,"Aktywacja programu "+app,26,ink,490,true)
	label(x+82,y-82,"Licencja na ten komputer   /   "+session.config.host,16,muted,487)
	label(x,y-31,"Wprowadź klucz produktu",18,ink,565,true)
	box(Rect2(x,y-14,576,54),paper,6,tint)
	label(x+16,y+21,entered_key+"▏" if entered_key else "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX",21,ink if entered_key else muted,544,true)
	if key_error:
		label(x,y+78,key_error,16,Color("ff988a" if dark else "b02e24"),576)
	else:
		label(x,y+78,"Na stronie "+Software.SITE+" wybierz „Kopiuj klucz produktu”.",16,muted,576)
	for i in 3:
		chip(license_button(i),["Znajdź klucz","Wklej klucz","Aktywuj"][i],i==2)
	_footer("Ctrl+V   Wklej klucz     •     Enter   Aktywuj     •     Delete   Wyczyść     •     Esc   Zamknij")

func license_action(i: int) -> void:
	key_error = ""
	match i:
		0: shell.visit_tools(app.to_lower())
		1:
			var value: String = shell.office_clipboard.strip_edges().to_upper()
			if value.replace("-","").replace(" ","").length()!=25:
				key_error = "W schowku tego komputera nie ma klucza produktu."
			else:
				entered_key = value.replace(" ","").replace("-","")
		2:
			if not Software.activate_product(session.config,app.to_lower(),entered_key):
				key_error = "Nieprawidłowy klucz. Sprawdź program i komputer."
			else:
				entered_key = ""
				Session.Media.log_event(session.disk,"Aktywowano "+app)
				start(DOC if app=="Word" else BOOK)
				proceed()
				if not notice:
					notice = "Produkt aktywowany   •   "+app
				changed()
	format_key()
	queue_redraw()

func format_key() -> void:
	var raw := entered_key.replace("-","")
	entered_key = ""
	for i in raw.length():
		if i>0 and i%5==0:
			entered_key += "-"
		entered_key += raw[i]

func activation_input(event: InputEventKey) -> void:
	var code := event.keycode
	if code in [KEY_ESCAPE,KEY_F4]:
		shell.hide_app(id,true)
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		license_action(2)
	elif event.ctrl_pressed and code==KEY_V:
		license_action(1)
	elif code==KEY_BACKSPACE or code==KEY_DELETE:
		key_error = ""
		entered_key = entered_key.left(-1) if code==KEY_BACKSPACE else ""
	elif not event.ctrl_pressed and event.unicode>0:
		var ch := String.chr(event.unicode).to_upper()
		if ch.length()==1 and ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" and entered_key.length()<29:
			key_error = ""
			entered_key += ch
			format_key()

func _draw() -> void:
	_chrome()
	if prompt=="activation":
		draw_activation()
		return
	if not kind:
		box(Rect2(1,47,size.x-2,70),ORANGE)
		label(35,91,"ONLYOFFICE",26,Color.WHITE,400,true)
		label(size.x/2-318,204,"Utwórz nowy plik",25,ink,490,true)
		for i in 2:
			var r := pick(i)
			box(r,panel,10,tint if choice==i else rule)
			icon("Word" if i==0 else "Excel",r.position+Vector2(51,50),53)
			label(r.position.x+29,r.position.y+116,["Dokument tekstowy","Arkusz kalkulacyjny"][i],21,ink,255,true)
			label(r.position.x+29,r.position.y+145,["DOCX","XLSX"][i],16,muted)
		chip(Rect2(size.x/2+128,166,190,46),"Otwórz   Ctrl+O")
		_footer("← →   Wybierz rodzaj pliku     •     Enter   Utwórz     •     Ctrl+O   Dokumenty")
		return
	var theme_color := ORANGE if app=="ONLYOFFICE" else (BLUE if kind==DOC else GREEN)
	accent = theme_color
	box(Rect2(1,47,size.x-2,55),theme_color)
	for i in 6:
		var r := header(i)
		var hot := r.has_point(ui.pointer.position-position)
		box(r,theme_color.lightened(0.24 if hot else 0.1),5)
		label(r.position.x,r.position.y+23,["Nowy","Otwórz","Zapisz","Zapisz jako","Drukuj","Cofnij"][i],15,Color.WHITE,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(622,81,("•   " if dirty or edit else "")+title_name(),18,Color.WHITE,size.x-646,true,HORIZONTAL_ALIGNMENT_RIGHT)
	box(Rect2(1,102,size.x-2,54),panel)
	var captions := WORD_TOOLS if kind==DOC else GRID_TOOLS
	var style: Dictionary = blocks[cursor.y] if kind==DOC else cell()
	var active: Array
	if kind==DOC:
		active = [style.bold,style.italic,style.underline,false,false,false,style.color!=0,style.align==0,style.align==1,style.align==2,style.bullet]
	else:
		active = [style.bold,style.fill!=0,style.format==0,style.format==1,style.format==2,false,false,false,false,false]
	for i in captions.size():
		var caption: String = captions[i]
		if kind==DOC and i==4:
			caption = str(style.pt)+" pt"
		chip(tool(i),caption,active[i],not read_only)
	var hint := ""
	if kind==DOC:
		draw_document()
		hint = "Akapit %d / %d    •    Znaków: %d    •    Ctrl+S   Zapisz    •    Ctrl+P   Drukuj" % [cursor.y+1,blocks.size(),text_content().length()]
	else:
		draw_sheet()
		hint = "Arkusz1    •    "+ref()+"    •    F2   Edytuj     Enter   Zatwierdź     Tab   Następna kolumna     •     =SUMA(A1:A5)"
	_footer(notice if notice else ("Tylko do odczytu   •   Zapisz kopię, aby edytować." if read_only else hint))
	if prompt:
		draw_prompt()

func draw_prompt() -> void:
	box(Rect2(1,46,size.x-2,size.y-47),Color("0b192580"))
	var r := dialog()
	var p := r.position
	box(r,paper,12,rule,10)
	if prompt=="confirm":
		label(p.x+28,p.y+59,"Zapisać zmiany?",24,ink,510,true)
		label(p.x+28,p.y+110,title_name(),19,muted,510)
		for i in 3:
			chip(command(i),["Anuluj","Nie zapisuj","Zapisz"][i],i==2)
	else:
		label(p.x+28,p.y+39,"Zapisz jako",22,ink,510,true)
		box(Rect2(p+Vector2(28,57),Vector2(510,46)),panel,5,tint)
		label(p.x+40,p.y+87,filename.right(37)+"▏",18,ink,401,true)
		label(p.x+445,p.y+86,"."+kind,18,muted,80)
		for i in 2:
			chip(Rect2(p+Vector2(28+i*258,115),Vector2(251,39)),["Dokumenty","Pulpit"][i],i==destination)
		chip(command(0),"Anuluj")
		chip(command(2),"Zapisz",true)
	if notice:
		label(p.x+28,p.y+184,notice,15,Color("d5573e"),510)

func draw_document() -> void:
	var area := Rect2(1,156,size.x-2,size.y-198)
	box(area,Color("374458") if dark else Color("dbe2eb"))
	var left := (size.x-780)/2
	lines.clear()
	var y := 58.0
	var caret_y := 0.0
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		var font: Font = ui.bold if b.bold else ThemeDB.fallback_font
		if b.italic:
			font = bold_italic if b.bold else italic_font
		var px := int(b.pt*1.5)
		var h := px*1.45
		var prefix := "•   " if b.bullet else ""
		var text: String = prefix+b.text
		var start_at := 0
		var width := 0.0
		var widths := [0.0]
		for k in text.length()+1:
			var advance := font.get_char_size(text.unicode_at(k),px).x if k<text.length() else 0.0
			# Wrap at a word boundary unless the word itself exceeds the page.
			var required := advance
			if k>start_at and k<text.length() and text[k-1]==" " and text[k]!=" ":
				var end_word := text.find(" ",k)
				if end_word<0:
					end_word = text.length()
				required = font.get_string_size(text.substr(k,end_word-k),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			if width+required>628 or k==text.length():
				var x: float = left+76+(628-width)*0.5*b.align
				var caret := cursor.y==i and cursor.x+prefix.length()>=start_at and (cursor.x+prefix.length()<k or k==text.length())
				if caret:
					caret_y = y
				lines.append({"row":i,"at":start_at-prefix.length(),"x":x,"y":y,"widths":widths,"height":h,"font":font,"px":px,"text":text.substr(start_at,k-start_at),"caret":caret})
				y += h
				start_at = k
				widths = [0.0]
				width = 0
			width += advance
			widths.append(width)
		y += 8
	if follow:
		shift_y = clampf(shift_y,maxf(0,caret_y-area.size.y+86),caret_y)
		follow = false
	shift_y = clampf(shift_y,0,maxf(0,y+58-area.size.y))
	var top := area.position.y+15-shift_y
	box(area.intersection(Rect2(left,top,780,maxf(1103,y+58))),Color.WHITE)
	for item in lines:
		var baseline: float = top+item.y+item.px
		if baseline-item.px<area.position.y or baseline+item.px*0.34>area.end.y:
			continue
		var b: Dictionary = blocks[item.row]
		var color := Color(Writer.COLORS[b.color])
		var width: float = item.widths[item.text.length()]
		if select_all:
			draw_rect(Rect2(item.x,baseline-item.px,maxf(4,width),item.px*1.25),Color("c4dcff"))
		draw_string(item.font,Vector2(item.x,baseline),item.text,HORIZONTAL_ALIGNMENT_LEFT,647,item.px,color)
		if b.underline:
			line(Vector2(item.x,baseline+3),Vector2(item.x+width,baseline+3),color,1)
		if item.caret and not read_only and not select_all and shell.current==id:
			var cx: float = item.x+item.widths[cursor.x-item.at]
			line(Vector2(cx,baseline-item.px),Vector2(cx,baseline+3),BLUE,2)

func cols() -> int:
	return maxi(1,int((size.x-56)/120))

func rows() -> int:
	return maxi(1,int((size.y-280)/31))

func cell_rect(c: int,r: int) -> Rect2:
	return Rect2(52+c*((size.x-54)/cols()),235+r*31,(size.x-54)/cols(),31)

func draw_sheet() -> void:
	var main := GREEN
	var gray := Color("465668")
	box(Rect2(1,156,size.x-2,size.y-198),Color.WHITE)
	box(Rect2(13,163,92,34),Color("edf3f3"),4)
	label(13,186,ref(),16,main,92,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(120,186,"ƒx",19,main,43,true)
	box(Rect2(161,162,size.x-178,35),Color.WHITE,4,Color("cfd6dd"))
	label(172,186,(buffer.right(80)+"▏") if edit else cell().text,17,gray,size.x-203)
	if follow:
		first.x = clampi(first.x,maxi(0,cursor.x-cols()+1),cursor.x)
		first.y = clampi(first.y,maxi(0,cursor.y-rows()+1),cursor.y)
		follow = false
	first.y = clampi(first.y,0,Grid.ROWS-rows())
	first.x = clampi(first.x,0,Grid.COLS.length()-cols())
	var selected_rect := Rect2()
	for y in range(-1,rows()):
		for x in range(-1,cols()):
			var r := cell_rect(x,y)
			if x<0:
				r.position.x = 2
				r.size.x = 50
			var c := x+first.x
			var row := y+first.y
			var head := x<0 or y<0
			var marked := (x==-1 and row==cursor.y) or (y==-1 and c==cursor.x)
			var key_name := Grid.cell_id(c,row) if not head else ""
			var item: Dictionary = grid.cells.get(key_name,blank_cell())
			var content := grid.display(key_name) if not head else (Grid.COLS[c] if x>=0 else (str(row+1) if y>=0 else ""))
			var bg := Color(Writer.FILLS[item.fill])
			if head:
				bg = Color("cde9da") if marked else Color("eef2f5")
			draw_rect(r,bg)
			draw_rect(r,Color("d1d9df"),false,1)
			if not head and c==cursor.x and row==cursor.y:
				selected_rect = r
				if edit:
					content = buffer+"▏"
			var numeric := not head and grid.value(key_name).replace(",",".").is_valid_float()
			var align := HORIZONTAL_ALIGNMENT_CENTER if head else (HORIZONTAL_ALIGNMENT_RIGHT if numeric else HORIZONTAL_ALIGNMENT_LEFT)
			label(r.position.x+7,r.position.y+21,content,15,main if head and marked else gray,r.size.x-14,head or item.bold,align)
	if selected_rect.has_area():
		draw_rect(selected_rect,main,false,2)
		draw_rect(Rect2(selected_rect.end-Vector2(4,4),Vector2(7,7)),main)

func action(i: int) -> void:
	notice = ""
	match i:
		0: request("new")
		1:
			commit_cell()
			var folder := Files.named(session.disk.root,"Dokumenty")
			if folder:
				shell.browse_folder(folder)
			else:
				shell.launch(shell.apps.find("Pliki"))
		2: save()
		3: save_as()
		4: print_current()
		5: restore(history,redo)
	queue_redraw()

func decide(i: int) -> void:
	if i==0:
		prompt = ""
		pending.clear()
		notice = ""
	elif prompt=="confirm":
		if i==1:
			proceed()
		else:
			save()
	elif i==2:
		save(true)
	queue_redraw()

func activate(p: Vector2) -> void:
	if prompt=="activation":
		for i in 3:
			if license_button(i).has_point(p):
				license_action(i)
				return
		return
	check_access()
	if prompt:
		for i in 3:
			if command(i).has_point(p):
				decide(i)
				return
		if prompt=="name":
			var local := p-dialog().position
			if local.y>=115 and local.y<=154:
				destination = int(local.x>283)
		queue_redraw()
		return
	if not kind:
		for i in 2:
			if pick(i).has_point(p):
				start(DOC if not i else BOOK)
		if Rect2(size.x/2+128,166,190,46).has_point(p):
			action(1)
		return
	for i in 6:
		if header(i).has_point(p):
			action(i)
			return
	for i in (WORD_TOOLS.size() if kind==DOC else GRID_TOOLS.size()):
		if tool(i).has_point(p):
			format_item(i)
			queue_redraw()
			return
	notice = ""
	select_all = false
	if kind==BOOK:
		if Rect2(161,162,size.x-178,35).has_point(p) and not read_only:
			if not edit:
				buffer = cell().text
			edit = true
		for y in rows():
			for x in cols():
				if cell_rect(x,y).has_point(p):
					commit_cell()
					cursor = first+Vector2i(x,y)
					queue_redraw()
					return
	elif p.y>=156 and p.y<size.y-42:
		var y := p.y-171+shift_y
		for item in lines:
			if y<item.y+item.height+5 or is_same(item,lines.back()):
				var col := 0
				while col<item.text.length() and p.x-item.x>(item.widths[col]+item.widths[col+1])*0.5:
					col += 1
				cursor = Vector2i(maxi(0,item.at+col),item.row)
				break
	queue_redraw()

func scroll(amount: int) -> void:
	if not prompt:
		follow = false
		if kind==BOOK:
			first.y += amount
		else:
			shift_y += amount*29
		queue_redraw()

func key(event: InputEventKey) -> void:
	check_access()
	queue_redraw()
	var code := event.keycode
	if prompt=="activation":
		activation_input(event)
		return
	if prompt:
		if code==KEY_ESCAPE:
			decide(0)
		elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			decide(2)
		elif prompt=="name":
			if code==KEY_TAB:
				destination = 1-destination
			elif code==KEY_BACKSPACE:
				filename = "" if replace_name else filename.left(-1)
				replace_name = false
			elif event.unicode>=32 and event.unicode!=127 and not event.ctrl_pressed:
				filename = (("" if replace_name else filename)+String.chr(event.unicode)).left(59)
				replace_name = false
		return
	notice = ""
	if event.ctrl_pressed and code==KEY_O:
		action(1)
		return
	if not kind:
		if code in [KEY_LEFT,KEY_RIGHT,KEY_TAB]:
			choice = 1-choice
		elif code in [KEY_ENTER,KEY_KP_ENTER]:
			start(DOC if choice==0 else BOOK)
		return
	if event.ctrl_pressed and not event.alt_pressed:
		match code:
			KEY_N: action(0)
			KEY_S: action(3 if event.shift_pressed else 2)
			KEY_P: action(4)
			KEY_Z:
				if edit:
					edit = false
				else:
					action(5)
			KEY_Y: restore(redo,history)
			KEY_A: select_all = true
			KEY_B: format_item(0)
			KEY_I,KEY_U:
				if kind==DOC:
					format_item(1 if code==KEY_I else 2)
			KEY_C,KEY_X:
				shell.office_clipboard = (buffer if edit else cell().text) if kind==BOOK else (text_content() if select_all else blocks[cursor.y].text)
				if code==KEY_X and not read_only:
					if kind==DOC and not select_all:
						remember()
						blocks[cursor.y].text = ""
						cursor.x = 0
					else:
						erase_text(false)
			KEY_V: insert_text(shell.office_clipboard)
		return
	match code:
		KEY_ESCAPE:
			select_all = false
			edit = false
		KEY_F2:
			if kind==BOOK and not read_only:
				buffer = cell().text
				edit = true
		KEY_HOME: move_cursor(-cursor.x,0)
		KEY_END: move_cursor(33000,0)
		KEY_LEFT,KEY_RIGHT: move_cursor(-1 if code==KEY_LEFT else 1,0)
		KEY_UP,KEY_DOWN: move_cursor(0,-1 if code==KEY_UP else 1)
		KEY_TAB:
			if kind==BOOK:
				move_cursor(-1 if event.shift_pressed else 1,0)
			else:
				insert_text("    ")
		KEY_BACKSPACE,KEY_DELETE: erase_text(code==KEY_BACKSPACE)
		KEY_ENTER,KEY_KP_ENTER:
			if kind==BOOK:
				move_cursor(0,-1 if event.shift_pressed else 1)
			else:
				insert_text("\n")
		_:
			if event.unicode>=32 and event.unicode!=127:
				insert_text(String.chr(event.unicode))
