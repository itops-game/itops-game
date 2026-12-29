extends "res://scripts/file_window.gd"
## Shares file actions, dialogs and clipboard with Explorer. Only the modal
## dialog draws above windows. Backdrop draws the actual grid below them.
var grid := {}
var pressed_file := {}
var origin := Vector2.ZERO
var dragging := false
var next_cell := -1

func attach(manager: Control) -> void:
	shell = manager
	session = shell.home
	configure(shell.ui)
	size = shell.size
	directory = Files.desktop_folder(session.disk)
	rebuild()

func rows() -> int:
	return 7 if session.config.small_icons else 6

func spacing() -> Vector2:
	return Vector2(124,88) if session.config.small_icons else Vector2(144,104)

func columns() -> int:
	return int((shell.work.size.x-12)/spacing().x)

func tile(cell: int) -> Rect2:
	var span := spacing()
	var start: Vector2 = shell.work.position+Vector2(12,12)
	return Rect2(start+span*Vector2(floori(float(cell)/rows()),cell%rows()),span-Vector2(6,10))

func bin_cell() -> int:
	return (columns()-1)*rows()

func cell_at(p: Vector2) -> int:
	var xy: Vector2 = ((p-tile(0).position)/spacing()).floor()
	if xy.x<0 or xy.y<0 or xy.x>=columns() or xy.y>=rows():
		return -1
	return int(xy.x)*rows()+int(xy.y)

func _sync_directory() -> void:
	# The desktop cannot navigate away from its own folder.
	if selected and _index(directory.items)<0:
		selected = {}
		prompt = ""

func rebuild() -> void:
	grid.clear()
	if selected and _index(directory.items)<0:
		selected = {}
	if not session.config.show_files or not Files.readable(Files.locate(ui.host,directory)):
		selected = {}
		return
	var pending := []
	var capacity_cells := columns()*rows()
	for file in directory.items:
		var cell: int = file.get("cell",-1)
		if cell>=shell.shortcuts.size() and cell<capacity_cells and cell!=bin_cell() and not grid.has(cell):
			grid[cell] = file
		else:
			pending.append(file)
	var first: int = shell.shortcuts.size()
	for file in pending:
		while grid.has(first) or first==bin_cell():
			first += 1
		if first>=capacity_cells:
			break
		grid[first] = file
		file.cell = first

func place_selected() -> void:
	if selected and next_cell>=shell.shortcuts.size() and next_cell!=bin_cell() and not grid.has(next_cell):
		selected.cell = next_cell
	next_cell = -1
	rebuild()
	shell.desktop.queue_redraw()

func tool(i: int) -> void:
	if not Files.readable(Files.locate(ui.host,directory)):
		shell.permissions.alert("Brak dostępu do folderu Pulpit.")
		return
	super.tool(i)
	if i==4 and notice!="" and not notice.begins_with("Wklejono"):
		shell.permissions.alert(notice)
	if i==4 and notice.begins_with("Wklejono"):
		place_selected()
	if i in [0,1,4] and not session.config.show_files:
		session.config.show_files = true
		rebuild()
	queue_redraw()
	shell.desktop.queue_redraw()

func commit() -> void:
	var creating := prompt in ["Nowy folder","Nowy TXT"]
	super.commit()
	if not prompt and notice!="":
		shell.permissions.alert(notice)
	if not prompt and creating:
		place_selected()
	queue_redraw()
	shell.desktop.queue_redraw()

func open_item() -> void:
	if selected and not Files.readable(Files.locate(ui.host,selected)):
		shell.permissions.alert("Brak dostępu do tego elementu.")
		return
	if selected.get("kind")=="folder":
		shell.browse_folder(selected)
	else:
		super.open_item()

func press_file(cell: int,p: Vector2) -> void:
	pressed_file = grid[cell]
	origin = p
	dragging = false
	shell.desktop.queue_redraw()

func move_file(p: Vector2) -> void:
	if pressed_file and origin.distance_to(p)>7:
		dragging = true
		selected = pressed_file
		queue_redraw()
		shell.desktop.queue_redraw()

func release_file(p: Vector2) -> void:
	if not pressed_file:
		return
	var file := pressed_file
	pressed_file = {}
	var cell := cell_at(p)
	if dragging:
		if cell==bin_cell():
			tool(6)
		elif cell>=shell.shortcuts.size() and is_same(grid.get(file.get("cell",-1)),file):
			if grid.has(cell):
				grid[cell].cell = file.cell
			file.cell = cell
		dragging = false
		last_hit = 0
		rebuild()
	else:
		var now := Time.get_ticks_msec()
		var twice: bool = is_same(selected,file) and last_hit>0 and now-last_hit<session.config.double_ms
		selected = file
		last_hit = now
		if twice or session.config.single_click:
			open_item()
	queue_redraw()
	shell.desktop.queue_redraw()

func _draw() -> void:
	if prompt:
		_dialog()
	elif dragging:
		var p: Vector2 = ui.pointer.position
		var cell := cell_at(p)
		if cell>=shell.shortcuts.size():
			box(tile(cell),Color("94cbff44"),6,Color("eff8ff"))
		var pos := (p+Vector2(12,18)).clamp(Vector2.ZERO,size-Vector2(241,45))
		box(Rect2(pos,Vector2(240,42)),paper,7,rule,5)
		label(pos.x+12,pos.y+28,selected.name,16,ink,218)
