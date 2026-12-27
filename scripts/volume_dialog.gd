extends "res://scripts/desktop_art.gd"
const Tools := preload("res://scripts/msc.gd")
var source := {}
var amount := ""
var title := ""
var fs := ""
var field := 0
var replace := true
var limit := 0
var message := ""

func setup(view: SubViewport) -> void:
	configure(view)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func open(data: Dictionary) -> void:
	source = data
	limit = Tools.max_volume(ui.host,source)
	amount = str(mini(64,limit) if source.volume else limit)
	title = "Dane P%d" % (source.medium.get("volumes",[]).size()+2)
	fs = "ext4" if unix else "NTFS"
	field = 0
	replace = true
	message = ""
	palette()
	show()
	queue_redraw()

func origin() -> Vector2:
	return (size-Vector2(570,422))/2

func input_rect(i: int) -> Rect2:
	return Rect2(origin()+Vector2(225,113+i*55),Vector2(310,44))

func action(create: bool) -> Rect2:
	return Rect2(origin()+Vector2(366 if create else 186,354),Vector2(170,44))

func _draw() -> void:
	box(Rect2(1,47,size.x-2,size.y-48),Color("06162e99"),9)
	var p := origin()
	box(Rect2(p,Vector2(570,422)),paper,13,rule,12)
	icon("ISO",p+Vector2(48,43),39)
	label(p.x+82,p.y+49,"Nowa partycja",24,ink,420,true)
	var base: String = ui.host.target_label(source.slot)
	var desc := "Zmniejsz wolumin" if source.volume else "Nieprzydzielone miejsce"
	label(p.x+32,p.y+89,base+"   /   "+desc+"   •   do %d GB" % limit,17,muted,506)
	for i in 3:
		var r := input_rect(i)
		label(p.x+32,r.position.y+29,["Rozmiar w GB","Etykieta","System plików"][i],17,ink,184)
		if i==2:
			chip(r,fs+"    ›",i==field)
		else:
			box(r,panel,6,tint if field==i else rule)
			label(r.position.x+13,r.position.y+29,(title if i else amount)+("▏" if field==i else ""),18,ink,283)
	var after := maxi(0,limit-amount.to_int())
	var info := "Pozostanie %d GB nieprzydzielonego miejsca." % after
	if source.volume:
		var before := Tools.volume_size(ui.host,source.slot,source.volume) if source.slot in Tools.Media.disks(ui.host) else 0
		info = "Obecna partycja   •   %d GB → %d GB" % [before,maxi(0,before-amount.to_int())]
	label(p.x+32,p.y+302,info,17,ink,507,true)
	label(p.x+32,p.y+329,message if message else "Tab zmienia pole. Enter tworzy partycję. F2 anuluje.",16,tint if message else muted,510)
	chip(action(false),"Anuluj")
	chip(action(true),"Utwórz",true)

func _toggle() -> void:
	fs = ("ext4" if unix else "NTFS") if fs=="exFAT" else "exFAT"

func press(p: Vector2) -> void:
	if action(false).has_point(p):
		hide()
	elif action(true).has_point(p):
		submit()
	for i in 3:
		if input_rect(i).has_point(p):
			field = i
			replace = true
			if i==2:
				_toggle()
	queue_redraw()

func key(event: InputEventKey) -> void:
	var code := event.keycode
	message = ""
	if code==KEY_F2:
		hide()
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		submit()
	elif code in [KEY_TAB,KEY_UP,KEY_DOWN]:
		field = posmod(field+(-1 if event.shift_pressed or code==KEY_UP else 1),3)
		replace = true
	elif field==2:
		if code in [KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
			_toggle()
	elif code==KEY_BACKSPACE or (event.unicode>=32 and event.unicode!=127):
		var value := "" if replace else (title if field else amount)
		var c := String.chr(event.unicode) if code!=KEY_BACKSPACE else ""
		if field==0 and c!="" and c not in "0123456789":
			return
		value = value.left(-1) if code==KEY_BACKSPACE else value+c
		replace = false
		if field==0:
			amount = value.left(6)
		else:
			title = value.left(24)
	queue_redraw()

func submit() -> void:
	var gb := amount.to_int()
	if gb<1 or gb>limit:
		message = "Dozwolony rozmiar od 1 do %d GB." % limit
	elif not Tools.Media.Files.valid_name(title.strip_edges()):
		message = "Podaj poprawną etykietę."
	else:
		ui.authorize("Nowa partycja   /   %d GB   /   " % gb+fs,_create.bind(gb,title.strip_edges(),fs))
	queue_redraw()

func _create(gb: int,volume_name: String,format_name: String) -> void:
	message = Tools.split_volume(ui.host,source,gb,volume_name,format_name)
	if message:
		queue_redraw()
		return
	hide()
	var w = get_parent()
	w.notice = "Utworzono partycję   •   "+volume_name+"   •   %d GB   •   " % gb+format_name
	w.selected_id = source.slot+"   /   P%d" % (source.medium.volumes.size()+1)
	w.shell.files_changed()
	w.refresh_list()
