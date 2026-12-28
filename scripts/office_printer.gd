extends StaticBody3D
## C14 and RJ45 are handled by FieldWork just like a PC's rear ports.
const Power := preload("res://scripts/device_power.gd")
const Page := preload("res://scripts/print_page.gd")
const Printers := preload("res://scripts/printers.gd")
const Model := preload("res://scripts/printer_model.gd")
var ip := ""
var device_type := ""
var large := false
var display: Label3D
var link: MeshInstance3D
var exit_slot: Vector3
var output := []
var feeding := {}
var moving: Node3D
var top: Node3D
var reader: Control
var progress := 0.0
const Kit := preload("res://scripts/installation_kit.gd")
const Files := Printers.Media.Files
var paper := 0
var levels := {"K":0}
const CAPACITY := 50
var originals := []
var selected := 0
var original: Dictionary:
	get: return originals[selected] if originals else {}
var back_pending := false
var printing_back := false
var input_sheet: Node3D
var panel: Control
var scan := {}
var result := ""

func cartridge(channel := "K") -> String:
	return "toner820_"+channel.to_lower() if large else "toner410"

func toner_percent(channel := "K") -> int:
	return ceili(100.0*levels[channel]/Kit.YIELD_PAGES[cartridge(channel)])

func stocks() -> String:
	var info := PackedStringArray()
	for channel in levels:
		info.append("%s %d%%" % [channel,toner_percent(channel)])
	return "   ".join(info)

func supply_error(channels := "K") -> String:
	if not paper:
		return "Brak papieru"
	if output.size()>=100:
		return "Pełna taca"
	return toner_error(channels)

func toner_error(channels: String) -> String:
	for code in (channels if large and channels!="GRAY" else "K"):
		if levels.get(code,0)<=0:
			return "Brak toneru "+code if large else "Brak toneru"
	return ""

func load_item(item: String) -> String:
	if item=="paper_a4":
		if paper+Kit.PAPER_PACK>(250 if large else 100):
			return "Za mało miejsca na paczkę A4"
		paper += Kit.PAPER_PACK
	else:
		var code := item.right(1).to_upper() if large else "K"
		if not levels.has(code) or item!=cartridge(code):
			return "Wymagany wkład Vela 820 (C, M, Y lub K)" if large else "Wymagany toner Vela 410"
		if levels[code]>0:
			return "Najpierw zużyj obecny toner "+code
		levels[code] = Kit.YIELD_PAGES[item]
	refresh_display()
	return ""

static func place(parent: Node3D, at: Vector3, copier: bool) -> Node3D:
	var unit := new()
	unit.large = copier
	unit.position = at
	parent.add_child(unit)
	return unit

func _ready() -> void:
	if large:
		levels = {"C":0,"M":0,"Y":0,"K":0}
	ip = "192.168.10.16" if large else "192.168.10.15"
	device_type = Printers.OFFICE[ip]
	name = device_type
	add_to_group("office_printers")
	set_meta("electrical",true)
	Model.build(self)
	refresh_display()
	set_process(false)

func connected() -> bool:
	return Power.live(self) and not get_meta("links",{}).is_empty()

func status() -> String:
	if not Power.live(self):
		return "Brak zasilania"
	if scan:
		return "Ksero" if scan.copying else "Skanowanie"
	if feeding:
		if back_pending:
			var error := toner_error(feeding.reverse_side.channels)
			if error:
				return error
		return "Drukowanie"
	if not connected():
		return "Brak LAN"
	var error := supply_error()
	return error if error else "Gotowa"

func refresh_display() -> void:
	display.text = status()+"\n"+ip if Power.live(self) else ""
	link.material_override.albedo_color = Power.GREEN if connected() else Power.OFF

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var held: String = g.held_device if g else ""
	if held=="paper_a4" or held in Kit.YIELD_PAGES:
		return "[E] Włóż   •   "+Kit.ITEMS[held]+"   /   "+device_type
	if held=="printed_a4":
		return "[E] Włóż oryginał do skanera" if large else "[E] Odłóż wydruk na tacę"
	var action := "[E] Czytaj (%d)" % output.size() if output else "[E] Złącza"
	var extra := "   [F] Skan / ksero" if large else ""
	return "%s   •   %s   •   A4 %d   •   %s   %s%s   [T] Porty" % [device_type,status(),paper,stocks(),action,extra]

func interact(user: Node) -> void:
	var game: Node = user.field.game
	var held: String = game.held_device
	if held=="paper_a4" or held in Kit.YIELD_PAGES or held=="printed_a4":
		var error := insert_original(game.held_media) if held=="printed_a4" else load_item(held)
		if error:
			game._message(error)
			return
		game.held_device = ""
		game._update_held()
		game._message("Oryginał w podajniku   •   [F] Skan / ksero" if held=="printed_a4" and large else "%s   •   A4 %d   •   %s" % [device_type,paper,stocks()])
		return
	if held:
		game._message("Odłóż trzymany przedmiot [Q]")
	elif not output:
		user.field.open(self)
	elif not reader:
		var overlay := CanvasLayer.new()
		overlay.layer = 18
		add_child(overlay)
		reader = Page.new()
		overlay.add_child(reader)
		reader.begin(self,user)

func secondary_action() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if not large or not game or reader or panel or game.player.input_locked:
		return
	if game.held_device:
		game._message("Najpierw włóż oryginał [E] lub odłóż przedmiot [Q]")
		return
	var overlay := CanvasLayer.new()
	overlay.layer = 18
	add_child(overlay)
	panel = preload("res://scripts/copier_panel.gd").new()
	overlay.add_child(panel)
	panel.begin(self,game)

func available(channels := "K") -> bool:
	return not scan and not feeding and connected() and supply_error(channels)==""

func feed(page: Dictionary) -> void:
	if available(page.get("channels","K")):
		_print(page)

func _print(page: Dictionary) -> void:
	paper -= 1
	_consume(page)
	back_pending = false
	printing_back = false
	feeding = page
	progress = 0.0
	moving = Page.paper(page)
	add_child(moving)
	moving.position = exit_slot-Vector3.BACK*0.149
	refresh_display()
	set_process(true)

func _consume(page: Dictionary) -> void:
	page.channels = Page.print_color(page.get("channels","K"),large)
	for code in ("K" if page.channels=="GRAY" else page.channels):
		levels[code] -= 1

func _process(delta: float) -> void:
	if not Power.live(self):
		return
	if scan:
		_scan_step(delta)
		return
	if not feeding:
		return
	# The reverse pass uses the same sheet even when the input tray is empty.
	if back_pending:
		if toner_error(feeding.reverse_side.channels):
			return
		_consume(feeding.reverse_side)
		back_pending = false
		printing_back = true
		refresh_display()
	progress = minf(1.0,progress+delta/(1.05 if large else 1.45))
	moving.position.z = exit_slot.z-0.149+0.300*progress
	if progress<1:
		return
	if feeding.has("reverse_side") and not printing_back:
		back_pending = true
		progress = 0
		moving.position.z = exit_slot.z-0.149
		refresh_display()
		return
	output.append(feeding)
	if result=="Kopiowanie na papier A4":
		result = "Kopia na tacy"
	feeding = {}
	if top:
		top.queue_free()
	top = moving
	moving = null
	_settle()
	refresh_display()
	if reader:
		reader.queue_redraw()
	set_process(false)

func _settle() -> void:
	var thickness := output.size()*0.00009
	$Stack.visible = output.size()>1
	$Stack.scale.y = maxf(0.1,thickness*1000)
	$Stack.position = exit_slot+Vector3(0,-0.012+thickness*0.5,0.151)
	if top:
		top.position = exit_slot+Vector3(0,-0.011+thickness,0.151)

func remove_sheet(index: int) -> void:
	var last := index==output.size()-1
	output.remove_at(index)
	if last:
		top.queue_free()
		top = null
		if output:
			top = Page.paper(output.back())
			add_child(top)
	_settle()
	refresh_display()

func take_sheet(index: int,game: Node) -> bool:
	if game.held_device or index<0 or index>=output.size():
		return false
	game.held_device = "printed_a4"
	game.held_media = output[index]
	remove_sheet(index)
	game._update_held()
	return true

func insert_original(page: Dictionary) -> String:
	if not page.has("text"):
		return "Brak dokumentu"
	if not large:
		if feeding or output.size()>=100:
			return "Taca zajęta"
		if top:
			top.queue_free()
		output.append(page)
		top = Page.paper(page)
		add_child(top)
		_settle()
		refresh_display()
		return ""
	if scan:
		return "Trwa odczyt dokumentu"
	if originals.size()>=CAPACITY:
		return "Podajnik jest pełny (50 arkuszy)"
	originals.append(page)
	_show_original()
	result = ""
	return ""

func _show_original() -> void:
	if input_sheet:
		input_sheet.queue_free()
		input_sheet = null
	if originals:
		input_sheet = Page.paper(originals.back())
		add_child(input_sheet)
		input_sheet.rotation.y = PI/2
		input_sheet.position = Vector3(0.098,1.166+originals.size()*0.00009,-0.020)

func collect_original(game: Node) -> bool:
	if scan or not original or game.held_device:
		return false
	game.held_device = "printed_a4"
	game.held_media = original
	originals.remove_at(selected)
	selected = clampi(selected,0,maxi(0,originals.size()-1))
	_show_original()
	result = ""
	game._update_held()
	return true

func from_tray(all_sheets := false) -> String:
	if not output:
		return "Taca jest pusta"
	if all_sheets and originals.size()+output.size()>CAPACITY:
		return "Za dużo arkuszy. Dodaj je pojedynczo."
	# The oldest output is page one of the first copy.
	for i in (output.size() if all_sheets else 1):
		var error := insert_original(output.front())
		if error:
			return error
		remove_sheet(0)
	return ""

func scan_pages() -> Array:
	var pages := []
	for sheet in originals:
		pages.append(sheet)
		if sheet.has("reverse_side"):
			pages.append(sheet.reverse_side)
	return pages

func can_scan_to(pc: Node) -> bool:
	return is_instance_valid(pc) and pc.startup.get("mode")=="system" and pc.desktop and pc.desktop.shell and Printers.find(pc.startup.disk,ip) and Printers.endpoint(pc,ip)==self

func destinations() -> Array:
	var hosts := []
	if large and connected():
		for pc in get_tree().get_nodes_in_group("system_hosts"):
			if can_scan_to(pc):
				hosts.append(pc)
	return hosts

func start_scan(pc: Node = null) -> String:
	if not large:
		return "Brak skanera"
	if not Power.live(self):
		return "Brak zasilania"
	if scan or feeding:
		return "Urządzenie zajęte"
	if not original:
		return "Włóż oryginał do podajnika"
	if pc==null:
		var reason := supply_error(original.get("channels","K"))
		if reason:
			return reason
	elif not can_scan_to(pc):
		return "Sprawdź połączenie, instalację i logowanie na komputerze"
	scan = {"copying":pc==null,"pc":pc,"session":pc.desktop.shell.get_instance_id() if pc else 0,"elapsed":0.0,
		"pages":scan_pages() if pc else [original],"index":0}
	result = ""
	$ScanBar.show()
	$ScanBar.position.x = -0.048
	refresh_display()
	set_process(true)
	return ""

func _scan_step(delta: float) -> void:
	scan.elapsed += delta
	while scan.elapsed>=2.0 and scan.index+1<scan.pages.size():
		scan.index += 1
		scan.elapsed -= 2.0
	$ScanBar.position.x = lerpf(-0.048,0.245,minf(1,scan.elapsed/2.0))
	if scan.elapsed<2.0:
		return
	$ScanBar.hide()
	var job := scan
	scan = {}
	set_process(false)
	if job.copying:
		var copy := original.duplicate(true)
		copy.erase("reverse_side")
		copy.title = "Kopia • "+original.title
		_print(copy)
		result = "Kopiowanie na papier A4"
	else:
		result = _save_scan(job)
	refresh_display()

func _save_scan(job: Dictionary) -> String:
	if not is_instance_valid(job.pc) or not can_scan_to(job.pc) or job.pc.desktop.shell.get_instance_id()!=job.session:
		return "Przerwano skan. Sprawdź połączenie i sesję."
	var pc: Node = job.pc
	var folder := Files.named(pc.startup.disk.root,"Dokumenty")
	if not folder or folder.kind!="folder":
		return "Brak folderu Dokumenty"
	var file := preload("res://scripts/scan_pdf.gd").create_pages(Files.unique(folder,"Skan.pdf"),job.pages)
	var error := Files.put(pc,folder,file)
	if error:
		return error
	pc.desktop.shell.files_changed()
	Printers.Media.log_event(pc.startup.disk,"Skaner • "+device_type+" • "+file.name)
	return "Zapisano w Dokumenty / "+file.name

func test_color(code: String) -> String:
	if not large or code not in levels:
		return "Nieobsługiwany kolor"
	if not Power.live(self):
		return "Brak zasilania"
	if scan or feeding:
		return "Urządzenie zajęte"
	var error := supply_error(code)
	if error:
		return error
	var caption := "Próbka toneru "+code
	result = ""
	_print({"title":caption,"number":1,"pages":1,"channels":code,
		"text":device_type+"    /    "+caption+"\n\n"+(code+"   1234567890   ABCDEFGHIJKLMNOPQRSTUVWXYZ\n").repeat(12)})
	return ""
