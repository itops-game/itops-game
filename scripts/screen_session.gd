extends CanvasLayer
## Focus the real 3D panel. Input is routed only to the computer driving it.
const Power := preload("res://scripts/device_power.gd")
var field: Node
var game: Node
var display: Node
var host: Node
var kvm := false
var mouse := false
var keyboard := false
var active := false
var _pose: Transform3D
var _fov: float
var _mode: int
var _screen: MeshInstance3D
var _elapsed := 0.0
var _hint := Label.new()
var _desktop: SubViewport
var _had_power := false
var _hud: CanvasLayer

func _ready() -> void:
	layer = 17
	field = get_parent()
	game = field.game
	_hud = game.hud_hint.get_parent().get_parent()
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -42
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size",16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("061422ee")
	_hint.add_theme_stylebox_override("normal",bg)
	hide()
	set_process(false)

func open(device: Node) -> void:
	if active or field.active or field.console.visible or field.pending or game.held_device!="":
		return
	display = device
	kvm = display.is_in_group("kvm_ports")
	_screen = display.tray.get_node("LCD/Video") if kvm else display.device.get_node("Screen")
	var cam: Camera3D = game.player.cam
	_pose = cam.transform
	_fov = cam.fov
	_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.player.input_locked = true
	game.player.velocity = Vector3.ZERO
	_elapsed = 0.0
	_hud.hide()
	active = true
	_had_power = false
	show()
	set_process(true)
	sync()

func close() -> void:
	if not active:
		return
	if is_instance_valid(_desktop):
		_desktop.focus(false)
	_desktop = null
	_screen = null
	game.player.cam.transform = _pose
	game.player.cam.fov = _fov
	game.player._interact_held = true
	game.player._remove_held = true
	game.player._wheel_held = true
	game.player.input_locked = false
	Input.mouse_mode = _mode
	_hud.show()
	display = null
	host = null
	keyboard = false
	mouse = false
	active = false
	hide()
	set_process(false)

func _process(delta: float) -> void:
	sync()
	if not active:
		return
	# Track the moving KVM hinge even when clicked midway through opening.
	_elapsed += delta
	var t := smoothstep(0.0,0.32,_elapsed)
	var panel: Vector2 = _screen.mesh.size
	var aspect := get_viewport().get_visible_rect().size.aspect()
	# Leave the KVM channel strip above the game controls, clear of the desktop.
	var depth := maxf(panel.y,panel.x/aspect)*(0.62 if kvm else 0.59)/tan(deg_to_rad(20))
	var target := _screen.global_transform.orthonormalized().translated_local(Vector3(0,-panel.y*(0.065 if kvm else 0.022),depth))
	var cam: Camera3D = game.player.cam
	cam.global_transform = (game.player.global_transform*_pose).interpolate_with(target,t)
	cam.fov = lerpf(_fov,40.0,t)

func sync() -> void:
	if not active:
		return
	if not is_instance_valid(_screen) or not is_instance_valid(display) or not display.is_visible_in_tree() or (not kvm and not display.device.visible):
		close()
		return
	var power: bool = display.has_power() if kvm else Power.live(display)
	if _had_power and not power:
		close()
		return
	_had_power = power
	host = display.hosts[display.selected] if kvm else display.video_host
	var video: bool = power and is_instance_valid(host) and (not kvm or (display.links[display.selected]&display.VGA)!=0)
	var signal_ok := video and Power.ready(host)
	if kvm:
		keyboard = signal_ok and (display.links[display.selected]&display.USB)!=0 and display.usb_enabled()
		mouse = keyboard
	else:
		var keys: Node = host.get("station_keys") if signal_ok else null
		var receiver: Node = host.get("station_receiver") if signal_ok else null
		keyboard = is_instance_valid(keys) and keys.device.visible and keys.cable.visible and keys.keyboard_host==host and (host.bios!=null or host.bios_settings.get("usb0",true))
		mouse = is_instance_valid(receiver) and receiver.paired_mouse.device.visible and receiver.paired_mouse.receiver_connected()
	var desktop: SubViewport = host.desktop if signal_ok and not host.bios else null
	if _desktop!=desktop:
		if is_instance_valid(_desktop):
			_desktop.focus(false)
		_desktop = desktop
		if desktop:
			desktop.focus(true)
	if desktop:
		desktop.set_devices(mouse,keyboard)
	var hint := "PgUp / PgDn   Kanał      •      " if kvm else ""
	if not power:
		hint += "Brak zasilania ekranu"
	elif not video:
		hint += "Brak sygnału   •   Sprawdź przewód obrazu"
	elif not signal_ok:
		hint += host.power_status()
	elif kvm and not keyboard:
		hint += "Tylko obraz   •   Port USB wyłączony w BIOS" if not display.usb_enabled() else "Tylko obraz   •   Podłącz USB do tego samego kanału"
	elif host.bios:
		hint += "[%s] BIOS   •   Trwa rozruch" % host.bios.key_label if keyboard else "Trwa rozruch   •   Brak klawiatury"
	else:
		hint += "Klawiatura OK" if keyboard else "Brak klawiatury"
		hint += "      •      Mysz OK" if mouse else "      •      Brak myszy lub odbiornika USB"
	_hint.text = hint+"      •      Esc   Wróć"

func handle(event: InputEvent) -> bool:
	if not active:
		if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
			return false
		if game.player.input_locked or game.held_device!="" or field.pending or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			return false
		var body: Node = game.player.ray.get_collider()
		if body and body.has_method("use_screen"):
			return body.use_screen()
		return false
	sync()
	if not active:
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if keyboard and is_instance_valid(_desktop) and ((_desktop.shell and _desktop.shell.editing_terminal()) or (_desktop.tty and _desktop.system.editing_terminal())) and not _desktop.auth.visible:
			_desktop.send(event,mouse,keyboard,kvm)
			return true
		if event.keycode==KEY_ESCAPE and keyboard and is_instance_valid(_desktop) and _desktop.shell and (_desktop.shell.firewall_modal() or _desktop.shell.office_modal() or _desktop.shell.device_editing()) and not _desktop.auth.visible:
			_desktop.shell.key(event)
			return true
		if event.keycode==KEY_ESCAPE and keyboard and is_instance_valid(_desktop) and _desktop.shell and _desktop.shell.printing.visible and not _desktop.auth.visible:
			_desktop.shell.printing.close()
			return true
		if event.keycode==KEY_ESCAPE and not (keyboard and event.ctrl_pressed and event.shift_pressed and is_instance_valid(_desktop)):
			close()
			return true
		if kvm and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
			display.select(display.selected+(1 if event.keycode==KEY_PAGEDOWN else -1))
			sync()
			return true
		if keyboard and host.bios and event.keycode==host.bios.setup_key:
			var source := host
			var device := display
			close()
			field.console.enter(source,device)
			return true
	if is_instance_valid(_desktop):
		_desktop.send(event,mouse,keyboard,kvm)
	return true
