extends "res://scripts/desktop_art.gd"
## Shared by the text editor and the PDF viewer. Nothing is spooled until confirmation.
const Printers := preload("res://scripts/printers.gd")
const Page := Printers.Page
const Files := Printers.Media.Files
var shell: Control
var printer := {}
var document := {}
var pages := []
var title := ""
var copies := 1
var color := true
var duplex := false
var preview := 0
var digits := ""
var warning := ""
var state := ""

func setup(manager: Control) -> void:
	shell = manager
	configure(shell.ui)
	size = shell.size
	hide()

func open(device: Dictionary,caption: String,source: Array,file: Dictionary) -> void:
	printer = device
	title = caption
	document = file
	pages = source
	copies = 1
	color = true
	duplex = false
	preview = 0
	digits = ""
	warning = ""
	palette()
	show()
	ui.update_focus()
	refresh()

func refresh() -> void:
	var unit := Printers.endpoint(ui.host,printer.ip)
	state = "Wstrzymana" if printer.paused else (unit.status() if unit else "Offline")
	queue_redraw()

func close() -> void:
	hide()
	document = {}
	pages = []
	printer = {}
	ui.update_focus()

func submit() -> void:
	var ip: String = printer.ip
	if document and not Files.readable(Files.locate(ui.host,document)):
		close()
		shell.permissions.alert("Utracono dostęp do dokumentu.")
		return
	warning = Printers.submit(shell.home.disk,printer,title,pages,copies,color,duplex)
	if warning:
		queue_redraw()
		return
	close()
	shell.show_queue(ip,"Dodano do kolejki   •   "+title)

func rect(i: int) -> Rect2:
	return [
		Rect2(594,170,44,43),Rect2(1022,170,44,43),
		Rect2(874,265,44,42),Rect2(1022,265,44,42),
		Rect2(594,360,229,44),Rect2(836,360,230,44),
		Rect2(594,454,229,44),Rect2(836,454,230,44),
		Rect2(750,562,143,47),Rect2(907,562,159,47),
		Rect2(240,561,44,42),Rect2(431,561,44,42)
	][i]

func _draw() -> void:
	if not pages:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a122197"))
	box(Rect2(172,68,932,584),paper,16,rule,10)
	box(Rect2(190,86,335,548),Color("27364a"),10)
	label(594,124,"Drukuj",29,ink,355,true)
	label(896,122,"A4    /    210 × 297 mm",15,muted,170,false,HORIZONTAL_ALIGNMENT_RIGHT)
	label(594,160,"Drukarka",16,muted)
	var many: bool = shell.home.disk.printers.size()>1
	chip(rect(0),"‹",false,many)
	chip(rect(1),"›",false,many)
	label(640,199,printer.name,19,ink,378,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(596,238,printer.ip+"     •     "+state,16,muted,470)
	line(Vector2(594,252),Vector2(1066,252),rule,1)
	label(594,293,"Liczba kopii",18,ink,225,true)
	chip(rect(2),"−",false,copies>1)
	label(918,294,str(copies),21,ink,104,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(rect(3),"+",false,copies<99)
	var capable := Printers.supports_color(printer)
	var full_color := capable and color
	label(594,347,"Tryb koloru" if capable else "Tryb koloru    /    Drukarka monochromatyczna",16,muted,480)
	chip(rect(4),"Kolor",full_color,capable)
	chip(rect(5),"Czarno-biały",not full_color)
	label(594,441,"Zadruk arkusza",16,muted)
	chip(rect(6),"Jednostronnie",not duplex)
	chip(rect(7),"Dwustronnie",duplex)
	var total := Printers.sheets_per_copy(pages.size(),duplex)*copies
	label(594,537,"Stron: %d      •      Arkuszy A4: %d" % [copies*pages.size(),total],18,ink,472,true)
	label(594,592,"Esc   Wróć",16,muted,142)
	chip(rect(8),"Anuluj")
	chip(rect(9),"Drukuj   ↵",true)
	if warning:
		label(594,634,warning,15,Color("d85a42"),472,true)
	label(208,126,title,18,Color.WHITE,299,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(rect(10),"‹",false,preview>0)
	chip(rect(11),"›",false,preview+1<pages.size())
	label(285,589,"%d / %d" % [preview+1,pages.size()],17,Color.WHITE,145,true,HORIZONTAL_ALIGNMENT_CENTER)
	draw_rect(Rect2(222,156,272,385),Color.WHITE)
	var page: Dictionary = pages[preview].duplicate()
	page.channels = Page.print_color(page.get("channels","K"),full_color)
	draw_set_transform(Vector2(241,176),0,Vector2.ONE*(272.0/1750))
	var row := 0
	for body in page.text.split("\n"):
		draw_string(ThemeDB.fallback_font,Vector2(0,38+row*54),body,HORIZONTAL_ALIGNMENT_LEFT,1500,Page.FONT_SIZE,Page.ink_for(page))
		row += 1
	Page.swatches(self,page)
	draw_set_transform(Vector2.ZERO)

func press(p: Vector2) -> void:
	for i in 12:
		if rect(i).has_point(p):
			action(i)
			return

func action(i: int) -> void:
	digits = ""
	warning = ""
	var step := 1 if i%2 else -1
	match i:
		0,1:
			var list := Printers.installed(shell.home.disk)
			printer = list[posmod(list.find(printer)+step,list.size())]
			refresh()
		2,3: copies = clampi(copies+step,1,99)
		4,5:
			if Printers.supports_color(printer):
				color = i==4
		6,7: duplex = i==7
		8: close()
		9: submit()
		10,11: preview = clampi(preview+step,0,pages.size()-1)
	queue_redraw()

func key(event: InputEventKey) -> void:
	match event.keycode:
		KEY_ESCAPE: close()
		KEY_ENTER,KEY_KP_ENTER:
			if not event.echo: submit()
		KEY_LEFT: action(0)
		KEY_RIGHT: action(1)
		KEY_MINUS,KEY_KP_SUBTRACT,KEY_DOWN: action(2)
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD,KEY_UP: action(3)
		KEY_C: action(5 if color else 4)
		KEY_D: action(6 if duplex else 7)
		KEY_BACKSPACE:
			digits = ""
			copies = 1
			queue_redraw()
		_:
			if event.unicode>=48 and event.unicode<=57:
				if digits.length()==2:
					digits = ""
				digits += String.chr(event.unicode)
				copies = clampi(digits.to_int(),1,99)
				queue_redraw()
