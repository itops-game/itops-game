extends Control
## The two lists are views of real pickups and server slots, never a second inventory.

signal pick_requested(pickup: Node)
signal remove_requested(slot: String)
signal tool_requested
signal put_requested
signal lid_requested
signal view_requested
signal slot_requested(slot: String)

const MINT := Color("71e3d2")
const AMBER := Color("ffbf70")
const TEXT := Color("e6eff6")
var _stock: VBoxContainer
var _installed: VBoxContainer
var _count: Label
var _ports: Label
var _header: Label
var _summary: Label
var _tools: Button
var _action: Button
var _cover: Button
var _view: Button
var _help: Label
var status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _column(false)
	_count = _label(left, "", MINT, 17)
	_label(left, "Wybierz część do montażu", TEXT, 13)
	_tools = _button(left, "Weź śrubokręt z blatu", AMBER)
	_tools.pressed.connect(func(): tool_requested.emit())
	_stock = _scroll(left)
	_action = _button(left, "[Q]  Odłóż na stół", MINT)
	_action.pressed.connect(func(): put_requested.emit())

	var right := _column(true)
	_ports = _label(right, "", AMBER, 14)
	_ports.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary = _label(right, "", TEXT, 13)
	_installed = _scroll(right)
	_view = _button(right, "", MINT)
	_view.pressed.connect(func(): view_requested.emit())
	_cover = _button(right, "", AMBER)
	_cover.pressed.connect(func(): lid_requested.emit())

	for top in [true, false]:
		var strip := ColorRect.new()
		strip.mouse_filter = MOUSE_FILTER_IGNORE
		strip.color = Color("08131ee8")
		add_child(strip)
		strip.set_anchors_and_offsets_preset(PRESET_TOP_WIDE if top else PRESET_BOTTOM_WIDE)
		strip.offset_top = 0 if top else -48
		strip.offset_bottom = 48 if top else 0
	_header = _label(self, "", TEXT, 16)
	_header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_header.offset_top = 12
	_header.offset_bottom = 45
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status = _label(self, "", MINT, 15)
	status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_left = 278
	status.offset_right = -278
	status.offset_top = -92
	status.offset_bottom = -48
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help = _label(self, "", TEXT, 14)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_help.offset_top = -41
	_help.offset_bottom = -10
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _column(right: bool) -> VBoxContainer:
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE if right else Control.PRESET_LEFT_WIDE)
	panel.offset_left = -270 if right else 16
	panel.offset_right = -16 if right else 270
	panel.offset_top = 58
	panel.offset_bottom = -58
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101e2bf5")
	style.set_corner_radius_all(8)
	style.border_width_top = 3
	style.border_color = AMBER if right else MINT
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	col.add_theme_constant_override("separation", 7)
	return col

func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	return list

func _label(parent: Control, text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color("08131e"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(parent: Control, text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = text
	button.focus_mode = Control.FOCUS_NONE
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", color)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("213547") if state in ["normal", "disabled"] else Color("36546d")
		style.set_corner_radius_all(5)
		style.content_margin_left = 6
		style.content_margin_right = 6
		button.add_theme_stylebox_override(state, style)
	parent.add_child(button)
	return button

func refresh(bench: Node, server: Node, held: String, pickup: Node, busy: bool, front := false, rear := false) -> void:
	for list in [_stock, _installed]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	var desktop: bool = server.case_id in server.Hardware.PC.CASES
	var holding := held != ""
	var opened: bool = server.is_lid_open()
	_tools.visible = not bench.tools.taken and server.missing_tool("motherboard")
	_count.text = "NA STOLE   ·   %d / %d" % [bench.part_pickups.size(), bench.CAPACITY]
	_header.text = "%s     •     [R]  Demontuj pod kursorem      [Esc]  Wyjdź" % server.label_of(server.case_id).to_upper()
	var ports: Dictionary = server.network_ports()
	var groups := PackedStringArray()
	for connector in ports:
		groups.append("%d× %s" % [ports[connector], connector])
	_ports.text = ("W KOMPUTERZE" if desktop else "W SERWERZE") + "   ·   LAN ×%d" % server.lan_port_count()
	if not groups.is_empty():
		_ports.text += "\n" + "  ·  ".join(groups)
	_summary.text = "%d rdzeni  ·  %d GB RAM\nZasilacze  ·  %d W łącznie" % [server.installed_total("cores"), server.installed_total("gb"), server.installed_total("watts")]
	if desktop:
		var board: Dictionary = server._board()
		var platform: String = server.spec.line
		if not board.is_empty():
			platform += "   ·   %s   ·   DDR%d" % [board.socket,board.ddr]
			_ports.text += "\nVGA  ·  HDMI  ·  USB-A ×4"
			if server._slots.nic.comp == "wifi_pcie":
				_ports.text += "\nWi-Fi 6E · PCIe"
			if server.has_usb("wifi_usb"):
				_ports.text += "\nWi-Fi 6 · USB"
		_summary.text = platform + "\n%d rdzeni   ·   %d GB RAM\nZasilacz   ·   %d W" % [server.installed_total("cores"),server.installed_total("gb"),server.installed_total("watts")]
	var vram: int = server.installed_total("gb", "gpu")
	if server.case_id == "server_gpu":
		var capacity: int = server.Hardware.CASES[server.case_id].gpus
		var used: int = server.gpu_count()
		_summary.text += "\nGPU  ·  %d / %d  ·  %d GB VRAM" % [used, capacity, vram]
	elif vram > 0:
		_summary.text += "\nGPU  ·  %d GB VRAM" % vram
	_view.text = "[F]  Wnętrze" if front else ("[F]  Panel przedni" if desktop else "[F]  Przód i dyski")
	if desktop and front and not rear:
		_view.text = "[F]  Tył · porty"
	_view.disabled = busy
	_help.text = "LPM  montuj / wyjmij      PPM  anuluj      Kółko  zoom      F  wróć do wnętrza" if front else "LPM  montuj / wyjmij      PPM  anuluj / obracaj      Kółko  zoom      A / D  obróć obudowę"
	if desktop and front and not rear:
		_help.text = "F  pokaż tylny panel i porty USB"
	if desktop and server.Hardware.kind(held)=="usb":
		_view.text = "[F]  Przód · USB" if rear else "[F]  Tył · USB"
		_help.text = "F  zmień stronę komputera      LPM  włóż urządzenie USB"
	_action.disabled = not holding or busy
	_cover.disabled = holding or busy
	_cover.text = "Załóż pokrywę" if opened else "Zdejmij pokrywę"
	for part in bench.part_pickups:
		if not is_instance_valid(part) or part == pickup:
			continue
		var b := _button(_stock, server.label_of(part.device_type), TEXT)
		if server.candidate_slots(part.device_type).is_empty():
			b.tooltip_text = server.install_block_reason(part.device_type)
			b.add_theme_color_override("font_color", AMBER)
		b.disabled = holding or busy or not opened
		b.pressed.connect(pick_requested.emit.bind(part))
	if not _stock.get_child_count():
		_label(_stock, "Brak wolnych części", Color("90a5b8"), 14)
	# GPU cards can hide the low PCIe deck. Keep its sockets directly selectable.
	if holding and (desktop or server.Hardware.kind(held) in ["nic", "nvme_card", "nvme"]):
		for slot in server.candidate_slots(held):
			var name_text: String = "Gniazdo LAN" if slot == "nic" and not desktop else server.target_label(slot)
			var target := _button(_installed, "Zamontuj  ·  " + name_text, MINT)
			target.disabled = busy or not opened
			target.pressed.connect(slot_requested.emit.bind(slot))
	for id in server._slots:
		var kind: String = server._slots[id].comp
		if kind == "":
			continue
		var label: String = server.label_of(kind)
		if desktop and id == "cooler":
			label = "Chłodzenie · " + label
		elif desktop and id == "cpu":
			label = "CPU · " + label
		elif id.begins_with("cpu") or id.begins_with("cooler"):
			label = ("CPU 2" if id.ends_with("2") else "CPU 1") + "   ·   " + label.trim_prefix("CPU ")
		elif id.begins_with("ram"):
			label = "RAM %d · %s" % [id.to_int() + 1, label]
		elif id.begins_with("gpu"):
			label = "GPU %02d · %s" % [id.to_int() + 1, label]
		elif id.begins_with("bay"):
			label = "%s · %s" % [server.target_label(id), label]
		elif id.begins_with("intake"):
			label = server.target_label(id)
		elif id.begins_with("usb"):
			label = server.target_label(id) + " · " + label
		elif id in ["nic", "pcie"]:
			label = ("PCIe" if id == "pcie" else "NIC") + " · " + label
		elif id.begins_with("psu") or id.begins_with("fan"):
			label = "%02d · %s" % [id.to_int() + 1, label]
		elif id in server.M2_SLOTS:
			label = "M.2 %d · %s" % [server.M2_SLOTS.find(id) + 1, label]
		elif id == "nvme":
			label = "Płyta · " + label
		if server.needs_screws(id) and not server._secured(id):
			label = "%d%%   ·   %s" % [int(server._slots[id].screw * 100), label]
		if server._slots[id].get("faulty",false): label = "AWARIA • "+label
		var b := _button(_installed, label, TEXT)
		if server._slots[id].has("usage"):
			b.tooltip_text = "Czas pracy • "+server.usage_text(id)
		if server.gpu_blocks(id):
			b.tooltip_text = server.GPU_HINT
			b.add_theme_color_override("font_color", AMBER)
		b.disabled = holding or busy or not opened
		b.pressed.connect(remove_requested.emit.bind(id))
	if not _installed.get_child_count():
		_label(_installed, "Pusta obudowa", Color("90a5b8"), 14)
	if desktop and server.case_id not in server.Hardware.PC.RACK:
		_cover.text = "Załóż panel boczny" if opened else "Zdejmij panel boczny"
	if not opened:
		status.text = "Zdejmij pokrywę, aby rozpocząć pracę."
	elif holding:
		status.text = "%s   ·   [Q] odłóż na stół lub kliknij gniazdo" % server.label_of(held)
	elif rear:
		status.text = "Tylny panel PC   ·   [F] wróć do wnętrza"
	elif front and desktop:
		status.text = "Panel przedni PC   ·   [F] pokaż tył"
	elif front:
		status.text = "HDD 3,5″ wymaga sanek. SSD 2,5″ wymaga adaptera. Wybierz mocowanie po lewej."
	else:
		status.text = "Wybierz część z listy lub kliknij ją w obudowie."
