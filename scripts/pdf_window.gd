extends "res://scripts/desktop_window.gd"
const Pdf := preload("res://scripts/scan_pdf.gd")
const Page := preload("res://scripts/print_page.gd")
const Files := Session.Files
var document := {}
var pages := []
var page_index := 0
var page := {}
var zoom := 100
var offset := 0.0
var notice := ""

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	size = Vector2(940,600)
	position = (shell.work.get_center()-size/2).round()

func open_file(item: Dictionary) -> void:
	document = item
	notice = ""
	offset = 0
	zoom = 100
	check_access()
	pages = Pdf.read_pages(document)
	page_index = 0
	page = pages[0] if pages else {}
	if document and not page:
		notice = "Nieobsługiwany lub uszkodzony dokument PDF."
	queue_redraw()

func check_access() -> void:
	if document and not Files.readable(Files.locate(ui.host,document)):
		document = {}
		pages = []
		page = {}
		notice = "Utracono dostęp do pliku."
		queue_redraw()

func tool(i: int) -> Rect2:
	return [Rect2(18,55,129,38),Rect2(size.x-401,55,43,38),Rect2(size.x-278,55,43,38),
		Rect2(size.x-224,55,94,38),Rect2(size.x-120,55,103,38),Rect2(size.x-571,55,36,38),Rect2(size.x-449,55,36,38)][i]

func canvas() -> Rect2:
	return Rect2(1,102,size.x-2,size.y-145)

func width_for_zoom() -> float:
	return minf(size.x-54,595.0*zoom/100.0)

func bottom() -> float:
	return maxf(0,width_for_zoom()*842/595+32-canvas().size.y)

func _draw() -> void:
	_chrome()
	chip(tool(0),"Dokumenty")
	label(164,81,document.get("name",""),18,ink,size.x-742,true)
	chip(tool(5),"‹",false,page_index>0)
	label(size.x-535,81,"%d / %d" % [page_index+1,pages.size()] if pages else "—",15,ink,86,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(tool(6),"›",false,page_index+1<pages.size())
	chip(tool(1),"−",false,page and zoom>50)
	label(size.x-355,81,"%d%%" % zoom,17,ink,75,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(tool(2),"+",false,page and zoom<150 and width_for_zoom()<size.x-54)
	chip(tool(3),"Dopasuj",false,not page.is_empty())
	chip(tool(4),"Drukuj",true,not page.is_empty())
	var view := canvas()
	box(view,Color("344054") if dark else Color("cbd4df"))
	if not page:
		icon("Czytnik PDF",view.get_center()-Vector2(0,43),68)
		label(0,view.get_center().y+28,notice if notice else "Otwórz skan PDF w folderze Dokumenty.",20,ink,size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
		_footer("Ctrl+O   Dokumenty     •     Otwórz plik PDF z dysku, pulpitu lub udziału sieciowego.")
		return
	offset = clampf(offset,0,bottom())
	var w := width_for_zoom()
	var h := w*842/595
	var x := (size.x-w)/2
	var y := view.position.y+16-offset
	draw_rect(view.intersection(Rect2(x+4,y+4,w,h)),Color("00000028"))
	draw_rect(view.intersection(Rect2(x,y,w,h)),Color.WHITE)
	var k := w/1750
	var row := 0
	for line_text in page.text.split("\n"):
		var baseline := y+(166+row*54)*k
		if baseline-40*k>=view.position.y and baseline+10*k<view.end.y:
			draw_set_transform(Vector2(x+125*k,baseline),0,Vector2.ONE*k)
			draw_string(ThemeDB.fallback_font,Vector2.ZERO,line_text,HORIZONTAL_ALIGNMENT_LEFT,1500,Page.FONT_SIZE,Page.ink_for(page))
		row += 1
	if y+2288*k>=view.position.y and y+2336*k<view.end.y:
		draw_set_transform(Vector2(x+125*k,y+128*k),0,Vector2.ONE*k)
		Page.swatches(self,page)
	draw_set_transform(Vector2.ZERO)
	if bottom()>0:
		var thumb := view.size.y*view.size.y/(h+32)
		box(Rect2(size.x-13,view.position.y+offset/bottom()*(view.size.y-thumb),7,thumb),muted,3)
	_footer("← →   Strony     •     A4     •     %d B      |      Kółko   Przewiń      + / −   Powiększenie      Ctrl+P   Drukuj" % Files.byte_size(document))

func activate(p: Vector2) -> void:
	for i in 7:
		if tool(i).has_point(p):
			action(i)
			return

func action(i: int) -> void:
	if i==0:
		var docs := Files.named(session.disk.root,"Dokumenty")
		if docs:
			shell.browse_folder(docs)
		else:
			shell.launch(shell.apps.find("Pliki"))
		return
	check_access()
	if not page:
		return
	match i:
		1,2:
			var before := width_for_zoom()
			zoom = clampi(zoom+(-10 if i==1 else 10),50,mini(150,floori((size.x-54)/5.95)))
			offset *= width_for_zoom()/before
		3:
			zoom = floori((canvas().size.y-32)/8.42)
			offset = 0
		4: shell.print_document(document,pages)
		5,6:
			page_index = clampi(page_index+(-1 if i==5 else 1),0,pages.size()-1)
			page = pages[page_index]
			offset = 0
	queue_redraw()

func scroll(amount: int) -> void:
	offset = clampf(offset+amount*24,0,bottom())
	queue_redraw()

func key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_O:
			if event.ctrl_pressed: action(0)
		KEY_P:
			if event.ctrl_pressed and not event.echo: action(4)
		KEY_MINUS,KEY_KP_SUBTRACT: action(1)
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: action(2)
		KEY_HOME: scroll(-1000)
		KEY_END: scroll(1000)
		KEY_UP: scroll(-2)
		KEY_DOWN: scroll(2)
		KEY_LEFT,KEY_PAGEUP: action(5)
		KEY_RIGHT,KEY_PAGEDOWN: action(6)
