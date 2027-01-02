extends Node3D
const Appliance := preload("res://scripts/appliance.gd")

var field := preload("res://scripts/field_work.gd").new()
var player_pc: Node3D
const PlayerScript := preload("res://scripts/player.gd")
const RackScript := preload("res://scripts/rack.gd")
const SupplyScript := preload("res://scripts/supply.gd")
const DoorScript := preload("res://scripts/door.gd")
const SocketScript := preload("res://scripts/socket.gd")
const TrunkingScript := preload("res://scripts/trunking.gd")
const Hardware := DeviceFactory.Hardware
const StorageScript := preload("res://scripts/storage.gd")
const RailsSupplyScript := preload("res://scripts/rails_supply.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const DeviceFactory := preload("res://scripts/device_factory.gd")
const ServiceBenchScript := preload("res://scripts/service_bench.gd")


const MODEL_LAMP := preload("res://assets/models/desk_lamp.glb")
const DeskDetails := preload("res://scripts/desk_details.gd")
const OfficePrinter := preload("res://scripts/office_printer.gd")
const DeskSlot := preload("res://scripts/desk_slot.gd")
const MODEL_PLANT := preload("res://assets/models/plant_monstera.glb")
const MODEL_BOOK_ROW := preload("res://assets/models/book_row.glb")
const MODEL_BOOK_STACK := preload("res://assets/models/book_stack.glb")
const MODEL_WORKBENCH := preload("res://assets/models/workbench.glb")
const MODEL_WATER_TOWER := preload("res://assets/models/roof_water_tower.glb")
const MODEL_HVAC := preload("res://assets/models/roof_hvac.glb")
const MODEL_ANTENNA := preload("res://assets/models/roof_antenna.glb")

# free CC0 replacements (Poly Haven) for the props from the Fab list
const MODEL_BOX := preload("res://assets/external/cardboard_box_01/model.gltf")
const MODEL_BOOKSHELF := preload("res://assets/external/wooden_bookshelf_worn/model.gltf")
const MODEL_POT := preload("res://assets/external/potted_plant_01/model.gltf")
const MODEL_DRAWER := preload("res://assets/external/drawer_cabinet/model.gltf")

# assets from the user's Fab download (converted to GLB)
const FAB_CHAIR := preload("res://assets/external/fab/office_chair.glb")
const FAB_BOOKCASE := preload("res://assets/external/fab/victorian_bookcase.glb")
const FAB_CUPBOARD := preload("res://assets/external/fab/cupboard.glb")
const CITY_BACKDROP_PATH := "res://assets/external/fab/la_city.glb"

const ROOM_W := 18.0
const ROOM_D := 16.0
const ROOM_H := 3.2
const CITY_DROP := 24.0

var player: CharacterBody3D
var hud_prompt: Label
var hud_held: Label
var hud_msg: Label
var hud_hint: Label
var _msg_tween: Tween
var held_media := {}
var service_media := {}
var held_device := "":
	set(value):
		held_device = value
		if value == "":
			held_media = {}
var _held_side_panel: Node3D
var _held_server_node: Node3D
var _service_bench: Node3D
var service_active := false
var service_server: Node3D
const ServiceMenu := preload("res://scripts/service_menu.gd")
var service_panel: ServiceMenu
var _service_to_bench := false
var _service_original_screw := 0.0
var _service_original_paste := false
var _crosshair: Label
var _svc_saved_pos := Vector3.ZERO
var _svc_saved_rot := 0.0
var _svc_saved_pitch := 0.0
var _svc_saved_fov := 75.0
var _svc_saved_cam_rot := Vector3.ZERO
var _svc_saved_server_rot := 0.0
var _svc_cam_fov := 50.0
var _svc_cam_fov_target := 50.0
var _svc_orbit_yaw := 0.0
var _svc_orbit_pitch := 1.0
var _svc_orbit_dist := 0.95
var _svc_front := false
var _svc_rear := false
var reel_cm := {}
var _svc_interior_rot := 0.0
var _svc_rmb_active := false
var _svc_rmb_moved := 0.0
var service_held_type := ""
var service_held_pickup: Node = null
var service_held_from_slot := ""
var service_held_from_screw := 1.0
var service_ghost: Node3D
var service_ghost_slot := ""
var service_screw_slot := ""
var service_unscrew_slot := ""
var _svc_driver: Node3D
var _svc_driver_spin: Node3D
var _svc_last_pct := -1
var _svc_highlight: MeshInstance3D
var _held_visual: Node3D
var has_screwdriver := false
var has_drill := false
var mount_active := false
var mount_removing := false
var _mount_uses_held_server := false
var mount_rack: Node = null
var mount_type := ""
var mount_kind := ""
var mount_slot := 0
var mount_step := 0
var mount_visual: Node3D
var mount_ghost: Node3D
var mount_panel: Panel
var mount_hud: Label
var mount_screw := 0
var screw_progress := 0.0
var _screwing := false
var _screw_spin := 0.0
var _last_screw_pct := -1
var _screwdriver: Node3D
var _screw_sides: Array = []
var _screw_tween: Tween
var _ghost_mat: StandardMaterial3D
var _saved_pos := Vector3.ZERO
var _saved_rot := 0.0
var _saved_pitch := 0.0
var _saved_fov := 75.0

var _mat_cache := {}
var _city_batches := {}
var _city_bands: Array = []
var _open_trunkings := 0
var _city_shader: Shader
var _racks: Array = []
var _supply: Node
var _rails_supply: Node
var _mon_var := 0
var mat_carpet: StandardMaterial3D
var mat_wall: StandardMaterial3D
var radio_time := 0.0
var channel_scan_time := 0.0
var mat_ceiling: StandardMaterial3D

var tex_screens: Array = []
var tex_sign: Texture2D
var tex_city_windows: Texture2D
var tex_city_skyline: Texture2D
var tex_city_panorama: Texture2D
var tex_city_panorama_night: Texture2D
var tex_city_panorama_day: Texture2D
var _pano_mat: PanoramaSkyMaterial
var _env: Environment
var _is_daytime := false
var tex_city_windows_variants: Array[Texture2D] = []
var _clock_hour_hand: Node3D
var _clock_minute_hand: Node3D
var _clock_second_hand: Node3D

const DAY_START_HOUR := 6    # 06:00 -> dzien
const DAY_END_HOUR := 20     # 20:00 -> noc

var _closing := false
var _auto_quit := true

func _ready() -> void:
	_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(shutdown)
	add_to_group("game")
	_load_textures()
	_setup_environment()
	_build_office()
	_build_exterior()
	_build_city()
	_build_server_room()
	_build_offices()
	_build_storage()
	_build_hud()
	_build_vignette()
	_spawn_player()
	add_child(field)
	player.field = field
	_start_player_workstation()
	if "--held" in OS.get_cmdline_user_args():
		held_device = "server"
		_update_held()
	if "--heldrails" in OS.get_cmdline_user_args():
		held_device = "rails"
		_update_held()
	if "--earsdemo" in OS.get_cmdline_user_args():
		if _racks.size() > 1:
			if not _racks[1].is_door_open():
				_racks[1].toggle_door()
			_racks[1].install_device("switch", 20)
			_racks[1].install_device("router", 24)
	if "--railsinstalled" in OS.get_cmdline_user_args():
		if _racks.size() > 1:
			if not _racks[1].is_door_open():
				_racks[1].toggle_door()
			_racks[1].install_rails(20)
			_racks[1].install_rails(24)
	if "--demo" in OS.get_cmdline_user_args():
		if _racks.size() > 1:
			_racks[1].mount("server")
			_racks[1].mount("switch")
	if "--take" in OS.get_cmdline_user_args():
		if _supply:
			held_device = _supply.take()
	if "--takerails" in OS.get_cmdline_user_args():
		if _rails_supply:
			_on_rails_supply_interacted(_rails_supply)
	if "--opendoor" in OS.get_cmdline_user_args():
		if _racks.size() > 1:
			_racks[1].toggle_door()
	if "--tool" in OS.get_cmdline_user_args():
		has_screwdriver = true
		_update_held()
	if "--slideout" in OS.get_cmdline_user_args():
		if _racks.size() > 1:
			if not _racks[1].is_door_open():
				_racks[1].toggle_door()
			_racks[1].install_rails(20)
			_racks[1].install_device("server", 20)
			_racks[1].toggle_slide()
	if "--trunkopen" in OS.get_cmdline_user_args():
		for c in get_children():
			var sc = c.get_script()
			if sc and str(sc.resource_path).ends_with("trunking.gd") and c.position.y > 1.4:
				c.toggle()
				break
	if "--paneloff" in OS.get_cmdline_user_args() and _racks.size() > 0:
		for c in _racks[0].get_children():
			var sc = c.get_script()
			if sc and str(sc.resource_path).ends_with("side_panel.gd"):
				c.interact(player)
				break
	if "--wheels" in OS.get_cmdline_user_args():
		for r in _racks:
			r.toggle_wheels()
	var rails_arg := ""
	var mount_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--railsmode"):
			rails_arg = a
		elif a.begins_with("--mountmode"):
			mount_arg = a
	if rails_arg != "":
		var rstep := 0
		if rails_arg.contains("="):
			rstep = int(rails_arg.get_slice("=", 1))
		_debug_rails_flow(rstep)
	if mount_arg != "":
		var mstep := 0
		if mount_arg.contains("="):
			mstep = int(mount_arg.get_slice("=", 1))
		_debug_mount_flow(mstep)
	if "--unmountmode" in OS.get_cmdline_user_args():
		_debug_unmount_device_flow(3)
	if "--unmountrails" in OS.get_cmdline_user_args():
		_debug_unmount_rails_flow(3)
	if "--storetest" in OS.get_cmdline_user_args():
		_debug_store_pick_flow()
	if "--sideptest" in OS.get_cmdline_user_args():
		_debug_sidepanel_flow()
	if "--servertest" in OS.get_cmdline_user_args():
		_debug_server_build_flow()
	if "--benchtest" in OS.get_cmdline_user_args():
		_debug_bench_flow()
	print("[ITOps] Office + rack room ready")
	if "--shot" in OS.get_cmdline_user_args():
		_take_shot()

func _exit_tree() -> void:
	get_tree().auto_accept_quit = _auto_quit

func shutdown(exit_code := 0) -> void:
	if _closing:
		return
	_closing = true
	var tree := get_tree()
	# Stop positional loops while the players and mixer are still alive.
	tree.call_group("machine_audio","set_running",false)
	process_mode = Node.PROCESS_MODE_DISABLED
	# Let the audio thread retire pending playbacks before freeing the scene.
	var deadline := Time.get_ticks_msec()+50
	while Time.get_ticks_msec()<deadline:
		await tree.process_frame
	tree.quit(exit_code)

func _process(delta: float) -> void:
	_update_clock(delta)
	channel_scan_time += delta
	if channel_scan_time>=5.0:
		channel_scan_time = 0.0
		if preload("res://scripts/wifi_controller.gd").sync(get_tree()):
			preload("res://scripts/device_power.gd").refresh(field.occupied)
		preload("res://scripts/wifi_bands.gd").rescan(get_tree())
	radio_time += delta
	if radio_time>=0.4:
		radio_time = 0.0
		preload("res://scripts/vlan_dhcp.gd").poll_radios(get_tree())
	if service_active:
		_service_process(delta)
	if not mount_active or not _screwing or (mount_kind != "rails" and mount_kind != "ears"):
		return
	var amount := 0.0
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		amount += delta * 0.8
	if Input.is_key_pressed(KEY_E):
		amount += delta * 0.8
	if amount > 0.0:
		_tighten_screw(amount)

func _load_textures() -> void:
	tex_sign = _try_load("res://assets/textures/sign_serverroom.png")
	for name in ["city_windows.png", "city_windows_b.png", "city_windows_c.png", "city_windows_d.png"]:
		var t := _try_load("res://assets/textures/%s" % name)
		if t:
			tex_city_windows_variants.append(t)
	if tex_city_windows_variants.size() > 0:
		tex_city_windows = tex_city_windows_variants[0]
	tex_city_skyline = _try_load("res://assets/textures/city_skyline.png")
	tex_city_panorama_night = _try_load("res://assets/textures/city_panorama.png")
	tex_city_panorama_day = _try_load("res://assets/textures/city_panorama_day.png")
	tex_city_panorama = tex_city_panorama_night if tex_city_panorama_night else tex_city_panorama_day
	for name in ["screen_code.png", "screen_net.png", "screen_term.png"]:
		var t := _try_load("res://assets/textures/%s" % name)
		if t:
			tex_screens.append(t)

func _try_load(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

func _spawn_single(scene: PackedScene, key: String, pos: Vector3, rot_y := 0.0, model_scale := 1.0) -> Node3D:
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation.y = deg_to_rad(rot_y)
	n.scale = Vector3.ONE * model_scale
	add_child(n)
	var lk := key.to_lower()
	var target: Node = null
	for c in n.find_children("*", "MeshInstance3D", true, false):
		if c.name.to_lower().contains(lk):
			target = c
			break
	if target:
		for c in n.find_children("*", "MeshInstance3D", true, false):
			if c != target and not _is_descendant(c, target):
				(c as MeshInstance3D).visible = false
	return n

func _is_descendant(node: Node, ancestor: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if p == ancestor:
			return true
		p = p.get_parent()
	return false

func _spawn_model(scene: PackedScene, parent: Node, pos: Vector3, rot_y := 0.0, model_scale := 1.0) -> Node3D:
	var n: Node3D = scene.instantiate()
	# Hide the leads built into the office props.
	if scene in [MODEL_LAMP, FAB_CHAIR]:
		for lead in n.find_children("*", "Node3D", true, false):
			if lead.name == "cable":
				lead.free()
	n.position = pos
	n.rotation.y = deg_to_rad(rot_y)
	if not is_equal_approx(model_scale, 1.0):
		n.scale = Vector3.ONE * model_scale
	parent.add_child(n)
	return n

func _take_shot() -> void:
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "/home/user/itops_shot.png"
	if "--rackview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rack.png"
	elif "--deskview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_desk.png"
	elif "--cityview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_city.png"
	elif "--outside" in OS.get_cmdline_user_args():
		path = "/home/user/itops_outside.png"
	elif "--frontview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_front.png"
	elif "--bossview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_boss.png"
	elif "--supplyview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_supply.png"
	if "--slideview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_slide.png"
	if "--toolview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_tool.png"
	if "--railsshow" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rails_installed.png"
	if "--railssupplyview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rails_supply.png"
	if "--racksideview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rackside.png"
	if "--railclose" in OS.get_cmdline_user_args():
		path = "/home/user/itops_railclose.png"
	if "--earsview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_ears.png"
	if "--myoffice" in OS.get_cmdline_user_args():
		path = "/home/user/itops_myoffice.png"
	if "--storageview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_storage.png"
	if "--socketview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_socket.png"
	if "--bookview" in OS.get_cmdline_user_args():
		path = "/home/user/itops_books.png"
	if "--rackfront" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rackfront.png"
	if "--deskrow" in OS.get_cmdline_user_args():
		path = "/home/user/itops_deskrow.png"
	if "--heldrails" in OS.get_cmdline_user_args():
		path = "/home/user/itops_rails_held.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mountmode"):
			var mstep := 0
			if a.contains("="):
				mstep = int(a.get_slice("=", 1))
			if mstep > 0:
				path = "/home/user/itops_mount_%d.png" % mstep
			else:
				path = "/home/user/itops_mount.png"
		elif a.begins_with("--railsmode"):
			var rstep := 0
			if a.contains("="):
				rstep = int(a.get_slice("=", 1))
			if rstep > 0:
				path = "/home/user/itops_rails_%d.png" % rstep
			else:
				path = "/home/user/itops_rails.png"
	img.save_png(path)
	print("[ITOps] screenshot saved: ", path)
	await shutdown()

# ---------------------------------------------------------------- environment
func _setup_environment() -> void:
	mat_carpet = _tex_mat(Color(0.21, 0.25, 0.33), 4.0, 11, 0.95)
	mat_wall = _tex_mat(Color(0.78, 0.80, 0.83), 3.5, 23, 0.9)
	mat_ceiling = _tex_mat(Color(0.70, 0.72, 0.75), 2.2, 37, 0.95)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if tex_city_panorama_night or tex_city_panorama_day:
		_is_daytime = _is_day_now()
		tex_city_panorama = tex_city_panorama_day if (_is_daytime and tex_city_panorama_day) else tex_city_panorama_night
		_pano_mat = PanoramaSkyMaterial.new()
		_pano_mat.panorama = tex_city_panorama
		_pano_mat.set("filter", false)
		sky.sky_material = _pano_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_1024
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.09, 0.15, 0.30)
		sky_mat.sky_horizon_color = Color(0.68, 0.48, 0.42)
		sky_mat.ground_bottom_color = Color(0.04, 0.05, 0.07)
		sky_mat.ground_horizon_color = Color(0.16, 0.17, 0.21)
		sky_mat.sun_angle_max = 20.0
		sky.sky_material = sky_mat
	env.sky = sky
	_env = env

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.86)
	env.ambient_light_energy = 0.66 if _is_daytime else 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0

	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 1.9
	env.ssao_power = 1.6
	env.ssao_detail = 0.5

	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	env.fog_enabled = true
	env.fog_light_color = Color(0.22, 0.26, 0.36)
	env.fog_light_energy = 0.35
	env.fog_density = 0.0026
	env.fog_aerial_perspective = 0.22

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.06

	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32.0, -38.0, 0.0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.86, 0.72)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 2.0
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(420, 420)
	ground.mesh = pm
	ground.position = Vector3(0, -0.12 - CITY_DROP, 0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.07, 0.08, 0.10)
	gmat.roughness = 1.0
	ground.material_override = gmat
	add_child(ground)
	if tex_city_panorama:
		# the baked panorama already contains the ground/city; hide the flat
		# procedural ground so it doesn't cover the lower half of the skybox
		ground.visible = false
		gmat.albedo_color = Color(0.02, 0.025, 0.035)

	var gbody := StaticBody3D.new()
	gbody.position = Vector3(0, -0.22 - CITY_DROP, 0)
	var gshape := CollisionShape3D.new()
	var gbs := BoxShape3D.new()
	gbs.size = Vector3(420, 0.2, 420)
	gshape.shape = gbs
	gbody.add_child(gshape)
	add_child(gbody)

	for ix in [-6.0, 0.0, 6.0]:
		for iz in [-5.5, 0.0, 5.5]:
			_panel_light(Vector3(ix, ROOM_H - 0.02, iz))

func _panel_light(pos: Vector3) -> void:
	var housing := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.72, 0.03, 0.72)
	housing.mesh = hb
	housing.position = pos + Vector3(0, 0.018, 0)
	housing.material_override = _mat(Color(0.30, 0.31, 0.33), 0.4, 0.4)
	add_child(housing)
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.56, 0.035, 0.56)
	panel.mesh = bm
	panel.position = pos + Vector3(0, -0.006, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.97, 1.0)
	mat.emission_energy_multiplier = 2.2
	panel.material_override = mat
	add_child(panel)

	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, -0.4, 0)
	l.light_energy = 0.95
	l.omni_range = 12.0
	l.light_color = Color(0.90, 0.94, 1.0)
	add_child(l)

# ------------------------------------------------------------------ materials
func _mat(color: Color, metallic := 0.0, roughness := 0.7, emission := Color(0, 0, 0)) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s" % [color.to_html(false), metallic, roughness, emission.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.4
	_mat_cache[key] = m
	return m

func _tex_mat(color: Color, freq: float, seed: int, roughness: float) -> StandardMaterial3D:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = n
	var grad := Gradient.new()
	grad.set_color(0, Color(0.91, 0.91, 0.91))
	grad.set_color(1, Color(1, 1, 1))
	t.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = t
	m.uv1_scale = Vector3(6, 6, 6)
	m.roughness = roughness
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

# -------------------------------------------------------------------- office
func _build_office() -> void:
	var frame := Color(0.16, 0.17, 0.19)
	_mon_var = 0

	_box_mat(Vector3(ROOM_W, 0.4, ROOM_D), Vector3(0, -0.2, 0), mat_carpet)
	_box_mat(Vector3(ROOM_W, 0.3, ROOM_D), Vector3(0, ROOM_H + 0.15, 0), mat_ceiling)

	# solid back + left walls
	_box_mat(Vector3(ROOM_W, ROOM_H, 0.4), Vector3(0, ROOM_H * 0.5, -ROOM_D * 0.5 - 0.2), mat_wall)
	_box_mat(Vector3(0.4, ROOM_H, ROOM_D), Vector3(-ROOM_W * 0.5 - 0.2, ROOM_H * 0.5, 0), mat_wall)

	_curtain_right(frame)
	_curtain_front(frame)
	_skirting()
	_add_ceiling_grid()
	# Two plates on the outside of the rack room and storage partitions.
	for z in [-2.49, 2.30]:
		var plate := DeviceFactory.AccessPoint.new()
		plate.position = Vector3(-5.4, 2.18, z)
		plate.rotation.y = PI if z > 0 else 0.0
		add_child(plate)
	for pos in [Vector3(-2.2, ROOM_H, 0.9), Vector3(2.2, ROOM_H, -0.9)]:
		var plate := DeviceFactory.AccessPoint.new()
		plate.position = pos
		plate.rotation.x = PI / 2
		add_child(plate)
	_add_window_dressing()

	# player's executive office zone
	_add_room_sign("TWOJE BIURO", Vector3(0.8, 2.98, -7.90), 0.0, 1.3)
	_add_clock(Vector3(2.90, 2.30, -7.935))

	_add_extinguisher(Vector3(-7.55, 0.0, -2.33))

func _add_ceiling_grid() -> void:
	var metal := Color(0.46, 0.47, 0.50)
	var x := -ROOM_W * 0.5
	while x <= ROOM_W * 0.5:
		_mesh(self, Vector3(0.035, 0.035, ROOM_D), Vector3(x, ROOM_H - 0.075, 0), metal, 0.25, 0.45)
		x += 1.8
	var z := -ROOM_D * 0.5
	while z <= ROOM_D * 0.5:
		_mesh(self, Vector3(ROOM_W, 0.035, 0.035), Vector3(0, ROOM_H - 0.075, z), metal, 0.25, 0.45)
		z += 2.0
	# return-air grilles
	for gz in [-4.2, 4.2]:
		var vent := _mesh(self, Vector3(0.62, 0.025, 0.62), Vector3(-3.0, ROOM_H - 0.095, gz), Color(0.12, 0.13, 0.15), 0.3, 0.55)
		for i in range(7):
			_mesh(self, Vector3(0.48, 0.010, 0.022), Vector3(-3.0, ROOM_H - 0.112, gz - 0.22 + i * 0.073), Color(0.05, 0.05, 0.06), 0.1, 0.6)

func _add_window_dressing() -> void:
	var slat_col := Color(0.73, 0.72, 0.68)
	var rail_col := Color(0.36, 0.37, 0.39)
	var slat_mat := _mat(slat_col, 0.05, 0.72)
	# front window blinds (office side only; storage has a solid wall)
	var front_xf: Array[Transform3D] = []
	for i in range(16):
		front_xf.append(Transform3D(Basis(), Vector3(2.85, 1.88 + i * 0.043, 7.865)))
	_multimesh(BoxMesh.new(), Vector3(11.45, 0.014, 0.080), front_xf, slat_mat)
	_mesh(self, Vector3(11.50, 0.06, 0.10), Vector3(2.85, 2.60, 7.865), rail_col, 0.35, 0.45)
	_mesh(self, Vector3(11.40, 0.025, 0.09), Vector3(2.85, 1.855, 7.865), rail_col, 0.35, 0.45)
	for cx in [-2.80, 8.50]:
		_cyl(self, 0.006, 0.78, Vector3(cx, 2.25, 7.90), Color(0.82, 0.82, 0.78))
	# right window blinds
	var right_xf: Array[Transform3D] = []
	for i in range(16):
		right_xf.append(Transform3D(Basis(), Vector3(8.865, 1.88 + i * 0.043, 0)))
	_multimesh(BoxMesh.new(), Vector3(0.080, 0.014, ROOM_D - 0.62), right_xf, slat_mat)
	_mesh(self, Vector3(0.10, 0.06, ROOM_D - 0.55), Vector3(8.865, 2.60, 0), rail_col, 0.35, 0.45)
	_mesh(self, Vector3(0.09, 0.025, ROOM_D - 0.65), Vector3(8.865, 1.855, 0), rail_col, 0.35, 0.45)
	for cz in [-7.3, 7.3]:
		_cyl(self, 0.006, 0.78, Vector3(8.90, 2.25, cz), Color(0.82, 0.82, 0.78))
	# sills
	_mesh(self, Vector3(ROOM_W - 0.30, 0.07, 0.24), Vector3(0, 0.54, 7.82), Color(0.58, 0.59, 0.62), 0.1, 0.45)
	_mesh(self, Vector3(0.24, 0.07, ROOM_D - 0.30), Vector3(8.82, 0.54, 0), Color(0.58, 0.59, 0.62), 0.1, 0.45)

func _curtain_right(frame: Color) -> void:
	var x := ROOM_W * 0.5
	_box(Vector3(0.3, 0.5, ROOM_D), Vector3(x, 0.25, 0), Color(0.26, 0.27, 0.30))
	_box(Vector3(0.3, 0.6, ROOM_D), Vector3(x, ROOM_H - 0.3, 0), frame)
	_glass(Vector3(0.05, 2.0, ROOM_D - 0.4), Vector3(x, 1.5, 0))
	var z := -ROOM_D * 0.5
	while z <= ROOM_D * 0.5:
		_box(Vector3(0.12, 2.6, 0.12), Vector3(x, 1.5, z), frame, 0.4, 0.5)
		z += 3.0

func _curtain_front(frame: Color) -> void:
	var z := ROOM_D * 0.5
	_box(Vector3(ROOM_W, 0.5, 0.3), Vector3(0, 0.25, z), Color(0.26, 0.27, 0.30))
	_box(Vector3(ROOM_W, 0.6, 0.3), Vector3(0, ROOM_H - 0.3, z), frame)
	_glass(Vector3(ROOM_W - 0.4, 2.0, 0.05), Vector3(0, 1.5, z))
	var x := -ROOM_W * 0.5
	while x <= ROOM_W * 0.5:
		_box(Vector3(0.12, 2.6, 0.12), Vector3(x, 1.5, z), frame, 0.4, 0.5)
		x += 3.0

func _skirting() -> void:
	var c := Color(0.5, 0.51, 0.53)
	_box(Vector3(ROOM_W, 0.14, 0.06), Vector3(0, 0.07, -ROOM_D * 0.5 + 0.01), c, 0.0, 0.6)
	_box(Vector3(0.06, 0.14, ROOM_D), Vector3(-ROOM_W * 0.5 + 0.01, 0.07, 0), c, 0.0, 0.6)

# --------------------------------------------------------------- server room
func _build_server_room() -> void:
	var frame := Color(0.16, 0.17, 0.19)

	# raised floor (x: -9..-3.4, z: -8..-2.6)
	_box(Vector3(5.6, 0.02, 5.4), Vector3(-6.2, 0.02, -5.3), Color(0.16, 0.17, 0.19), 0.0, 0.9).set_meta("surface","floor")
	for i in range(1, 5):
		_box(Vector3(5.6, 0.005, 0.02), Vector3(-6.2, 0.033, -8.0 + i * 1.08), Color(0.09, 0.09, 0.11)).set_meta("surface","floor")
	for i in range(1, 5):
		_box(Vector3(0.02, 0.005, 5.4), Vector3(-9.0 + i * 1.12, 0.033, -5.3), Color(0.09, 0.09, 0.11)).set_meta("surface","floor")

	# enclosing walls (solid): right wall + front wall with a doorway
	_box_mat(Vector3(0.2, ROOM_H, 5.6), Vector3(-3.3, ROOM_H * 0.5, -5.3), mat_wall)
	_box_mat(Vector3(4.4, ROOM_H, 0.2), Vector3(-6.8, ROOM_H * 0.5, -2.6), mat_wall)
	_box_mat(Vector3(0.3, ROOM_H, 0.2), Vector3(-3.45, ROOM_H * 0.5, -2.6), mat_wall)
	_box_mat(Vector3(1.0, ROOM_H - 2.1, 0.2), Vector3(-4.1, (ROOM_H + 2.1) * 0.5, -2.6), mat_wall)

	# doorway frame
	_box(Vector3(0.08, 2.06, 0.26), Vector3(-4.6, 1.03, -2.6), frame, 0.4, 0.5)
	_box(Vector3(0.08, 2.06, 0.26), Vector3(-3.6, 1.03, -2.6), frame, 0.4, 0.5)
	_box(Vector3(1.08, 0.08, 0.26), Vector3(-4.1, 2.1, -2.6), frame, 0.4, 0.5)

	# interactive door
	var door = DoorScript.new()
	door.width = 1.0
	door.height = 2.05
	door.closed_deg = 0.0
	door.open_deg = -78.0
	door.is_glass = false
	door.position = Vector3(-4.6, 0.0, -2.6)
	add_child(door)

	# sign above the doorway
	_add_room_sign("SERWEROWNIA", Vector3(-4.1, 2.52, -2.46), 0.0, 1.3)

	# empty overhead trays
	for cx in [-7.6, -5.2]:
		_box(Vector3(0.12, 0.05, 5.2), Vector3(cx, 2.95, -5.3), Color(0.5, 0.4, 0.18), 0.6, 0.4)
		for z in [-7.52,-5.30,-3.08]:
			_mesh(self,Vector3(0.16,0.015,0.045),Vector3(cx,2.92,z),frame)
			for side in [-1,1]:
				_cyl(self,0.008,0.28,Vector3(cx+side*0.072,3.06,z),frame)

	# NOC display on the back wall (right of the racks)
	_box(Vector3(1.7, 1.05, 0.06), Vector3(-4.35, 1.9, -7.95), Color(0.05, 0.06, 0.08), 0.3, 0.5)
	var screen := MeshInstance3D.new()
	var sb := QuadMesh.new()
	sb.size = Vector2(1.55, 0.9)
	screen.mesh = sb
	screen.position = Vector3(-4.35, 1.9, -7.9)
	if tex_screens.size() > 2:
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = tex_screens[2]
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.05, 1.05, 1.05)
		screen.material_override = smat
	add_child(screen)
	var gl := OmniLight3D.new()
	gl.position = Vector3(-4.35, 1.9, -6.9)
	gl.light_color = Color(0.3, 0.9, 0.8)
	gl.light_energy = 0.6
	gl.omni_range = 3.6
	add_child(gl)

	# wall AC on the right wall
	_box(Vector3(0.3, 0.45, 0.95), Vector3(-3.55, 2.6, -6.6), Color(0.7, 0.71, 0.73), 0.2, 0.6)
	for i in range(5):
		_box(Vector3(0.02, 0.02, 0.8), Vector3(-3.705, 2.46 + i * 0.05, -6.6), Color(0.38, 0.38, 0.4))

	# Opposing rows leave a clear aisle for sliding and removing equipment.
	var names := ["RACK A1", "RACK A2", "RACK B1", "RACK B2"]
	for i in names.size():
		var x := -8.5 + 0.9 * i
		_add_rack(names[i], [42, 36, 24, 18][i], x, false)
	for i in 4:
		_add_rack("RACK W%d" % (i + 1), [12, 9, 6, 4][i], -8.5 + 0.9 * i, true)

	var rails_supply = RailsSupplyScript.new()
	rails_supply.position = Vector3(-4.01, 0.0, -5.38)
	rails_supply.rotation.y = deg_to_rad(-90.0)
	add_child(rails_supply)
	rails_supply.interacted.connect(_on_rails_supply_interacted)
	_rails_supply = rails_supply

func _add_rack(label: String, units: int, x: float, wall: bool) -> void:
	var rack := RackScript.new()
	rack.units = units
	rack.rack_name = label
	rack.wall_mounted = wall
	if wall:
		rack.position = Vector3(x, 2.0 - rack.height, -2.725 - rack.front_z)
		rack.rotation.y = PI
	else:
		rack.position = Vector3(x, 0.035, -7.4)
	add_child(rack)
	rack.interacted.connect(_on_rack_interacted)
	_racks.append(rack)


# ------------------------------------------------------------------- offices
func _build_offices() -> void:
	var ph := ROOM_H
	var frame := Color(0.16, 0.17, 0.19)

	# boss office (front-right corner)
	_box_mat(Vector3(5.8, ph, 0.15), Vector3(6.1, ph * 0.5, 2.4), mat_wall)
	_box_mat(Vector3(0.15, ph, 0.9), Vector3(3.2, ph * 0.5, 2.85), mat_wall)
	_box_mat(Vector3(0.15, ph - 2.1, 1.1), Vector3(3.2, (ph + 2.1) * 0.5, 3.85), mat_wall)
	_box_mat(Vector3(0.15, ph, 3.6), Vector3(3.2, ph * 0.5, 6.2), mat_wall)
	# door frame + interactive glass door
	_box(Vector3(0.24, 2.06, 0.08), Vector3(3.2, 1.03, 3.3), frame, 0.4, 0.5)
	_box(Vector3(0.24, 2.06, 0.08), Vector3(3.2, 1.03, 4.4), frame, 0.4, 0.5)
	_box(Vector3(0.24, 0.08, 1.18), Vector3(3.2, 2.1, 3.85), frame, 0.4, 0.5)
	var door = DoorScript.new()
	door.width = 1.1
	door.height = 2.05
	door.closed_deg = -90.0
	door.open_deg = 0.0
	door.is_glass = true
	door.position = Vector3(3.2, 0.0, 3.3)
	add_child(door)
	_add_room_sign("BIURO SZEFA", Vector3(3.08, 2.58, 3.85), -90.0, 1.05)

	_mesh(self, Vector3(4.4, 0.012, 4.0), Vector3(6.6, 0.008, 5.4), Color(0.32, 0.15, 0.15), 0.0, 0.95)
	# boss desk turned the other way, facing the window
	_add_boss_desk(Vector3(6.75, 0.014, 5.4), 90.0)
	_add_chair(Vector3(8.02, 0.014, 5.4), -90.0)
	_add_bookshelf(Vector3(5.42, 0.0, 2.66), 0.0)

	# ---- employee desks on the left wall ----
	for dz in [-0.9, 1.3]:
		_add_desk(Vector3(-8.30, 0.0, dz), 90.0, false)
		_add_chair(Vector3(-7.05, 0.0, dz), -90.0)

	# ---- player's private office ----
	_add_player_office()

	# Wall trunking and LAN sockets
	_add_trunking(Vector3(0.8, 1.55, -7.90), 0.0, 3.2)
	_add_trunking(Vector3(-8.995, 1.43, 0.05), 90.0, 4.35)

func _build_storage() -> void:
	var ph := ROOM_H
	var frame := Color(0.16, 0.17, 0.19)
	# concrete floor
	_mesh(self, Vector3(5.5, 0.012, 5.4), Vector3(-6.2, 0.007, 5.2), Color(0.31, 0.32, 0.33), 0.0, 0.95)
	# left solid wall (storage was open to the exterior glass)
	var store_wall := _mat(Color(0.46, 0.47, 0.49), 0.0, 0.86)
	_box_mat(Vector3(0.14, ph, 5.7), Vector3(-8.97, ph * 0.5, 5.2), store_wall)
	# front of the storage is glass (the shared exterior curtain wall)
	# conduit on the new wall
	_cyl(self, 0.022, 5.4, Vector3(-8.86, 2.55, 5.2), Color(0.55, 0.56, 0.58), PI * 0.5)
	# back wall
	_box_mat(Vector3(5.6, ph, 0.15), Vector3(-6.2, ph * 0.5, 2.4), mat_wall)
	# right partition with doorway
	_box_mat(Vector3(0.15, ph, 0.9), Vector3(-3.4, ph * 0.5, 2.85), mat_wall)
	_box_mat(Vector3(0.15, ph - 2.1, 1.1), Vector3(-3.4, (ph + 2.1) * 0.5, 3.85), mat_wall)
	_box_mat(Vector3(0.15, ph, 3.6), Vector3(-3.4, ph * 0.5, 6.2), mat_wall)
	# door frame
	_box(Vector3(0.24, 2.06, 0.08), Vector3(-3.4, 1.03, 3.3), frame, 0.4, 0.5)
	_box(Vector3(0.24, 2.06, 0.08), Vector3(-3.4, 1.03, 4.4), frame, 0.4, 0.5)
	_box(Vector3(0.24, 0.08, 1.18), Vector3(-3.4, 2.1, 3.85), frame, 0.4, 0.5)
	var door = DoorScript.new()
	door.width = 1.1
	door.height = 2.05
	door.closed_deg = -90.0
	door.open_deg = 0.0
	door.is_glass = true
	door.position = Vector3(-3.4, 0.0, 3.3)
	add_child(door)
	_add_room_sign("MAGAZYN", Vector3(-3.28, 2.58, 3.85), 90.0, 1.05)

	var shelf = StorageScript.new()
	shelf.position = Vector3(-8.60, 0.0, 5.15)
	shelf.rotation.y = deg_to_rad(90.0)
	add_child(shelf)
	var second := StorageScript.new()
	second.shelf_id = "B"
	second.position = Vector3(-5.90, 0.0, 7.59)
	second.rotation.y = PI
	add_child(second)
	var network := StorageScript.new()
	network.shelf_id = "C"
	network.position = Vector3(-3.82, 0.0, 5.84)
	network.rotation.y = -PI * 0.5
	add_child(network)
	_add_room_sign("C   /   SIEĆ I UPS", Vector3(-4.10, 2.86, 5.84), -90.0, 1.42)
	_add_storage_details()
	_panel_light(Vector3(-6.2, ROOM_H - 0.02, 5.0))

func _add_storage_details() -> void:
	var yellow := Color(0.80, 0.63, 0.16)
	var origin := Vector3(-6.35, 0.0, 3.105)
	_add_room_sign("SERWIS", Vector3(-6.35, 2.44, 2.50), 0.0, 1.35)
	var model := _spawn_model(MODEL_WORKBENCH, self, origin)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(i) as StandardMaterial3D
			if material:
				material.vertex_color_use_as_albedo = true
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.98, -0.15)
	lamp.light_color = Color(0.86, 0.95, 1.0)
	lamp.light_energy = 0.55
	lamp.omni_range = 1.85
	model.add_child(lamp)
	var bench = ServiceBenchScript.new()
	bench.position = origin + Vector3(0.35, 0.96, 0)
	add_child(bench)
	_service_bench = bench
	# yellow floor safety markings and mat
	_mesh(self, Vector3(4.25, 0.008, 0.09), Vector3(-6.35, 0.016, 3.655), yellow, 0.0, 0.7)
	_mesh(self, Vector3(0.09, 0.008, 1.85), Vector3(-4.28, 0.016, 4.40), yellow, 0.0, 0.7)
	_mesh(self, Vector3(2.55, 0.010, 1.30), Vector3(-6.35, 0.012, 4.35), Color(0.14, 0.15, 0.17), 0.0, 0.95)

func _add_trunking(pos: Vector3, rot_y: float, length: float) -> Node:
	var t = TrunkingScript.new()
	t.length = length
	t.position = pos
	t.rotation.y = deg_to_rad(rot_y)
	add_child(t)
	return t

func _mount_socket(trunk: Node, type := "lan_socket") -> Node:
	var s = SocketScript.new()
	s.device_type = type
	s.ports = 2 if type == "lan_socket" else 0
	s.trunk = trunk
	trunk.mount_socket(s)
	return s

func mount_socket_on(trunk: Node) -> void:
	if held_device not in ["lan_socket", "power_socket"]:
		return
	if trunk.sockets.size() >= 4:
		_message("Brak miejsca na maskownicy")
		return
	var socket := _mount_socket(trunk, held_device)
	held_device = ""
	_update_held()
	_message("Zamontowano " + device_label(socket.device_type))

func set_trunking_open(_node: Node, open: bool) -> void:
	_open_trunkings = maxi(0, _open_trunkings + (1 if open else -1))

func trunking_is_open() -> bool:
	return _open_trunkings > 0

func _add_boss_desk(pos: Vector3, rot_y: float, dual := false) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var wood := Color(0.27, 0.17, 0.10)
	var wood_dark := Color(0.17, 0.10, 0.06)
	var wood_edge := Color(0.38, 0.25, 0.14)
	var steel := Color(0.12, 0.12, 0.14)
	var hole := Vector3(-0.65,0.816,-0.36)
	DeskDetails.top(self,root,Vector3(2.56,0.020,1.24),Vector3(0,0.718,0),wood_edge,hole)
	DeskDetails.top(self,root,Vector3(2.52,0.079,1.20),Vector3(0,0.7675,0),wood,hole)
	DeskDetails.top(self,root,Vector3(2.44,0.009,1.16),Vector3(0,0.8115,0),wood_edge,hole)
	# legs and feet
	for lx in [-1.16, 1.16]:
		_mesh(root, Vector3(0.075, 0.70, 1.02), Vector3(lx, 0.36, 0), steel, 0.55, 0.42)
		_mesh(root, Vector3(0.10, 0.035, 1.08), Vector3(lx, 0.018, 0), Color(0.07, 0.07, 0.08), 0.4, 0.5)
		_mesh(root, Vector3(0.055, 0.62, 0.80), Vector3(lx * 0.965, 0.34, 0), Color(0.10, 0.10, 0.12), 0.4, 0.45)
	# modesty panel with slats
	_mesh(root, Vector3(2.16, 0.50, 0.045), Vector3(0, 0.43, -0.54), wood_dark, 0.0, 0.55)
	for i in range(5):
		_mesh(root, Vector3(2.04, 0.018, 0.055), Vector3(0, 0.24 + i * 0.095, -0.53), wood_edge, 0.0, 0.45)
	# drawer pedestal
	_mesh(root, Vector3(0.62, 0.56, 0.52), Vector3(0.80, 0.43, 0.22), wood_dark, 0.0, 0.52)
	for i in range(3):
		var y := 0.62 - i * 0.175
		_mesh(root, Vector3(0.55, 0.145, 0.020), Vector3(0.80, y, 0.485), wood, 0.0, 0.4)
		_mesh(root, Vector3(0.18, 0.014, 0.022), Vector3(0.80, y + 0.040, 0.500), Color(0.66, 0.67, 0.70), 0.8, 0.28)
	_mesh(root,Vector3(1.05,0.035,0.24),Vector3(0.06,0.685,-0.26),Color("202934"))
	_add_collider(root,Vector3(0.62,0.56,0.52),Vector3(0.80,0.43,0.22))
	for side in [-1,1]:
		_add_collider(root,Vector3(0.11,0.70,1.04),Vector3(1.14*side,0.35,0))
	if dual:
		_desk_slot(root,"monitor",Vector3(-0.318,0.816,-0.22))
		_desk_slot(root,"monitor",Vector3(0.318,0.816,-0.22))
	else:
		_desk_slot(root,"monitor",Vector3(0,0.816,-0.22))
	var tower := _add_input_devices(root,hole,true,"pc_dt5" if dual else "pc_hv5")
	if dual:
		player_pc = tower
		OfficePrinter.place(root,Vector3(0.94,0.816,-0.27),false)
		OfficePrinter.place(self,Vector3(-1.60,0,-7.22),true)
	# lamp and nameplate
	_add_lamp(root, Vector3(-1.02, 0.818, -0.27))
	_add_nameplate(root,Vector3(0.90,0.8435,0.43),"TY" if dual else "DYREKTOR")

func _add_bookshelf(pos: Vector3, rot_y: float) -> void:
	var model := _spawn_single(FAB_BOOKCASE, "bookcase tall", pos, rot_y, 1.0)
	model.name = "VictorianBookcase"
	var wood := _mat(Color(0.26, 0.15, 0.08), 0.03, 0.5)
	var wood_dk := _mat(Color(0.16, 0.09, 0.05), 0.0, 0.6)
	var accents := [Color(0.55, 0.16, 0.14), Color(0.16, 0.26, 0.46), Color(0.20, 0.36, 0.22), Color(0.60, 0.48, 0.24), Color(0.34, 0.24, 0.40)]
	var bi := 0
	for c in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if not mi.visible:
			continue
		if mi.name.to_lower().contains("books"):
			mi.material_override = _mat(accents[bi % accents.size()], 0.0, 0.6)
			bi += 1
		elif mi.name.to_lower().contains("corner"):
			mi.material_override = wood_dk
		else:
			mi.material_override = wood
	_add_collider(model, Vector3(0.97, 1.95, 0.36), Vector3(0.008, 0.975, 0.0))

func _add_cupboard(pos: Vector3, rot_y: float, model_scale := 0.6) -> void:
	var model := _spawn_single(FAB_CUPBOARD, "cube_002", pos, rot_y, model_scale)
	model.name = "Cupboard"
	var wood := _mat(Color(0.30, 0.19, 0.10), 0.03, 0.5)
	for c in model.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = wood
	_add_collider(self, Vector3(0.9 * model_scale, 1.7 * model_scale, 0.6 * model_scale), pos + Vector3(0, 0.85 * model_scale, 0))

func _add_file_cabinet(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var metal := Color(0.29, 0.30, 0.33)
	var metal_dark := Color(0.18, 0.19, 0.21)
	var metal_lt := Color(0.38, 0.39, 0.42)
	_mesh(root, Vector3(0.62, 1.32, 0.52), Vector3(0, 0.68, 0), metal, 0.55, 0.38)
	_mesh(root, Vector3(0.66, 0.035, 0.56), Vector3(0, 1.355, 0), metal_lt, 0.65, 0.32)
	_mesh(root, Vector3(0.58, 0.06, 0.48), Vector3(0, 0.035, 0), metal_dark, 0.3, 0.5)
	for i in range(3):
		var y := 1.16 - i * 0.375
		_mesh(root, Vector3(0.56, 0.34, 0.022), Vector3(0, y, 0.272), metal_lt, 0.5, 0.34)
		_mesh(root, Vector3(0.22, 0.025, 0.030), Vector3(0, y + 0.075, 0.290), Color(0.72, 0.73, 0.75), 0.85, 0.25)
		_mesh(root, Vector3(0.12, 0.045, 0.006), Vector3(0, y - 0.085, 0.286), Color(0.88, 0.87, 0.78), 0.1, 0.4)
		_mesh(root, Vector3(0.08, 0.020, 0.004), Vector3(0, y - 0.088, 0.290), Color(0.20, 0.20, 0.22), 0.0, 0.5)
	_cyl(root, 0.022, 0.012, Vector3(0.235, 0.90, 0.286), Color(0.55, 0.56, 0.58), PI * 0.5)
	# neat book stack + small plant on top (no overlapping/flickering faces)
	_spawn_model(MODEL_BOOK_STACK, root, Vector3(-0.10, 1.373, 0.0), 12.0, 1.0)
	_spawn_model(MODEL_PLANT, root, Vector3(0.20, 1.373, 0.04), 35.0, 0.24)
	_add_collider(root, Vector3(0.66, 1.38, 0.56), Vector3(0, 0.69, 0))

func _add_art_frame(pos: Vector3, rot_y: float, width: float, height: float, style := 0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var frame := Color(0.10, 0.10, 0.12)
	_mesh(root, Vector3(width + 0.08, height + 0.08, 0.035), Vector3(0, 0, 0), frame, 0.35, 0.42)
	_mesh(root, Vector3(width, height, 0.015), Vector3(0, 0, 0.022), Color(0.86, 0.85, 0.80), 0.0, 0.5)
	var cols := [Color(0.16, 0.28, 0.44), Color(0.58, 0.26, 0.18), Color(0.72, 0.58, 0.28), Color(0.22, 0.42, 0.36)]
	for i in range(4):
		var w := width * (0.22 + 0.10 * ((i + style) % 3))
		var h := height * (0.30 + 0.13 * ((i * 2 + style) % 4))
		var ox := -width * 0.28 + (i % 2) * width * 0.36
		var oy := -height * 0.25 + (i / 2) * height * 0.34
		var mm := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(w, h, 0.004)
		mm.mesh = pm
		mm.position = Vector3(ox, oy, 0.028)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = cols[(i + style) % cols.size()]
		mat.roughness = 0.85
		mm.material_override = mat
		root.add_child(mm)

func _add_player_office() -> void:
	# rug
	_mesh(self, Vector3(3.9, 0.012, 3.1), Vector3(0.8, 0.009, -6.05), Color(0.16, 0.20, 0.29), 0.0, 0.95)
	_mesh(self, Vector3(3.6, 0.004, 2.8), Vector3(0.8, 0.017, -6.05), Color(0.22, 0.27, 0.37), 0.0, 0.92)
	# dark accent wall with wooden slats
	_box(Vector3(3.4, 2.25, 0.035), Vector3(0.8, 1.26, -7.945), Color(0.075, 0.09, 0.12), 0.1, 0.85)
	for i in range(14):
		_mesh(self, Vector3(0.074, 2.12, 0.038), Vector3(-0.72 + i * 0.222, 1.24, -7.915), Color(0.23, 0.155, 0.095).lightened((i % 3) * 0.025), 0.0, 0.5)
	# executive desk facing the room, dual monitors
	_add_boss_desk(Vector3(0.8, 0.019, -7.12), 0.0, true)
	_add_chair(Vector3(0.8, 0.019, -5.77), 180.0)

func _build_city() -> void:
	if tex_city_panorama:
		# the realistic baked skyline (rendered in Blender) replaces the old
		# blocky procedural boxes and the distant photoscanned ring
		_add_moon_glow()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in range(46):
		var x := rng.randf_range(46.0, 122.0)
		var z := rng.randf_range(-76.0, 76.0)
		_add_building(Vector3(x, -CITY_DROP, z), rng)
	for i in range(30):
		var x := rng.randf_range(-46.0, 46.0)
		var z := rng.randf_range(42.0, 122.0)
		_add_building(Vector3(x, -CITY_DROP, z), rng)
	for i in range(16):
		var x := rng.randf_range(26.0, 40.0)
		var z := rng.randf_range(-40.0, 40.0)
		_add_building(Vector3(x, -CITY_DROP, z), rng, true)

	_flush_city()
	_add_la_city_backdrop()
	_add_starfield()
	_add_moon_glow()

func _add_la_city_backdrop() -> void:
	# LA Night City (Fab) placed far outside the windows as a detailed panorama
	# (only used as a fallback when the baked panorama texture is unavailable)
	var city_scene: PackedScene = load(CITY_BACKDROP_PATH)
	if city_scene == null:
		return
	var spots := [
		[Vector3(0.0, -CITY_DROP + 2.0, 150.0), 0.0, 6.5],
		[Vector3(150.0, -CITY_DROP + 2.0, 0.0), -90.0, 6.5],
		[Vector3(0.0, -CITY_DROP + 2.0, -150.0), 180.0, 6.5],
		[Vector3(-150.0, -CITY_DROP + 2.0, 0.0), 90.0, 6.5],
	]
	for sp in spots:
		var n := _spawn_model(city_scene, self, sp[0], sp[1], sp[2])
		n.name = "LACityPanorama"
		_unshade_tree(n)

func _unshade_tree(n: Node) -> void:
	for c in n.get_children():
		_unshade_tree(c)
	if n is MeshInstance3D and n.mesh:
		var mi := n as MeshInstance3D
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var src = mi.mesh.surface_get_material(0)
		if src is StandardMaterial3D and (src as StandardMaterial3D).albedo_texture:
			m.albedo_texture = (src as StandardMaterial3D).albedo_texture
		else:
			m.albedo_color = Color(0.30, 0.34, 0.45)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add_starfield() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515151
	var quads := QuadMesh.new()
	quads.size = Vector2(0.55, 0.55)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quads
	var xf: Array[Transform3D] = []
	for i in range(220):
		var a := rng.randf_range(0.0, TAU)
		var el := rng.randf_range(0.12, 0.95)
		var rad := 300.0
		var y := sin(el) * rad
		var horiz := cos(el) * rad
		xf.append(Transform3D(Basis(), Vector3(cos(a) * horiz, y + 187.0, sin(a) * horiz)))
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_color = Color(0.92, 0.95, 1.0, 0.9)
	sm.emission_enabled = true
	sm.emission = Color(0.8, 0.88, 1.0)
	sm.emission_energy_multiplier = 1.4
	mmi.material_override = sm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _add_moon_glow() -> void:
	for entry in [[4.4, Color(0.65, 0.72, 0.92, 0.10)], [3.4, Color(0.78, 0.82, 0.95, 0.16)]]:
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = entry[0]
		s.height = entry[0] * 2.0
		m.mesh = s
		m.position = Vector3(-58, 34, 108)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = entry[1]
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

func _make_panorama_texture() -> ImageTexture:
	var w := 2048
	var h := 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 881122
	# atmospheric glow above the distant horizon
	for y in range(238, h):
		var t := float(y - 238) / float(h - 238)
		img.fill_rect(Rect2i(0, y, w, 1), Color(0.10 + 0.10 * t, 0.14 + 0.08 * t, 0.24 + 0.06 * t, 0.20 + 0.50 * t))
	for i in range(10):
		var yy := 300 + i * 4
		img.fill_rect(Rect2i(0, yy, w, 2), Color(0.55, 0.46, 0.40, 0.020 + i * 0.006))
	_pano_layer(img, rng, Color(0.19, 0.24, 0.35, 0.90), 55, 135, false)
	_pano_layer(img, rng, Color(0.10, 0.14, 0.23, 0.97), 80, 195, true)
	_pano_layer(img, rng, Color(0.035, 0.050, 0.085, 1.0), 70, 175, true)
	# a few landmark spires and crane silhouettes
	for i in range(9):
		var x := rng.randi_range(40, w - 40)
		var top := rng.randi_range(55, 170)
		img.fill_rect(Rect2i(x, top, 2, 512 - top), Color(0.035, 0.05, 0.075, 1.0))
		img.fill_rect(Rect2i(x - 10, top + 18, 22, 2), Color(0.035, 0.05, 0.075, 1.0))
		img.fill_rect(Rect2i(x - 8, top + 18, 1, 14), Color(0.035, 0.05, 0.075, 1.0))
		img.fill_rect(Rect2i(x + 8, top + 18, 1, 14), Color(0.035, 0.05, 0.075, 1.0))
		img.fill_rect(Rect2i(x, top - 2, 2, 2), Color(1.0, 0.25, 0.18, 1.0))
	return ImageTexture.create_from_image(img)

func _pano_layer(img: Image, rng: RandomNumberGenerator, col: Color, min_h: int, max_h: int, windows: bool) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var warm := [Color(1.0, 0.86, 0.56, 0.9), Color(0.68, 0.84, 1.0, 0.82), Color(1.0, 0.70, 0.40, 0.86)]
	var x := -rng.randi_range(0, 48)
	while x < w:
		var bw := rng.randi_range(14, 52)
		var bh := rng.randi_range(min_h, max_h)
		var top := h - bh
		img.fill_rect(Rect2i(x, top, bw, h - top), col)
		if rng.randf() < 0.24:
			var sh := rng.randi_range(5, 22)
			img.fill_rect(Rect2i(x + int(bw * 0.5), top - sh, 1, sh), col)
		if rng.randf() < 0.30:
			var ac := col.lightened(0.12)
			img.fill_rect(Rect2i(x + 1, top, bw - 2, 2), ac)
		if windows:
			var wy := top + 4
			while wy < h - 5:
				var wx := x + 3
				while wx < x + bw - 3:
					if rng.randf() < 0.18:
						img.fill_rect(Rect2i(wx, wy, 2, 3), warm[rng.randi() % warm.size()])
					wx += rng.randi_range(5, 8)
				wy += rng.randi_range(5, 8)
		x += bw + rng.randi_range(1, 7)

func _build_exterior() -> void:
	var facade_col := Color(0.10, 0.11, 0.14)
	_box_mat(Vector3(ROOM_W + 1.6, CITY_DROP, ROOM_D + 1.6), Vector3(0, -0.5 - CITY_DROP * 0.5, 0), _mat(facade_col, 0.2, 0.8))
	var band := _mat(Color(0.20, 0.22, 0.26), 0.5, 0.55)
	for i in range(4):
		var y := -1.7 - i * 3.0
		_box_mat(Vector3(ROOM_W + 1.8, 0.16, 0.10), Vector3(0, y, ROOM_D * 0.5 + 0.84), band)
		_box_mat(Vector3(0.10, 0.16, ROOM_D + 1.8), Vector3(ROOM_W * 0.5 + 0.84, y, 0), band)
	if tex_city_windows:
		for face in [0, 1]:
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex_city_windows
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(0.72, 0.78, 0.9)
			mat.uv1_scale = Vector3(5.0, 4.0, 1.0)
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(ROOM_W if face == 0 else ROOM_D, CITY_DROP - 0.6)
			mi.mesh = pm
			if face == 0:
				mi.position = Vector3(0, -CITY_DROP * 0.5 + 0.1, ROOM_D * 0.5 + 0.81)
			else:
				mi.position = Vector3(ROOM_W * 0.5 + 0.81, -CITY_DROP * 0.5 + 0.1, 0)
				mi.rotation.y = deg_to_rad(-90.0)
			mi.material_override = mat
			add_child(mi)
	var road := _mat(Color(0.055, 0.06, 0.07), 0.0, 0.95)
	var lane := _mat(Color(0.85, 0.72, 0.35), 0.0, 0.5, Color(0.65, 0.52, 0.20))
	for rx in [-16.0, 16.0, 44.0, -44.0]:
		_box_mat(Vector3(3.6, 0.03, 170.0), Vector3(rx, -CITY_DROP + 0.02, 0), road)
	for rz in [-16.0, 16.0, 44.0, -44.0]:
		_box_mat(Vector3(170.0, 0.03, 3.6), Vector3(0, -CITY_DROP + 0.02, rz), road)
	var lane_tf: Array[Transform3D] = []
	for rz in [-16.0, 16.0, 44.0, -44.0]:
		for i in range(-14, 15, 2):
			lane_tf.append(Transform3D(Basis(), Vector3(i * 3.1, -CITY_DROP + 0.04, rz)))
	for rx in [-16.0, 16.0, 44.0, -44.0]:
		for i in range(-14, 15, 2):
			lane_tf.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(rx, -CITY_DROP + 0.04, i * 3.1)))
	_multimesh(BoxMesh.new(), Vector3(0.12, 0.02, 1.4), lane_tf, lane)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99331
	var cars: Array[Transform3D] = []
	var car_lights: Array[Transform3D] = []
	for i in range(70):
		var along_x := rng.randf() < 0.55
		var road_x: float = [-16.0, 16.0, 44.0, -44.0][rng.randi() % 4]
		var road_z: float = [-16.0, 16.0, 44.0, -44.0][rng.randi() % 4]
		var t := rng.randf_range(-70.0, 70.0)
		var px := t if along_x else road_x
		var pz := road_z if along_x else t
		var b := Basis(Vector3.UP, 0.0 if along_x else PI * 0.5)
		var pos := Vector3(px, -CITY_DROP + 0.14, pz)
		cars.append(Transform3D(b, pos))
		var off := b * Vector3(0.25, 0.0, 0.0)
		car_lights.append(Transform3D(b, pos + off))
	_multimesh(BoxMesh.new(), Vector3(0.5, 0.16, 0.28), cars, _mat(Color(0.05, 0.05, 0.06), 0.4, 0.5))
	_multimesh(BoxMesh.new(), Vector3(0.05, 0.04, 0.22), car_lights, _mat(Color(1.0, 0.95, 0.8), 0.0, 0.4, Color(1.0, 0.85, 0.55)))
	var moon := MeshInstance3D.new()
	var ms := SphereMesh.new()
	ms.radius = 2.6
	ms.height = 5.2
	moon.mesh = ms
	moon.position = Vector3(-58, 34, 108)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.96, 0.94, 0.86)
	moon.material_override = mm
	add_child(moon)

func _qcolor(c: Color) -> Color:
	return Color(snappedf(c.r, 0.08), snappedf(c.g, 0.08), snappedf(c.b, 0.08), 1.0)

func _city_box(size: Vector3, pos: Vector3, tex: Texture2D, tint: Color) -> void:
	var q := _qcolor(tint)
	var key := "none" if tex == null else "%d|%s" % [tex.get_instance_id(), q.to_html(false)]
	var batch = _city_batches.get(key)
	if batch == null:
		batch = {"tex": tex, "tint": q, "xf": [], "cd": []}
		_city_batches[key] = batch
	batch.xf.append(Transform3D(Basis.from_scale(size), pos))
	batch.cd.append(Color(maxf(0.08, size.x / 11.0), maxf(0.12, size.y / 24.0), 0.0, 1.0))

func _city_window_material(tex: Texture2D, tint: Color) -> ShaderMaterial:
	if _city_shader == null:
		_city_shader = Shader.new()
		_city_shader.code = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
varying vec2 v_uv;
void vertex() {
	v_uv = UV * INSTANCE_CUSTOM.xy;
}
void fragment() {
	ALBEDO = texture(tex, v_uv).rgb * tint.rgb;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _city_shader
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("tint", tint)
	return mat

func _flush_city() -> void:
	for key in _city_batches:
		var batch = _city_batches[key]
		var xforms: Array = batch.xf
		if xforms.is_empty():
			continue
		var bm := BoxMesh.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		var tex: Texture2D = batch.tex
		if tex:
			mm.use_custom_data = true
		mm.instance_count = xforms.size()
		var cds: Array = batch.cd
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			if tex:
				mm.set_instance_custom_data(i, cds[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if tex:
			mmi.material_override = _city_window_material(tex, batch.tint)
		else:
			mmi.material_override = _mat(batch.tint, 0.2, 0.7)
		add_child(mmi)
	# facade floor bands (single batch, adds depth to the skyline)
	if not _city_bands.is_empty():
		var unit := BoxMesh.new()
		unit.size = Vector3.ONE
		var bmm := MultiMesh.new()
		bmm.transform_format = MultiMesh.TRANSFORM_3D
		bmm.mesh = unit
		bmm.instance_count = _city_bands.size()
		for i in _city_bands.size():
			bmm.set_instance_transform(i, _city_bands[i])
		var bmmi := MultiMeshInstance3D.new()
		bmmi.multimesh = bmm
		bmmi.material_override = _mat(Color(0.075, 0.082, 0.10), 0.2, 0.7)
		bmmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bmmi)
	_city_batches.clear()
	_city_bands.clear()

func _add_building(base: Vector3, rng: RandomNumberGenerator, low := false) -> void:
	var w := rng.randf_range(3.5, 8.0)
	var d := rng.randf_range(3.5, 8.0)
	var r := Vector2(base.x, base.z).length()
	var h: float
	if low:
		h = rng.randf_range(4.0, 9.0)
	elif r < 40.0:
		h = rng.randf_range(5.0, 12.0)
	elif r < 70.0:
		h = rng.randf_range(10.0, 22.0)
	else:
		h = rng.randf_range(18.0, 44.0)
	if r > 42.0 and rng.randf() < 0.22:
		h += rng.randf_range(8.0, 18.0)

	var variant: Texture2D = null
	if tex_city_windows_variants.size() > 0:
		variant = tex_city_windows_variants[rng.randi() % tex_city_windows_variants.size()]
	var tint := Color(0.94, 0.96, 1.0)
	var tr := rng.randf()
	if tr < 0.25:
		tint = Color(1.04, 0.97, 0.90)
	elif tr < 0.45:
		tint = Color(0.88, 0.94, 1.05)
	tint *= rng.randf_range(0.85, 1.02)

	var top_y := 0.0
	var podium_h := 0.0
	if rng.randf() < 0.55:
		podium_h = rng.randf_range(2.4, 5.0)
		var pw := w + rng.randf_range(1.2, 2.6)
		var pd := d + rng.randf_range(1.2, 2.6)
		_city_box(Vector3(pw, podium_h, pd), base + Vector3(0, podium_h * 0.5, 0), variant, tint)
		top_y = podium_h

	var tower_h := maxf(h - top_y, 5.0)
	if rng.randf() < 0.45 and tower_h > 12.0:
		var h1 := tower_h * rng.randf_range(0.55, 0.72)
		var h2 := tower_h - h1
		_city_box(Vector3(w, h1, d), base + Vector3(0, top_y + h1 * 0.5, 0), variant, tint)
		var w2 := w * rng.randf_range(0.62, 0.82)
		var d2 := d * rng.randf_range(0.62, 0.82)
		_city_box(Vector3(w2, h2, d2), base + Vector3(0, top_y + h1 + h2 * 0.5, 0), variant, tint)
		top_y += tower_h
		w = w2
		d = d2
	else:
		_city_box(Vector3(w, tower_h, d), base + Vector3(0, top_y + tower_h * 0.5, 0), variant, tint)
		top_y += tower_h

	var top := top_y
	var lsize := Vector3(w + 0.3, 0.32, d + 0.3)
	_city_box(lsize, base + Vector3(0, top + 0.16, 0), null, Color(0.10, 0.11, 0.14))
	top += 0.32

	if rng.randf() < 0.7:
		var asize := Vector3(rng.randf_range(0.8, 1.6), rng.randf_range(0.5, 1.1), rng.randf_range(0.8, 1.6))
		_city_box(asize, base + Vector3(rng.randf_range(-w * 0.25, w * 0.25), top + asize.y * 0.5, rng.randf_range(-d * 0.25, d * 0.25)), null, Color(0.16, 0.17, 0.20))

	# facade floor bands for depth
	var by := 2.8
	while by < top - 1.0:
		if rng.randf() < 0.65:
			_city_bands.append(Transform3D(Basis.from_scale(Vector3(w + 0.16, 0.11, d + 0.16)), base + Vector3(0, by, 0)))
		by += rng.randf_range(2.4, 3.6)

	# vertical corner mullions on the nearer buildings
	if r < 62.0 and h > 8.0:
		for cx2 in [-w * 0.5 + 0.12, w * 0.5 - 0.12]:
			_city_bands.append(Transform3D(Basis.from_scale(Vector3(0.14, top - 1.2, 0.14)), base + Vector3(cx2, top * 0.5, -d * 0.5 + 0.10)))

	# detailed rooftop props (Blender models)
	if r < 78.0 and h > 9.0:
		var ox := rng.randf_range(-w * 0.26, w * 0.26)
		var oz := rng.randf_range(-d * 0.26, d * 0.26)
		var pr := rng.randf()
		if pr < 0.30:
			_spawn_model(MODEL_WATER_TOWER, self, base + Vector3(ox, top, oz), rng.randf_range(0.0, 360.0), rng.randf_range(0.75, 1.05))
		elif pr < 0.70:
			_spawn_model(MODEL_HVAC, self, base + Vector3(ox, top, oz), rng.randf_range(0.0, 360.0), rng.randf_range(0.9, 1.25))
	if r < 78.0 and h > 20.0 and rng.randf() < 0.55:
		_spawn_model(MODEL_ANTENNA, self, base + Vector3(rng.randf_range(-w * 0.25, w * 0.25), top, rng.randf_range(-d * 0.25, d * 0.25)), rng.randf_range(0.0, 360.0), rng.randf_range(1.0, 1.4))

	if h > 16.0 and rng.randf() < 0.45:
		var accent := Color(0.2, 0.85, 1.0)
		var pick := rng.randi() % 4
		if pick == 1:
			accent = Color(1.0, 0.25, 0.65)
		elif pick == 2:
			accent = Color(1.0, 0.62, 0.20)
		elif pick == 3:
			accent = Color(0.45, 0.55, 1.0)
		var nm := StandardMaterial3D.new()
		nm.albedo_color = accent
		nm.emission_enabled = true
		nm.emission = accent
		nm.emission_energy_multiplier = 1.8
		var sx := w * 0.5
		var sz := d * 0.5
		for corner in [Vector2(-sx, -sz), Vector2(sx, -sz)]:
			if rng.randf() < 0.6:
				var strip := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.09, maxf(1.0, top - podium_h - 0.6), 0.09)
				strip.mesh = sb
				strip.position = base + Vector3(corner.x, podium_h + (top - podium_h) * 0.5, corner.y)
				strip.material_override = nm
				add_child(strip)

	if h > 25.0:
		var ant := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.07
		cm.height = rng.randf_range(2.4, 5.0)
		ant.mesh = cm
		ant.position = Vector3(base.x + rng.randf_range(-0.8, 0.8), top + cm.height * 0.5, base.z + rng.randf_range(-0.8, 0.8))
		ant.material_override = _mat(Color(0.2, 0.2, 0.22), 0.6, 0.5)
		add_child(ant)
		var beacon := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.12
		sm.height = 0.24
		beacon.mesh = sm
		beacon.position = Vector3(ant.position.x, top + cm.height + 0.1, ant.position.z)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.8, 0.1, 0.1)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.15, 0.1)
		bmat.emission_energy_multiplier = 2.2
		beacon.material_override = bmat
		add_child(beacon)

# ------------------------------------------------------------------ builders
func _box(size: Vector3, pos: Vector3, color: Color, metallic := 0.0, roughness := 0.9, emission := Color(0, 0, 0)) -> StaticBody3D:
	return _box_mat(size, pos, _mat(color, metallic, roughness, emission))

func _box_mat(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	if mat == mat_wall:
		body.set_meta("surface","wall")
		body.add_to_group("cable_walls")
	elif mat == mat_carpet:
		body.set_meta("surface","floor")
	body.position = pos
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = mat
	if maxf(size.x, maxf(size.y, size.z)) < 0.18:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	if mat==mat_wall:
		col.add_to_group("radio_obstacles")
		col.set_meta("loss_db",14 if minf(size.x,size.z)>=0.2 else 10)
	body.add_child(col)
	add_child(body)
	return body

func _glass(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.80, 0.95, 0.06)
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.roughness = 0.12
	mesh.material_override = mat
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.add_to_group("radio_obstacles")
	col.set_meta("loss_db",3)
	body.add_child(col)
	add_child(body)

func _mesh(parent: Node3D, size: Vector3, pos: Vector3, color: Color, metallic := 0.0, roughness := 0.7, emission := Color(0, 0, 0)) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _mat(color, metallic, roughness, emission)
	if maxf(size.x, maxf(size.y, size.z)) < 0.18:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _cyl(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_x := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 16
	m.mesh = c
	m.position = pos
	m.rotation.x = rot_x
	m.material_override = _mat(color, 0.2, 0.6)
	if maxf(radius * 2.0, height) < 0.18:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m

func _limb(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var dir := b - a
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = maxf(0.001, dir.length())
	c.radial_segments = 12
	m.mesh = c
	m.position = (a + b) * 0.5
	m.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	m.material_override = _mat(color, 0.45, 0.45)
	parent.add_child(m)
	return m

func _add_collider(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)
	return body

func _multimesh(mesh: BoxMesh, size: Vector3, xforms: Array[Transform3D], mat: StandardMaterial3D) -> void:
	mesh.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)

func _add_room_sign(text: String, pos: Vector3, rot_y: float, width: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var h := width * 0.21
	_mesh(root, Vector3(width, h, 0.035), Vector3.ZERO, Color(0.045, 0.055, 0.075), 0.45, 0.45)
	_mesh(root, Vector3(width - 0.05, h - 0.045, 0.012), Vector3(0, 0, 0.022), Color(0.07, 0.11, 0.15), 0.0, 0.4, Color(0.03, 0.12, 0.16))
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 64
	lb.pixel_size = h * 0.62 / 64.0
	lb.position = Vector3(0, 0.005, 0.032)
	lb.modulate = Color(0.86, 0.98, 1.0)
	lb.outline_size = 6
	lb.outline_modulate = Color(0.02, 0.05, 0.07)
	root.add_child(lb)

func _add_nameplate(parent: Node3D, pos: Vector3, title: String) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_mesh(root, Vector3(0.34, 0.055, 0.12), Vector3(0, 0.0, 0), Color(0.16, 0.13, 0.10), 0.3, 0.4)
	_mesh(root, Vector3(0.30, 0.036, 0.006), Vector3(0, 0.004, 0.062), Color(0.82, 0.76, 0.60), 0.2, 0.35)
	var lb := Label3D.new()
	lb.text = title
	lb.font_size = 48
	lb.pixel_size = 0.00055
	lb.position = Vector3(0, 0.004, 0.066)
	lb.modulate = Color(0.07, 0.06, 0.05)
	root.add_child(lb)

func _add_desk(pos: Vector3, rot_y: float, lamp := false) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)

	var hole := Vector3(-0.57,0.795,-0.29)
	DeskDetails.top(self,root,Vector3(1.75,0.06,0.88),Vector3(0,0.75,0),Color("7e5233"),hole)
	DeskDetails.top(self,root,Vector3(1.72,0.015,0.85),Vector3(0,0.7875,0),Color("663f24"),hole)
	_mesh(root, Vector3(1.79, 0.018, 0.022), Vector3(0, 0.735, 0.442), Color(0.26, 0.17, 0.10), 0.0, 0.5)
	_mesh(root, Vector3(0.012, 0.02, 0.86), Vector3(0.883, 0.735, 0), Color(0.30, 0.19, 0.11), 0.0, 0.5)
	_mesh(root,Vector3(0.90,0.028,0.24),Vector3(0.06,0.702,-0.20),Color("202934"))
	_add_collider(root,Vector3(0.5,0.62,0.6),Vector3(0.5,0.31,0.02))
	for lx in [-0.8, 0.8]:
		for lz in [-0.38, 0.38]:
			_mesh(root, Vector3(0.06, 0.75, 0.06), Vector3(lx, 0.375, lz), Color(0.13, 0.13, 0.15), 0.5, 0.5)
	_mesh(root, Vector3(1.6, 0.4, 0.04), Vector3(0, 0.45, -0.4), Color(0.28, 0.20, 0.13), 0.0, 0.6)
	_mesh(root, Vector3(0.5, 0.62, 0.6), Vector3(0.5, 0.31, 0.02), Color(0.30, 0.22, 0.15), 0.1, 0.6)
	for i in range(2):
		_mesh(root, Vector3(0.44, 0.24, 0.02), Vector3(0.5, 0.42 - i * 0.28, 0.325), Color(0.36, 0.27, 0.18), 0.1, 0.5)
		_mesh(root, Vector3(0.14, 0.02, 0.03), Vector3(0.5, 0.42 - i * 0.28, 0.34), Color(0.7, 0.7, 0.72), 0.6, 0.3)

	_desk_slot(root,"monitor",Vector3(0,0.795,-0.2))
	_mon_var += 1
	_add_input_devices(root,hole,false,"pc_dt4" if _mon_var==1 else "pc_hv4")
	if lamp:
		_add_lamp(root, Vector3(0.62, 0.79, -0.28))


func _desk_slot(parent: Node3D, type: String, pos: Vector3) -> DeskSlot:
	var slot := DeskSlot.new()
	slot.position = pos
	slot.device_type = type
	parent.add_child(slot)
	return slot

func _add_input_devices(parent: Node3D, hole: Vector3, executive: bool, pc_id: String) -> Node3D:
	var pos := Vector3(0,hole.y,0.14 if executive else 0.13)
	DeskDetails.rim(parent,hole)
	DeskDetails.accessories(parent,hole.y,executive)
	_mesh(parent, Vector3(0.60,0.004,0.24),pos + Vector3(0.045,0.002,0),Color("172332"),0.0,0.93)
	_mesh(parent, Vector3(0.60,0.001,0.003),pos + Vector3(0.045,0.004,0.117),Color("38aaa3"))
	var keys := _desk_slot(parent,"keyboard",pos + Vector3(-0.035,0.004,0))
	var mouse := _desk_slot(parent,"mouse",pos + Vector3(0.235,0.004,0.01))
	var tower := DeviceFactory.make(pc_id)
	tower.rotation.z = -PI/2
	tower.position = Vector3(hole.x-0.065,0.208,0.25 if executive else 0.13)
	parent.add_child(tower)
	tower.set_meta("host_label", "PC %02d · %s" % [get_tree().get_nodes_in_group("kvm_hosts").size()+1, Hardware.PC.CASES[pc_id].label])
	tower.add_to_group("kvm_hosts")
	# Existing office workstations provide the first way to prepare installation media.
	var system := "fen" if pc_id.begins_with("pc_dt") else "luna"
	tower.install_into("nic","wifi_pcie")
	preload("res://scripts/os_media.gd").format_disk(tower.medium("nvme"),system,"office-%02d" % get_tree().get_nodes_in_group("kvm_hosts").size(),"technik")
	tower.set_loose_context(true)
	tower.set_interactive(true)
	var rear := tower.position + Vector3(0.003,0.114,-0.199)
	keys.cable = DeskDetails.keyboard_lead(parent,keys.position+Vector3(0,0.006,-0.066),hole,rear)
	var receiver := _desk_slot(parent,"receiver",tower.position+Vector3(-0.068,0.151,0.207))
	mouse.receiver = receiver
	receiver.paired_mouse = mouse
	tower.station_receiver = receiver
	tower.station_keys = keys
	keys.keyboard_host = tower
	receiver.tower = tower
	tower.install_into("usb2","receiver")
	return tower

func _start_player_workstation() -> void:
	var desk := player_pc.get_parent()
	var monitors := desk.get_children().filter(func(node):return node.is_in_group("desk_slots") and node.device_type=="monitor")
	monitors.sort_custom(func(a,b):return a.position.x<b.position.x)
	# Mount the outlets on the inner face of the desk's back panel.
	var outlets := []
	for x in [-0.47,-0.19]:
		var socket := SocketScript.new()
		socket.device_type = "power_socket"
		socket.position = Vector3(x,0.42,-0.495)
		desk.add_child(socket)
		outlets.append(socket)
	field.install_lead("cord_pc",outlets[0],player_pc)
	for i in monitors.size():
		field.install_lead("cord_pc",outlets[1],monitors[i])
		field.install_lead("hdmi" if i==0 else "vga",player_pc,monitors[i])
	player_pc.start_at_desktop()

func _add_lamp(root: Node3D, pos: Vector3) -> void:
	var model := _spawn_model(MODEL_LAMP, root, pos, -108.0, 1.0)
	model.name = "DeskLamp"
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 0.38, -0.20)
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 0.95
	l.omni_range = 3.1
	l.shadow_enabled = false
	root.add_child(l)

func _add_chair(pos: Vector3, rot_y: float) -> void:
	var model := _spawn_model(FAB_CHAIR, self, pos, rot_y + 90.0, 0.42)
	model.name = "OfficeChair"
	var fabric := _mat(Color(0.11, 0.11, 0.13), 0.05, 0.85)
	var metal := _mat(Color(0.16, 0.16, 0.18), 0.6, 0.4)
	for c in model.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var nm := mi.name.to_lower()
		mi.material_override = metal if ("cylinder" in nm or "cube" in nm or "circle" in nm or "leg" in nm) else fabric
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_collider(self, Vector3(0.71, 1.31, 0.71), pos + Vector3(0, 0.655, 0))

func _add_plant(pos: Vector3) -> void:
	var model := _spawn_model(MODEL_POT, self, pos, randf() * 360.0, 0.95)
	model.name = "PlantPotted"

func _add_clock(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var frame_col := Color(0.11, 0.12, 0.14)
	var face_col := Color(0.94, 0.94, 0.90)
	_mesh(root, Vector3(0.34, 0.34, 0.010), Vector3(0, 0, -0.060), Color(0.05, 0.05, 0.06), 0.3, 0.55)
	_mesh(root, Vector3(0.34, 0.34, 0.045), Vector3(0, 0, -0.035), frame_col, 0.45, 0.4)
	_cyl(root, 0.300, 0.064, Vector3(0, 0, 0.000), frame_col, PI * 0.5)
	_cyl(root, 0.282, 0.018, Vector3(0, 0, 0.030), Color(0.42, 0.43, 0.46), PI * 0.5)
	_cyl(root, 0.262, 0.014, Vector3(0, 0, 0.030), Color(0.72, 0.73, 0.75), PI * 0.5)
	_cyl(root, 0.258, 0.028, Vector3(0, 0, 0.041), face_col, PI * 0.5)
	for i in range(60):
		var a := TAU * float(i) / 60.0
		var major := i % 5 == 0
		var tick := _mesh(root, Vector3(0.007 if not major else 0.013, 0.020 if not major else 0.035, 0.004),
			Vector3(sin(a) * (0.222 if major else 0.230), cos(a) * (0.222 if major else 0.230), 0.060),
			Color(0.10, 0.10, 0.12), 0.2, 0.5)
		tick.rotation.z = -a
	_clock_hour_hand = Node3D.new()
	_clock_hour_hand.position = Vector3(0, 0, 0.068)
	root.add_child(_clock_hour_hand)
	_mesh(_clock_hour_hand, Vector3(0.020, 0.142, 0.009), Vector3(0, 0.071, 0), Color(0.06, 0.06, 0.08), 0.4, 0.35)
	_clock_minute_hand = Node3D.new()
	_clock_minute_hand.position = Vector3(0, 0, 0.074)
	root.add_child(_clock_minute_hand)
	_mesh(_clock_minute_hand, Vector3(0.014, 0.192, 0.008), Vector3(0, 0.096, 0), Color(0.06, 0.06, 0.08), 0.4, 0.35)
	_clock_second_hand = Node3D.new()
	_clock_second_hand.position = Vector3(0, 0, 0.080)
	root.add_child(_clock_second_hand)
	_mesh(_clock_second_hand, Vector3(0.006, 0.212, 0.005), Vector3(0, 0.084, 0), Color(0.74, 0.07, 0.07), 0.2, 0.4)
	_mesh(_clock_second_hand, Vector3(0.006, 0.052, 0.005), Vector3(0, -0.026, 0), Color(0.74, 0.07, 0.07), 0.2, 0.4)
	_cyl(root, 0.021, 0.022, Vector3(0, 0, 0.086), Color(0.18, 0.18, 0.20), PI * 0.5)
	_cyl(root, 0.008, 0.006, Vector3(0, 0, 0.096), Color(0.80, 0.81, 0.84), PI * 0.5)
	for sx in [-0.145, 0.145]:
		_cyl(root, 0.010, 0.006, Vector3(sx, 0.145, 0.020), Color(0.60, 0.61, 0.64), PI * 0.5)
	_update_clock(0.0)

func _update_clock(_delta: float) -> void:
	# panorama zmienia sie z pora dnia (dzien <-> noc) na podstawie godziny
	var day := _is_day_now()
	if day != _is_daytime:
		_is_daytime = day
		_refresh_panorama()
	if not is_instance_valid(_clock_minute_hand):
		return
	var t := Time.get_time_dict_from_system()
	var h: float = float(t.hour % 12)
	var m: float = float(t.minute)
	var s: float = float(t.second)
	_clock_hour_hand.rotation.z = -TAU * ((h + m / 60.0 + s / 3600.0) / 12.0)
	_clock_minute_hand.rotation.z = -TAU * ((m + s / 60.0) / 60.0)
	_clock_second_hand.rotation.z = -TAU * (s / 60.0)

func _is_day_now() -> bool:
	var h: int = int(Time.get_time_dict_from_system().hour)
	return h >= DAY_START_HOUR and h < DAY_END_HOUR

func _refresh_panorama() -> void:
	var tex := tex_city_panorama_day if (_is_daytime and tex_city_panorama_day) else tex_city_panorama_night
	if tex:
		tex_city_panorama = tex
		if is_instance_valid(_pano_mat):
			_pano_mat.panorama = tex
	if is_instance_valid(_env):
		_env.ambient_light_energy = 0.66 if _is_daytime else 0.44

func _add_trash(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := Color(0.22, 0.23, 0.25)
	_cyl(root, 0.185, 0.02, Vector3(0, 0.01, 0), Color(0.12, 0.12, 0.14))
	_cyl(root, 0.195, 0.50, Vector3(0, 0.27, 0), body)
	for i in range(8):
		var a := TAU * float(i) / 8.0
		_mesh(root, Vector3(0.012, 0.44, 0.012), Vector3(sin(a) * 0.190, 0.27, cos(a) * 0.190), Color(0.28, 0.29, 0.31), 0.3, 0.5)
	_cyl(root, 0.205, 0.045, Vector3(0, 0.53, 0), Color(0.13, 0.13, 0.15))
	_cyl(root, 0.175, 0.012, Vector3(0, 0.555, 0), Color(0.30, 0.31, 0.33))
	_mesh(root, Vector3(0.10, 0.02, 0.07), Vector3(0, 0.045, 0.225), Color(0.16, 0.16, 0.18), 0.3, 0.5)
	_mesh(root, Vector3(0.02, 0.16, 0.02), Vector3(0, 0.13, 0.208), Color(0.16, 0.16, 0.18), 0.3, 0.5)

func _add_extinguisher(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_add_collider(root,Vector3(0.24,0.70,0.22),Vector3(0,0.35,0))
	var red := Color(0.68, 0.07, 0.07)
	_cyl(root, 0.105, 0.02, Vector3(0, 0.01, 0), Color(0.10, 0.10, 0.11))
	_cyl(root, 0.095, 0.52, Vector3(0, 0.28, 0), red)
	_cyl(root, 0.098, 0.09, Vector3(0, 0.40, 0), Color(0.92, 0.92, 0.88))
	_cyl(root, 0.040, 0.10, Vector3(0, 0.60, 0), Color(0.10, 0.10, 0.11))
	_mesh(root, Vector3(0.11, 0.035, 0.07), Vector3(0, 0.665, 0), Color(0.12, 0.12, 0.13), 0.4, 0.4)
	_mesh(root, Vector3(0.13, 0.022, 0.035), Vector3(-0.02, 0.695, 0), Color(0.16, 0.16, 0.18), 0.5, 0.35)
	_cyl(root, 0.024, 0.035, Vector3(0.02, 0.66, 0.075), Color(0.80, 0.80, 0.76), PI * 0.5)
	_cyl(root, 0.010, 0.26, Vector3(0.115, 0.50, 0), Color(0.06, 0.06, 0.07))
	_mesh(root, Vector3(0.025, 0.10, 0.025), Vector3(0.115, 0.345, 0.01), Color(0.05, 0.05, 0.06), 0.2, 0.5)
	_mesh(root, Vector3(0.075, 0.09, 0.035), Vector3(0.115, 0.30, 0.035), Color(0.05, 0.05, 0.06), 0.2, 0.5)
	_mesh(root, Vector3(0.035, 0.22, 0.035), Vector3(-0.075, 0.30, 0.035), Color(0.24, 0.25, 0.27), 0.4, 0.5)

func _add_carton(pos: Vector3, size: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var m := _spawn_model(MODEL_BOX, root, Vector3.ZERO, 0.0, 1.0)
	m.scale = Vector3(size.x / 0.387, size.y / 0.342, size.z / 0.516)
	m.position.y = 0.1834 * (size.y / 0.342)
	_add_collider(root, size, Vector3(0, size.y * 0.5, 0))

# ----------------------------------------------------------------------- hud
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var cross := Label.new()
	_crosshair = cross
	cross.text = "+"
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.anchor_left = 0.5
	cross.anchor_top = 0.5
	cross.anchor_right = 0.5
	cross.anchor_bottom = 0.5
	cross.offset_left = -12
	cross.offset_top = -16
	cross.offset_right = 12
	cross.offset_bottom = 16
	_style(cross, 22, Color(1, 1, 1))
	root.add_child(cross)

	hud_prompt = Label.new()
	hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_prompt.anchor_left = 0.5
	hud_prompt.anchor_right = 0.5
	hud_prompt.anchor_top = 1.0
	hud_prompt.anchor_bottom = 1.0
	hud_prompt.offset_left = -340
	hud_prompt.offset_right = 340
	hud_prompt.offset_top = -116
	hud_prompt.offset_bottom = -56
	_style(hud_prompt, 20, Color(0.95, 0.98, 1.0))
	root.add_child(hud_prompt)

	hud_held = Label.new()
	hud_held.anchor_left = 0.0
	hud_held.anchor_top = 1.0
	hud_held.anchor_right = 0.0
	hud_held.anchor_bottom = 1.0
	hud_held.offset_left = 20
	hud_held.offset_top = -52
	hud_held.offset_right = 420
	hud_held.offset_bottom = -18
	_style(hud_held, 20, Color(1.0, 0.9, 0.55))
	root.add_child(hud_held)

	hud_hint = Label.new()
	hud_hint.anchor_left = 0.0
	hud_hint.anchor_top = 0.0
	hud_hint.anchor_right = 1.0
	hud_hint.anchor_bottom = 0.0
	hud_hint.offset_left = 18
	hud_hint.offset_top = 14
	hud_hint.offset_right = -18
	hud_hint.offset_bottom = 42
	_style(hud_hint, 16, Color(0.85, 0.9, 1.0))
	hud_hint.text = "WASD ruch  |  Shift bieg  |  E użyj  |  R zdejmij  |  Q odłóż  |  I plecak  |  X schowaj  |  C kucnij  |  F opcje  |  T złącza  |  B poradnik  |  Kółko zoom  |  Esc kursor"
	root.add_child(hud_hint)

	hud_msg = Label.new()
	hud_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_msg.anchor_left = 0.5
	hud_msg.anchor_right = 0.5
	hud_msg.anchor_top = 0.5
	hud_msg.anchor_bottom = 0.5
	hud_msg.offset_left = -400
	hud_msg.offset_right = 400
	hud_msg.offset_top = -150
	hud_msg.offset_bottom = -105
	_style(hud_msg, 24, Color(1.0, 0.95, 0.6))
	hud_msg.modulate.a = 0.0
	root.add_child(hud_msg)

	mount_panel = Panel.new()
	mount_panel.anchor_left = 1.0
	mount_panel.anchor_right = 1.0
	mount_panel.anchor_top = 0.0
	mount_panel.anchor_bottom = 0.0
	mount_panel.offset_left = -398
	mount_panel.offset_right = -16
	mount_panel.offset_top = 62
	mount_panel.offset_bottom = 372
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.03, 0.05, 0.08, 0.88)
	msb.border_color = Color(0.24, 0.74, 1.0, 0.95)
	msb.set_border_width_all(2)
	msb.set_corner_radius_all(10)
	mount_panel.add_theme_stylebox_override("panel", msb)
	mount_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mount_panel.visible = false
	root.add_child(mount_panel)

	mount_hud = Label.new()
	mount_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	mount_hud.offset_left = 20
	mount_hud.offset_top = 16
	mount_hud.offset_right = -18
	mount_hud.offset_bottom = -14
	mount_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mount_hud.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	mount_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style(mount_hud, 17, Color(0.9, 0.96, 1.0))
	mount_hud.add_theme_constant_override("line_spacing", 9)
	mount_panel.add_child(mount_hud)

	_update_held()

func _build_vignette() -> void:
	var tex := _try_load("res://assets/textures/vignette.png")
	if tex == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = Color(1, 1, 1, 0.55)
	layer.add_child(tr)

func _style(lbl: Label, font_size: int, color: Color) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))

# -------------------------------------------------------------------- player
func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = Vector3(2.0, 0.1, 6.4)
	if "--rackview" in OS.get_cmdline_user_args():
		player.position = Vector3(-6.2, 0.1, -3.7)
		player.rotation.y = 0.0
	elif "--deskview" in OS.get_cmdline_user_args():
		player.position = Vector3(-2.0, 0.1, 3.0)
		player.rotation.y = 0.0
	elif "--cityview" in OS.get_cmdline_user_args():
		player.position = Vector3(0.0, 0.1, 2.4)
		player.rotation.y = deg_to_rad(180.0)
	elif "--outside" in OS.get_cmdline_user_args():
		player.position = Vector3(14.0, 0.1, -6.0)
		player.rotation.y = deg_to_rad(-90.0)
	elif "--frontview" in OS.get_cmdline_user_args():
		player.position = Vector3(-6.0, 0.1, 4.2)
		player.rotation.y = deg_to_rad(180.0)
	elif "--bossview" in OS.get_cmdline_user_args():
		player.position = Vector3(5.0, 0.1, 6.6)
		player.rotation.y = deg_to_rad(-90.0)
	elif "--supplyview" in OS.get_cmdline_user_args():
		player.position = Vector3(-5.2, 0.1, -3.0)
		player.rotation.y = deg_to_rad(-32.0)
	elif "--slideview" in OS.get_cmdline_user_args():
		player.position = Vector3(-7.6, 0.1, -5.55)
		player.rotation.y = 0.0
	elif "--toolview" in OS.get_cmdline_user_args():
		player.position = Vector3(-5.6, 0.1, -4.5)
		player.rotation.y = deg_to_rad(137.0)
	elif "--railsshow" in OS.get_cmdline_user_args():
		player.position = Vector3(-7.6, 0.1, -5.5)
		player.rotation.y = 0.0
	elif "--railssupplyview" in OS.get_cmdline_user_args():
		player.position = Vector3(-4.55, 0.1, -3.35)
		player.rotation.y = deg_to_rad(52.0)
	elif "--racksideview" in OS.get_cmdline_user_args():
		player.position = Vector3(-5.6, 0.1, -6.2)
		player.rotation.y = deg_to_rad(57.0)
	elif "--railclose" in OS.get_cmdline_user_args():
		player.position = Vector3(-7.6, 0.1, -6.0)
		player.rotation.y = 0.0
	elif "--earsview" in OS.get_cmdline_user_args():
		player.position = Vector3(-7.6, 0.1, -6.1)
		player.rotation.y = 0.0
	elif "--myoffice" in OS.get_cmdline_user_args():
		player.position = Vector3(0.8, 0.1, -4.9)
		player.rotation.y = 0.0
	elif "--storageview" in OS.get_cmdline_user_args():
		player.position = Vector3(-3.62, 0.1, 4.58)
		player.rotation.y = deg_to_rad(90.0)
	elif "--socketview" in OS.get_cmdline_user_args():
		player.position = Vector3(1.8, 0.1, -6.45)
		player.rotation.y = 0.0
	elif "--bookview" in OS.get_cmdline_user_args():
		player.position = Vector3(4.4, 0.1, 4.35)
		player.rotation.y = 0.0
	elif "--rackfront" in OS.get_cmdline_user_args():
		player.position = Vector3(-7.15, 0.1, -4.35)
		player.rotation.y = 0.0
	elif "--deskrow" in OS.get_cmdline_user_args():
		player.position = Vector3(-5.6, 0.1, 0.65)
		player.rotation.y = deg_to_rad(90.0)
	add_child(player)
	if "--deskview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-18.0)
	elif "--slideview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-12.0)
	elif "--toolview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-16.0)
	elif "--railsshow" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-6.0)
	elif "--railssupplyview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-18.0)
	elif "--racksideview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-10.0)
	elif "--railclose" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-28.0)
		player.cam.fov = 45.0
	elif "--earsview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-24.0)
		player.cam.fov = 45.0
	elif "--myoffice" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-7.0)
	elif "--storageview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-7.0)
		player.cam.fov = 82.0
	elif "--socketview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-15.0)
		player.cam.fov = 52.0
	elif "--bookview" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-6.0)
		player.cam.fov = 62.0
	elif "--rackfront" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-17.0)
	elif "--deskrow" in OS.get_cmdline_user_args():
		player.cam.rotation.x = deg_to_rad(-5.0)
	player.prompt_changed.connect(_on_prompt_changed)

# ---------------------------------------------------------------- gameplay
func reel_remaining(id: String) -> int:
	return reel_cm.get(id,Hardware.Kit.FULL_REEL_CM)

func use_cable(id: String,cm: int) -> bool:
	if not id.begins_with("reel") or cm<=0 or cm>reel_remaining(id): return false
	reel_cm[id] = reel_remaining(id)-cm
	if held_device==id:
		_clear_held_visual()
		_update_held()
	return true

func device_label(t: String) -> String:
	if t in Hardware.Kit.DUCTS and t==held_device: return Hardware.Kit.duct_label(t,held_media)
	if t.begins_with("reel"):
		return Hardware.label_of(t)+" · "+Hardware.Kit.distance_text(reel_remaining(t))
	if t in Hardware.CABLE_MBPS and t==held_device:
		return preload("res://scripts/port_map.gd").patch_label(t,held_media)
	if t=="printed_a4":
		return "Wydruk A4 · "+str(held_media.get("title",""))
	match t:
		"rails":
			return "Szyny montażowe"
		"lan_socket":
			return "Gniazdo LAN 2×RJ45"
		"side_panel":
			return _held_side_panel.title() if is_instance_valid(_held_side_panel) else "Panel szafy"
	return DeviceFactory.ServerUnitScript.label_of(t)

func install_held_side_panel(rack: Node) -> bool:
	var panel: Node3D = _held_side_panel
	if panel == null or not is_instance_valid(panel):
		held_device = ""
		_held_side_panel = null
		_update_held()
		return false
	if panel.get("_rack") != rack:
		_message("Ten panel pasuje do szafy, z której go zdjąłeś")
		return false
	panel.reinstall()
	held_device = ""
	_held_side_panel = null
	_update_held()
	_message("%s zamontowany w %s" % [panel.title(), rack.rack_name])
	return true

func place_server_on_bench(bench: Node) -> bool:
	if bench == null or not is_instance_valid(bench):
		return false
	if is_instance_valid(bench.get("placed_server")):
		_message("Stół roboczy jest już zajęty")
		return false
	if not Hardware.is_unit(held_device):
		return false
	var srv: Node3D = null
	if is_instance_valid(_held_server_node):
		srv = _held_server_node
		_held_server_node = null
		if srv.get_parent() != bench:
			srv.reparent(bench, false)
	else:
		srv = DeviceFactory.make(held_device)
		bench.add_child(srv)
	srv.visible = true
	srv.position = Vector3(0.0, 0.032, 0.0)
	srv.rotation = Vector3.ZERO
	if srv.has_method("set_interactive"):
		srv.set_interactive(true)
	if srv.has_method("set_loose_context"):
		srv.set_loose_context(false)
	bench.placed_server = srv
	held_device = ""
	_update_held()
	_message("%s na stole roboczym — [E] rozpocznij serwis" % device_label(srv.case_id))
	return true

func take_bench_server(bench: Node) -> bool:
	if bench == null or not is_instance_valid(bench):
		return false
	var srv = bench.get("placed_server")
	if srv == null or not is_instance_valid(srv):
		return false
	if held_device != "":
		_message("Najpierw odłóż trzymane (Q)")
		return false
	if srv.loose_part_hint() != "":
		_message(srv.loose_part_hint())
		return false
	if srv.is_lid_open():
		if srv._lid_detached:
			if not srv.service_attach_lid():
				return false
		elif not srv.set_lid(false):
			return false
	bench.placed_server = null
	_carry_server(srv)
	_message("Zabrano sprzęt ze stołu roboczego")
	return true

func _carry_server(srv: Node3D) -> void:
	srv.reparent(self, false)
	srv.visible = false
	srv.position = Vector3(0, -5, 0)
	srv.rotation = Vector3.ZERO
	if srv.has_method("set_interactive"):
		srv.set_interactive(false)
	if srv.has_method("set_loose_context"):
		srv.set_loose_context(false)
	_held_server_node = srv
	held_device = srv.case_id
	_update_held()

func spawn_bench_part(t: String, bench: Node, media := {}) -> bool:
	if bench == null or not is_instance_valid(bench):
		return false
	var spot: Vector3 = bench.next_part_spot(t)
	if spot == Vector3.INF:
		_message("Brak miejsca na stole roboczym")
		return false
	var p = PickupScript.new()
	p.device_type = t
	p.set_meta("medium",media)
	var large: bool = spot == bench.to_global(bench.BOARD_SPOT)
	p.bench_area = (bench.GRID * (2 if large else 1)) - Vector2(0.012, 0.012)
	p.position = spot
	p.rotation.y = 0.0
	add_child(p)
	bench.register_part(p)
	return true

func place_component_on_bench(bench: Node) -> bool:
	if not Hardware.is_part(held_device):
		return false
	if not spawn_bench_part(held_device, bench, held_media):
		return false
	var t := held_device
	held_device = ""
	_update_held()
	_message("Położono na stole: %s" % device_label(t))
	return true

func enter_service_mode(server: Node3D) -> bool:
	if held_device != "":
		_message("Najpierw odłóż trzymaną część na blat")
		return false
	if service_active or is_instance_valid(service_server) or mount_active or not is_instance_valid(server):
		return false
	if _service_bench == null or not is_instance_valid(_service_bench) or _service_bench.get("placed_server") != server:
		return false
	service_active = true
	service_server = server
	_svc_saved_pos = player.position
	_svc_saved_rot = player.rotation.y
	_svc_saved_pitch = player.cam.rotation.x
	_svc_saved_cam_rot = player.cam.rotation
	_svc_saved_fov = player.cam.fov
	_svc_saved_server_rot = server.rotation.y
	_svc_front = false
	_svc_rear = false
	_svc_cam_fov = 50.0
	_svc_cam_fov_target = 50.0
	_svc_orbit_yaw = 0.0
	_svc_orbit_pitch = deg_to_rad(74.0 if server.case_id == "server_gpu" or server.case_id in Hardware.PC.CASES else 58.0)
	_svc_orbit_dist = 0.76 if server.case_id in Hardware.PC.CASES else 0.95
	_svc_rmb_active = false
	_svc_rmb_moved = 0.0
	player.input_locked = true
	player.velocity = Vector3.ZERO
	if is_instance_valid(hud_prompt):
		hud_prompt.text = ""
	# pokrywa zdjeta calkowicie i odlozona obok na stole
	if server.has_method("service_detach_lid") and not bool(server.get("_lid_detached")):
		server.service_detach_lid()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	player.cam.fov = _svc_cam_fov
	_service_apply_camera()
	hud_msg.modulate.a = 0.0
	for item in [hud_hint, hud_held, hud_msg, _crosshair, mount_panel]:
		item.hide()
	if not is_instance_valid(service_panel):
		service_panel = ServiceMenu.new()
		hud_hint.get_parent().add_child(service_panel)
		service_panel.tool_requested.connect(_service_bench.tools.interact.bind(player))
		service_panel.pick_requested.connect(_service_pickup_ghost_from_bench)
		service_panel.remove_requested.connect(_service_remove_to_bench)
		service_panel.put_requested.connect(_service_put_held_on_bench)
		service_panel.lid_requested.connect(_service_toggle_lid)
		service_panel.view_requested.connect(_service_toggle_view)
		service_panel.slot_requested.connect(_service_place_ghost_at)
	service_panel.show()
	_update_service_hud()
	return true

func exit_service_mode() -> void:
	if not service_active:
		return
	if service_held_from_slot != "":
		if not _service_put_held_on_bench():
			_message("Brak miejsca na stole. Kliknij PPM, aby cofnąć demontaż.")
			return
	elif service_held_type != "":
		_service_reset_held(true)
	if _service_to_bench:
		service_server.set_slot_screw(service_unscrew_slot, _service_original_screw)
	_service_to_bench = false
	service_screw_slot = ""
	service_unscrew_slot = ""
	_service_clear_ghost_visual()
	service_panel.hide()
	service_active = false
	_svc_rmb_active = false
	if service_server != null and is_instance_valid(service_server):
		service_server.rotation.y = _svc_saved_server_rot
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", _svc_saved_pos, 0.45)
	tw.parallel().tween_property(player, "rotation:y", _svc_saved_rot, 0.45)
	tw.parallel().tween_property(player.cam, "rotation", _svc_saved_cam_rot, 0.45)
	tw.parallel().tween_property(player.cam, "fov", _svc_saved_fov, 0.45)
	tw.tween_callback(_end_service_mode)

func _service_toggle_view() -> void:
	if not service_active or _service_to_bench:
		return
	if Hardware.kind(service_held_type)=="usb" and service_server.case_id in Hardware.PC.CASES:
		_service_set_front(true,not _svc_rear)
	elif _svc_front and not _svc_rear and service_server.case_id in Hardware.PC.CASES:
		_service_set_front(true, true)
	else:
		_service_set_front(not _svc_front)
	_update_service_hud()


func _service_set_front(front: bool, rear := false) -> void:
	if front == _svc_front and rear == _svc_rear:
		return
	if not _svc_front:
		_svc_interior_rot = service_server.rotation.y
	_svc_front = front
	_svc_rear = rear
	if front:
		service_server.rotation.y = PI if rear else 0.0
	else:
		service_server.rotation.y = _svc_interior_rot
	_svc_cam_fov = 50.0
	_svc_cam_fov_target = 50.0
	player.cam.fov = _svc_cam_fov
	_service_apply_camera()


func _service_apply_camera() -> void:
	if not is_instance_valid(service_server) or not is_instance_valid(player) or not is_instance_valid(player.cam):
		return
	var target: Vector3 = service_server.global_position + Vector3(0.0, service_server.height * 0.5 - 0.01, 0.025)
	var pitch: float = clampf(_svc_orbit_pitch, deg_to_rad(10.0), deg_to_rad(84.0))
	var yaw: float = _svc_orbit_yaw
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var eye: Vector3 = target + dir * _svc_orbit_dist
	if _svc_front:
		# Frame the handles between the two inventory columns, including on narrow screens.
		var screen := get_viewport().get_visible_rect().size
		var distance := 0.54 * screen.y / maxf(180.0, screen.x - 560.0) / (2.0 * tan(deg_to_rad(25.0)))
		target = service_server.to_global(Vector3(0, service_server.height * 0.5 + service_server.R2_CENTER_Y, -0.195 if _svc_rear else (0.195 if service_server.case_id in Hardware.PC.CASES else 0.318)))
		eye = target + Vector3(0, 0.045, maxf(0.39, distance))
	# Keep the orbit in front of the tool wall and the bins.
	eye.z = maxf(eye.z, _service_bench.global_position.z - 0.30)
	var cam_local_y: float = player.cam.position.y
	player.global_position = eye - Vector3(0.0, cam_local_y, 0.0)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.cam.look_at(target, Vector3.UP)

func _end_service_mode() -> void:
	if is_instance_valid(player):
		player.input_locked = false
		if is_instance_valid(player.ray):
			player.ray.enabled = true
	service_server = null
	for item in [hud_hint, hud_held, hud_msg, _crosshair]:
		item.show()
	if is_instance_valid(mount_panel):
		mount_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if is_instance_valid(hud_prompt):
		hud_prompt.text = ""

func _service_spawn_ghost(t: String) -> void:
	_service_clear_ghost_visual()
	service_ghost = DeviceFactory.make_component(t)
	add_child(service_ghost)
	service_ghost.visible = false
	for mi in service_ghost.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m = mi.material_override
		if m != null:
			var nm: StandardMaterial3D = m.duplicate()
			nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			nm.albedo_color.a = 0.55
			mi.material_override = nm
	if _svc_highlight == null or not is_instance_valid(_svc_highlight):
		_svc_highlight = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		_svc_highlight.mesh = bm
		var hm := StandardMaterial3D.new()
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.albedo_color = Color(0.2, 1.0, 0.35, 0.35)
		hm.emission_enabled = true
		hm.emission = Color(0.2, 1.0, 0.35)
		_svc_highlight.material_override = hm
		add_child(_svc_highlight)
	_svc_highlight.visible = false

func _service_clear_ghost_visual() -> void:
	if is_instance_valid(service_ghost):
		service_ghost.queue_free()
	service_ghost = null
	service_ghost_slot = ""
	if is_instance_valid(_svc_driver):
		_svc_driver.visible = false
	if is_instance_valid(_svc_highlight):
		_svc_highlight.visible = false

func _service_reset_held(cancel_restore: bool) -> void:
	if cancel_restore and service_held_type != "":
		if service_held_from_slot != "" and is_instance_valid(service_server):
			service_server.install_into(service_held_from_slot, service_held_type, service_media)
			service_server.set_slot_screw(service_held_from_slot, service_held_from_screw)
			if _service_original_paste:
				service_server.apply_paste(service_held_from_slot)
		elif is_instance_valid(service_held_pickup):
			service_held_pickup.visible = true
			service_held_pickup.collision_layer = 1
	service_held_type = ""
	service_media = {}
	service_held_pickup = null
	service_held_from_slot = ""
	service_held_from_screw = 1.0
	_service_original_paste = false
	service_screw_slot = ""
	service_unscrew_slot = ""
	_service_clear_ghost_visual()
	_update_service_hud()

func _service_pickup_ghost_from_bench(pickup: Node) -> bool:
	if not service_active or _service_to_bench or not is_instance_valid(pickup):
		return false
	if not service_server.is_lid_open():
		_message("Zdejmij pokrywę obudowy")
		return false
	if service_held_type != "":
		_message("Najpierw umieść trzymaną część (klik) lub odłóż ją ([PPM])")
		return false
	service_screw_slot = ""
	service_unscrew_slot = ""
	_service_update_driver()
	service_held_type = str(pickup.get("device_type"))
	service_held_pickup = pickup
	service_media = pickup.get_meta("medium",{})
	service_held_from_slot = ""
	pickup.visible = false
	pickup.collision_layer = 0
	var kind := Hardware.kind(service_held_type)
	if kind == "usb" and service_server.case_id in Hardware.PC.CASES:
		var free: Array = service_server.candidate_slots(service_held_type)
		var rear := free.has("usb0") or free.has("usb1")
		if _svc_front and not _svc_rear and (free.has("usb2") or free.has("usb3")):
			rear = false
		_service_set_front(true,rear)
	elif Hardware.is_drive_part(service_held_type):
		_service_set_front(true)
	elif kind == "fan" and service_server.case_id == "server_gpu":
		var slots: Array = service_server.candidate_slots("fan")
		if not slots.is_empty() and not slots.any(func(slot): return slot.begins_with("intake") == _svc_front):
			_service_set_front(not _svc_front)
	else:
		_service_set_front(false)
	_service_spawn_ghost(service_held_type)
	_update_service_hud()
	if service_server.candidate_slots(service_held_type).is_empty():
		_message(service_server.install_block_reason(service_held_type))
	else:
		if kind in ["nic", "nvme_card", "nvme"]:
			_message("Wybierz gniazdo w obudowie lub na liście po prawej.")
		elif Hardware.is_drive_part(service_held_type):
			_message("Kliknij zatokę na przednim panelu  ·  " + device_label(service_held_type))
		else:
			_message("W ręku: %s — umieść nad właściwym gniazdem i kliknij" % device_label(service_held_type))
	return true

func _service_ray_collider(screen_pos: Vector2):
	if player == null or player.cam == null:
		return null
	var from: Vector3 = player.cam.project_ray_origin(screen_pos)
	var to: Vector3 = from + player.cam.project_ray_normal(screen_pos) * 3.0
	var params := PhysicsRayQueryParameters3D.create(from, to, 1)
	params.exclude = [player.get_rid()]
	var res: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(params)
	return res.get("collider", null)

func _service_hover_slot(screen_pos: Vector2) -> String:
	var col = _service_ray_collider(screen_pos)
	if col == null or service_server == null:
		return ""
	if col in service_server._all_parts:
		return str(col.slot_id)
	return ""

func _service_plane_point(screen_pos: Vector2) -> Vector3:
	var origin: Vector3 = player.cam.project_ray_origin(screen_pos)
	var dir: Vector3 = player.cam.project_ray_normal(screen_pos)
	var plane_y: float = service_server.global_position.y + 0.03
	if absf(dir.y) < 0.001:
		return origin
	var tt := (plane_y - origin.y) / dir.y
	return origin + dir * tt

func _service_ghost_origin(slot_id: String) -> Vector3:
	var local_pos: Vector3 = service_server._slots[slot_id].pos
	local_pos += service_server.component_offset(slot_id, service_held_type)
	var pos: Vector3 = service_server.to_global(local_pos)
	if slot_id.begins_with("bay"):
		# Preview the carrier just outside its handle, along the insertion axis.
		pos += service_server.global_basis.z * 0.048
	elif service_held_type == "paste":
		pos += Vector3(0.0, 0.008, 0.0)
	return pos

func _service_position_ghost_at_slot(slot_id: String) -> void:
	service_ghost_slot = slot_id
	if service_ghost == null:
		return
	service_ghost.visible = true
	service_ghost.rotation = service_server.rotation
	service_ghost.rotate_object_local(Vector3.BACK, service_server.component_rotation(slot_id))
	if slot_id in ["usb2","usb3"]:
		service_ghost.basis = service_server.basis * service_server._slots[slot_id].visual.basis
	service_ghost.scale.y = service_server.deck_scale if service_server.is_deck_slot(slot_id) else 1.0
	service_ghost.global_position = _service_ghost_origin(slot_id)
	var s: Dictionary = service_server._slots[slot_id]
	var hc: Vector3 = service_server.to_global(s.pos + s.hit_off + service_server.component_offset(slot_id, service_held_type))
	_svc_highlight.visible = true
	_svc_highlight.global_position = hc
	var margin := 0.001 if slot_id.begins_with("ram") or slot_id in service_server.M2_SLOTS else 0.02
	_svc_highlight.scale = s.hit_size + Vector3(margin, 0.004, 0.02)
	if slot_id.begins_with("bay"):
		_svc_highlight.scale = Vector3(0.105, 0.039, 0.018)
		_svc_highlight.global_position += service_server.global_basis.z * 0.052
	if slot_id.begins_with("gpu"):
		_svc_highlight.scale = Vector3(0.048, 0.114, Hardware.PARTS[service_held_type].length_mm * 0.001)
	var hm: StandardMaterial3D = _svc_highlight.material_override
	hm.albedo_color = Color(0.2, 1.0, 0.35, 0.35)
	hm.emission = Color(0.2, 1.0, 0.35)

func _service_ghost_update(screen_pos := Vector2(-1, -1)) -> void:
	if service_held_type == "" or service_ghost == null or service_server == null:
		return
	var mp: Vector2 = get_viewport().get_mouse_position() if screen_pos.x < 0.0 else screen_pos
	var candidates: Array = service_server.candidate_slots(service_held_type) if service_server.has_method("candidate_slots") else []
	if Hardware.kind(service_held_type)=="usb" and _svc_front:
		candidates = candidates.filter(func(id): return (id in ["usb0","usb1"])==_svc_rear)
	var hover := _service_hover_slot(mp)
	if Hardware.kind(service_held_type) == "cooler" and hover in service_server.CPU_COOLERS:
		hover = service_server.CPU_COOLERS[hover]
	var snapped := ""
	var drive_part := Hardware.is_drive_part(service_held_type)
	# Stacked bays require an exact hit. Never redirect a click to a different tray.
	if hover != "" and hover in candidates:
		snapped = hover
	elif drive_part or (_svc_front and service_held_type == "fan"):
		service_ghost_slot = ""
		service_ghost.visible = false
		_svc_highlight.visible = false
		if hover.begins_with("bay"):
			_message(service_server.bay_hint(hover))
		elif candidates.is_empty():
			_message(service_server.install_block_reason(service_held_type))
		else:
			_message("Kliknij pasującą zatokę na przednim panelu" if drive_part else "Wskaż wolne miejsce wentylatora")
		return
	else:
		var origin: Vector3 = player.cam.project_ray_origin(mp)
		var direction: Vector3 = player.cam.project_ray_normal(mp)
		var bestd := 1e9
		for sid in candidates:
			if sid.begins_with("intake"):
				continue
			var sp: Vector3 = service_server.to_global(service_server._slots[sid].pos + service_server._slots[sid].hit_off)
			var d := (sp - origin).cross(direction).length()
			var thr := 0.17 if sid == "motherboard" or sid.begins_with("gpu") else 0.10
			if d < thr and d < bestd:
				bestd = d
				snapped = sid
	if snapped != service_ghost_slot:
		if snapped == "":
			_message("Wskaż gniazdo dla części — " + device_label(service_held_type))
		elif service_server.missing_tool(snapped):
			_message(service_server.TOOL_HINT)
		else:
			_message("%s   →   %s      [LPM] Zamontuj" % [device_label(service_held_type), service_server.target_label(snapped)])
	if snapped != "":
		_service_position_ghost_at_slot(snapped)
	else:
		service_ghost_slot = ""
		var pt2 := _service_plane_point(mp)
		service_ghost.visible = true
		service_ghost.rotation = service_server.rotation
		service_ghost.scale.y = 1.0
		service_ghost.global_position = Vector3(pt2.x, service_server.global_position.y + 0.040, pt2.z)
		_svc_highlight.visible = true
		_svc_highlight.global_position = Vector3(pt2.x, service_server.global_position.y + 0.032, pt2.z)
		_svc_highlight.scale = Vector3(0.09, 0.004, 0.09)
		var hm2: StandardMaterial3D = _svc_highlight.material_override
		hm2.albedo_color = Color(1.0, 0.25, 0.2, 0.35)
		hm2.emission = Color(1.0, 0.25, 0.2)

func _service_place_ghost(screen_pos: Vector2) -> bool:
	if service_held_type == "":
		return false
	_service_ghost_update(screen_pos)
	if not service_server.is_lid_open():
		_message("Najpierw zdejmij pokrywę obudowy")
		return false
	if service_ghost_slot == "":
		var hovered := _service_hover_slot(screen_pos)
		if hovered.begins_with("bay"):
			_message(service_server.bay_hint(hovered))
		elif service_server.candidate_slots(service_held_type).is_empty():
			_message(service_server.install_block_reason(service_held_type))
		else:
			_message("Umieść część nad właściwym gniazdem")
		return false
	return _service_place_ghost_at(service_ghost_slot)

func _service_place_ghost_at(slot_id: String) -> bool:
	if not service_active or service_held_type == "" or not service_server.is_lid_open():
		return false
	var server = service_server
	var bench = _service_bench
	var t := service_held_type
	var pickup = service_held_pickup
	var from_slot := service_held_from_slot
	if t == "paste":
		if server.apply_paste(slot_id):
			if is_instance_valid(pickup):
				bench.unregister_part(pickup)
				pickup.queue_free()
			_service_reset_held(false)
			_message("Nałożono pastę termoprzewodzącą na CPU")
			return true
		_message(server.install_block_reason("paste"))
		return false
	if server.missing_tool(slot_id):
		_message(server.TOOL_HINT)
		return false
	if not server.install_into(slot_id, t, service_media):
		_message(server.install_block_reason(t))
		return false
	if slot_id.begins_with("bay"):
		var tray: Node3D = server._slots[slot_id].visual
		tray.position.z = 0.048
		tray.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(tray, "position:z", 0.0, 0.19)
	if from_slot == slot_id:
		server.set_slot_screw(slot_id, service_held_from_screw)
	if is_instance_valid(pickup):
		bench.unregister_part(pickup)
		pickup.queue_free()
	_service_reset_held(false)
	if server.needs_screws(slot_id):
		service_screw_slot = slot_id
		_message("Położono %s. Przytrzymaj [E] lub LPM, aby dokręcić 4 śruby." % device_label(t))
	else:
		_message("Zamontowano: %s" % device_label(t))
	return true

func _service_take_out_to_ghost(slot_id: String) -> bool:
	if service_held_type != "":
		_message("Najpierw umieść trzymaną część (klik) lub odłóż ją ([PPM])")
		return false
	var server = service_server
	var prev_screw := float(server._slots[slot_id].get("screw", 1.0))
	var had_paste: bool = server._slots[slot_id].paste
	var t: String = server.take_out(slot_id)
	if t == "":
		return false
	service_held_type = t
	service_media = server.ejected_media
	service_held_pickup = null
	service_held_from_slot = slot_id
	_service_original_paste = had_paste
	service_screw_slot = ""
	service_unscrew_slot = ""
	service_held_from_screw = prev_screw
	_service_spawn_ghost(t)
	_update_service_hud()
	_message("Wyjęto %s. [Q] odłóż na blat   ·   PPM cofnij" % device_label(t))
	return true

func _service_ensure_driver() -> void:
	if is_instance_valid(_svc_driver):
		return
	_svc_driver = Node3D.new()
	_svc_driver.name = "ServiceDriver"
	add_child(_svc_driver)
	_svc_driver_spin = Node3D.new()
	_svc_driver.add_child(_svc_driver_spin)
	var shaft := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 0.003
	scm.bottom_radius = 0.003
	scm.height = 0.055
	scm.radial_segments = 10
	shaft.mesh = scm
	shaft.position = Vector3(0, 0.028, 0)
	shaft.material_override = _mat(Color(0.62, 0.63, 0.66), 0.8, 0.3)
	_svc_driver_spin.add_child(shaft)
	var handle := MeshInstance3D.new()
	var hcm := CylinderMesh.new()
	hcm.top_radius = 0.011
	hcm.bottom_radius = 0.013
	hcm.height = 0.065
	hcm.radial_segments = 14
	handle.mesh = hcm
	handle.position = Vector3(0, 0.085, 0)
	handle.material_override = _mat(Color(0.85, 0.42, 0.10), 0.1, 0.5)
	_svc_driver_spin.add_child(handle)
	_svc_driver.visible = false

func _service_update_driver() -> void:
	var slot_id := service_screw_slot if service_screw_slot != "" else service_unscrew_slot
	if slot_id == "" or service_server == null or not is_instance_valid(service_server):
		if is_instance_valid(_svc_driver):
			_svc_driver.visible = false
		return
	_service_ensure_driver()
	var s: Dictionary = service_server._slots[slot_id]
	var prog := float(s.get("screw", 0.0))
	var pts: Array = service_server.screw_points(slot_id)
	var idx := clampi(int(prog * 4.0) if service_screw_slot != "" else ceili(prog * 4.0) - 1, 0, 3)
	var target: Vector3 = service_server.to_global(s.pos + pts[idx])
	_svc_driver.visible = true
	_svc_driver.rotation = Vector3(0.0, service_server.rotation.y, 0.0)
	_svc_driver.global_position = target + Vector3(0.0, 0.002, 0.0)
	var dir_sign := 1.0 if service_screw_slot != "" else -1.0
	_svc_driver_spin.rotation.y = dir_sign * prog * TAU * 6.0

func _service_screw_tick(delta: float) -> void:
	if not has_screwdriver:
		_message(service_server.TOOL_HINT)
		return
	if service_screw_slot != "":
		var cur := float(service_server._slots[service_screw_slot].get("screw", 0.0))
		var done: bool = service_server.set_slot_screw(service_screw_slot, cur + delta / 1.1)
		var pct := int(round(float(service_server._slots[service_screw_slot].get("screw", 0.0)) * 100.0))
		if pct != _svc_last_pct:
			_svc_last_pct = pct
			service_panel.status.text = "Przykręcanie   %d%%   ·   Przytrzymaj [E] lub LPM" % pct
		if done:
			var part_name := device_label(str(service_server._slots[service_screw_slot].comp))
			service_screw_slot = ""
			_svc_last_pct = -1
			_update_service_hud()
			_message("Przykręcono: %s" % part_name)
	elif service_unscrew_slot != "":
		var cur2 := float(service_server._slots[service_unscrew_slot].get("screw", 1.0)) - delta / 1.1
		service_server.set_slot_screw(service_unscrew_slot, maxf(cur2, 0.0))
		var pct2 := int(round(maxf(cur2, 0.0) * 100.0))
		if pct2 != _svc_last_pct:
			_svc_last_pct = pct2
			service_panel.status.text = "Odkręcanie   %d%%   ·   Przytrzymaj [E] lub LPM" % (100 - pct2)
		if cur2 <= 0.0:
			var sid := service_unscrew_slot
			service_unscrew_slot = ""
			_svc_last_pct = -1
			var transfer := _service_to_bench
			_service_to_bench = false
			if _service_take_out_to_ghost(sid) and transfer:
				_service_put_held_on_bench()
	_service_update_driver()

func _service_process(delta: float) -> void:
	if not service_active:
		return
	if is_instance_valid(service_server) and not _svc_front:
		var rot_speed := 1.8
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			service_server.rotate_y(rot_speed * delta)
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			service_server.rotate_y(-rot_speed * delta)
	_service_apply_camera()
	if is_instance_valid(player) and is_instance_valid(player.cam):
		_svc_cam_fov = lerp(_svc_cam_fov, _svc_cam_fov_target, 6.0 * delta)
		player.cam.fov = _svc_cam_fov
	if service_held_type != "":
		_service_ghost_update()
	var mouse_held := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null
	var holding := mouse_held or Input.is_key_pressed(KEY_E)
	if holding and (service_screw_slot != "" or service_unscrew_slot != ""):
		_service_screw_tick(delta)
	else:
		_service_update_driver()

func _update_service_hud() -> void:
	if service_active and is_instance_valid(service_panel):
		service_panel.refresh(_service_bench, service_server, service_held_type, service_held_pickup, _service_to_bench, _svc_front, _svc_rear)

func _service_put_held_on_bench() -> bool:
	if service_held_type == "" or not is_instance_valid(_service_bench):
		return false
	var t := service_held_type
	if is_instance_valid(service_held_pickup):
		service_held_pickup.visible = true
		service_held_pickup.collision_layer = 1
		_service_reset_held(false)
		_message("Odłożono na stole: %s" % device_label(t))
		return true
	if not spawn_bench_part(t, _service_bench, service_media):
		return false
	_service_reset_held(false)
	_message("Odłożono na stole: %s" % device_label(t))
	return true

func _service_toggle_lid() -> void:
	if not service_active or _service_to_bench or service_held_type != "":
		return
	service_screw_slot = ""
	service_unscrew_slot = ""
	_service_update_driver()
	if service_server.is_lid_open():
		if not service_server.service_attach_lid():
			_message(service_server.loose_part_hint())
			return
	else:
		service_server.service_detach_lid()
	_update_service_hud()

func _service_remove_to_bench(sid: String) -> void:
	if not service_active or service_held_type != "" or _service_to_bench:
		return
	var server = service_server
	if not server.is_lid_open():
		_message("Najpierw zdejmij pokrywę")
		return
	if not server._slots.has(sid) or not server._occupied(sid):
		_message("Wskaż zamontowaną część lub wybierz ją z prawej listy")
		return
	var blocker: String = server._removal_blocker(sid)
	if blocker != "":
		_message("Najpierw wyjmij: %s" % blocker)
		return
	var slot: Dictionary = server._slots[sid]
	if _service_bench.next_part_spot(slot.comp) == Vector3.INF:
		_message("Brak miejsca. Zabierz część z blatu, zanim wymontujesz kolejną.")
		return
	if server.missing_tool(sid):
		_message(server.TOOL_HINT)
		return
	if server.needs_screws(sid) and slot.screw > 0.0:
		_service_original_screw = slot.screw
		service_unscrew_slot = sid
		service_screw_slot = ""
		_service_to_bench = true
		_svc_last_pct = -1
		_update_service_hud()
		_message("Przytrzymaj [E] lub LPM, aby odkręcić %s. PPM anuluje." % device_label(slot.comp))
		return
	if _service_take_out_to_ghost(sid):
		_service_put_held_on_bench()

func _service_click(screen_pos: Vector2 = Vector2(-1, -1)) -> void:
	if not service_active or _service_to_bench or player == null or player.cam == null:
		return
	if screen_pos.x < 0:
		screen_pos = get_viewport().get_mouse_position()
	# holding a part: place it where the ghost currently snaps, or put it on the bench
	if service_held_type != "":
		if _service_ray_collider(screen_pos) == _service_bench:
			_service_put_held_on_bench()
		else:
			_service_place_ghost(screen_pos)
		return
	var col = _service_ray_collider(screen_pos)
	if col == null:
		return
	var server = service_server
	var bench = _service_bench
	if server == null or bench == null:
		return
	if col == bench.tools:
		bench.tools.interact(player)
		return
	if col in bench.part_pickups:
		_service_pickup_ghost_from_bench(col)
		return
	if col == server.get("_lid_body"):
		_service_toggle_lid()
		return
	if col in server._all_parts:
		var sid: String = str(col.slot_id)
		if sid == "chassis" or sid == "lid":
			return
		if not server.is_lid_open():
			_message("Otwórz pokrywę obudowy")
			return
		if sid.begins_with("bay") and not server._occupied(sid):
			_message(server.bay_hint(sid))
			return
		if not server._occupied(sid):
			_message("Wybierz część z menu po lewej lub kliknij ją na stole")
			return
		var blocker: String = server._removal_blocker(sid)
		if blocker != "":
			_message("Najpierw wyjmij: %s" % blocker)
			return
		if server.missing_tool(sid):
			_message(server.TOOL_HINT)
			return
		if server.needs_screws(sid):
			var sc := float(server._slots[sid].get("screw", 1.0))
			if sc >= 1.0 or service_unscrew_slot == sid:
				service_unscrew_slot = sid
				service_screw_slot = ""
				_message("Przytrzymaj [E] lub LPM, aby odkręcić")
			else:
				service_screw_slot = sid
				service_unscrew_slot = ""
				_message("Przytrzymaj [E] lub LPM, aby przykręcić")
			return
		_service_take_out_to_ghost(sid)
		return
	_message("Klikaj części z menu po lewej lub komponenty w obudowie")

func _on_rack_interacted(rack: Node) -> void:
	if held_device == "":
		return
	if held_device == "side_panel":
		install_held_side_panel(rack)
		return
	if is_instance_valid(rack.open_kvm):
		_message("Najpierw wsuń konsolę KVM [E]")
		return
	if not rack.is_door_open():
		_message("Otwórz najpierw drzwi szafy")
		return
	_start_mount_mode(rack)

func _on_supply_interacted(supply: Node) -> void:
	if held_device != "":
		_message("Najpierw odloz trzymane urzadzenie (Q)")
		return
	var t: String = supply.take()
	if t == "":
		_message("Brak sprzetu - dostawa w drodze")
		return
	held_device = t
	_message("Wziales: %s" % device_label(held_device))
	_update_held()

func _on_rails_supply_interacted(supply: Node) -> void:
	if held_device != "":
		_message("Najpierw odloz trzymane (Q)")
		return
	if not supply.take():
		_message("Brak szyn - dostawa w drodze")
		return
	held_device = "rails"
	_message("Wziales szyny montazowe - przykrec je w szafie")
	_update_held()
	print("[ITOps] wziety item: szyny montazowe")

func _on_prompt_changed(text: String) -> void:
	if is_instance_valid(hud_prompt):
		hud_prompt.text = text

func _update_held() -> void:
	for mount in get_tree().get_nodes_in_group("ap_mounts"):
		mount.preview(held_device in Hardware.ACCESS_POINTS)
	if is_instance_valid(hud_held):
		var label := "—"
		if held_device != "":
			label = device_label(held_device)
			if held_media.get("part_failed",false): label += " • USZKODZONY"
			if held_media.has("part_usage"): label += " • %d min pracy" % int(held_media.part_usage.seconds/60)
		var equipment := []
		if has_screwdriver: equipment.append("śrubokręt")
		if has_drill: equipment.append("wiertarka")
		hud_held.text = "W ręku: %s   |   Narzędzia: %s" % [label,", ".join(equipment) if equipment else "—"]
	if held_device == "":
		_clear_held_visual()
	elif _held_visual == null or not is_instance_valid(_held_visual):
		_spawn_held_visual(held_device)

func _spawn_held_visual(type: String) -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.cam):
		return
	var root := Node3D.new()
	var target := Vector3(0.03, -0.31, -0.58)
	var grip: Node3D
	var edge := 0.0
	if Hardware.on_rails(type):
		target.y -= 0.025 * (Hardware.units(type) - 1)
	if type == "rails":
		target = Vector3(0.0, -0.38, -0.85)
	elif type == "side_panel":
		target = Vector3(0.0, -0.34, -0.72)
	root.position = target + Vector3(0.0, -0.28, 0.06)
	player.cam.add_child(root)
	_held_visual = root

	if type == "rails":
		var wrap := Node3D.new()
		wrap.position = Vector3(0.0, 0.040, 0.0)
		wrap.scale = Vector3(0.55, 0.55, 0.55)
		wrap.rotation_degrees = Vector3(0.0, -6.0, 0.0)
		wrap.add_child(RailsFactory.make())
		root.add_child(wrap)
	elif type == "side_panel":
		_hold_box(root, Vector3(0.36, 0.58, 0.018), Vector3(0.0, 0.03, 0.0), Color(0.13, 0.14, 0.16))
		_hold_box(root, Vector3(0.32, 0.52, 0.006), Vector3(0.0, 0.03, 0.012), Color(0.16, 0.17, 0.19))
		for rx in [-0.12, 0.0, 0.12]:
			_hold_box(root, Vector3(0.028, 0.48, 0.008), Vector3(rx, 0.03, 0.017), Color(0.20, 0.21, 0.24))
		_hold_box(root, Vector3(0.16, 0.030, 0.030), Vector3(0.0, -0.16, 0.022), Color(0.40, 0.41, 0.44))
		_hold_box(root, Vector3(0.045, 0.045, 0.020), Vector3(0.13, -0.05, 0.020), Color(0.52, 0.53, 0.56))
	elif type in Hardware.PC.CASES:
		var tower := DeviceFactory.PcUnit.PcModel.shell(type)
		if is_instance_valid(_held_server_node):
			for id in ["fan0", "fan1"]:
				if _held_server_node._slots.has(id) and _held_server_node._occupied(id):
					var slot: Dictionary = _held_server_node._slots[id]
					var fan := DeviceFactory.make_component(slot.comp)
					fan.position = slot.pos
					tower.add_child(fan)
		tower.rotation.z = 0.0 if type in Hardware.PC.RACK else -PI/2
		tower.scale = Vector3.ONE * 0.72
		tower.position = Vector3(-0.047,0.038,-0.025)
		root.add_child(tower)
		grip = Node3D.new()
		grip.position = Vector3(0,-0.106,0.036)
		edge = 0.069
		root.add_child(grip)
	elif type=="printed_a4":
		var paper := OfficePrinter.Page.paper(held_media)
		paper.rotation.x = 0.62
		paper.position.y = 0.073
		root.add_child(paper)
		grip = Node3D.new()
		grip.position = paper.position
		grip.rotation.x = paper.rotation.x
		edge = 0.105
		root.add_child(grip)
	elif type in Hardware.Kit.ITEMS:
		var item := Hardware.Kit.display(type, 0.245 if type not in ["rj45", "flash", "wifi_usb", "receiver"] else 0.115,held_media.get("cut_end",-1),reel_remaining(type),held_media.get("duct_cm",0))
		root.add_child(item)
		item.rotation.x = -0.32
		item.position.y = 0.056
		var size: Vector3 = item.get_meta("size")
		grip = Node3D.new()
		grip.quaternion = item.quaternion
		grip.position = item.position + item.quaternion * Vector3(0, -size.y * 0.35, 0)
		edge = size.x * 0.5
		root.add_child(grip)
	elif Hardware.is_part(type):
		var comp: Node3D = DeviceFactory.make_component(type)
		var cs := 0.55 if Hardware.kind(type) == "motherboard" else 0.7
		comp.scale = Vector3(cs, cs, cs)
		comp.rotation_degrees = Vector3(8.0, -6.0, 0.0)
		if type in Hardware.PC.PARTS:
			# Support the board or casing from underneath, even for small modules.
			var kind := Hardware.kind(type)
			var width: float = {"cpu":0.044, "motherboard":0.244, "cooler":0.080,
				"ram":0.132, "fan":0.120, "nvme":0.080, "sata":0.070, "psu":0.090,
				"gpu":Hardware.part(type).get("length_mm", 0) * 0.001}[kind]
			var factor := minf(1.0, 0.206 / width)
			comp.scale = Vector3.ONE * factor
			comp.position.y = 0.043
			comp.rotation_degrees = Vector3(30, 0, 0)
			grip = Node3D.new()
			grip.quaternion = comp.quaternion
			grip.position = comp.position + comp.quaternion * Vector3(0, 0, 0.048 if kind == "motherboard" else 0.0)
			root.add_child(grip)
			if kind in ["ram", "nvme", "gpu"]:
				comp.rotate_object_local(Vector3.UP, -PI/2 if kind == "gpu" else PI/2)
			edge = width * factor * 0.5
		elif Hardware.kind(type) == "nic":
			comp.scale = Vector3.ONE
			comp.position.y = 0.05
			comp.rotation_degrees = Vector3(46, 0, 0)
			grip = Node3D.new()
			grip.quaternion = comp.quaternion
			grip.position = comp.position + comp.quaternion * Vector3(0, 0, 0.022)
			edge = 0.044
			root.add_child(grip)
		root.add_child(comp)
	else:
		var dev: Node3D = DeviceFactory.make(type)
		dev.scale = Vector3(0.7, 0.7, 0.7)
		dev.rotation_degrees = Vector3(8.0, -6.0, 0.0)
		if type in Hardware.ACCESS_POINTS:
			dev.scale = Vector3.ONE
			dev.rotation_degrees = Vector3(-25, 0, 0)
			dev.position.y = 0.045
			var radius: float = Hardware.ACCESS_POINTS[type].diameter * 0.5
			edge = 0.0635 if type == "ap_klynt" else radius * 0.82
			grip = Node3D.new()
			grip.quaternion = dev.quaternion * Quaternion(Vector3.RIGHT, PI / 2)
			grip.position = dev.position + dev.quaternion * Vector3(0, -radius * 0.56, 0)
			root.add_child(grip)
		elif type in Hardware.NETWORK:
			# Keep the front at a fixed distance and support the actual chassis,
			# including the small desktop models and the vertical UPS.
			var size: Vector3 = Hardware.NETWORK[type].mm * 0.0007
			edge = size.x * 0.5
			dev.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
			dev.position = Vector3(0, 0.056, 0.105) - dev.quaternion * Vector3(0, 0, size.z * 0.5)
			grip = Node3D.new()
			grip.quaternion = dev.quaternion
			grip.position = dev.position + dev.quaternion * Vector3(0, -size.y * 0.5, maxf(0, size.z * 0.5 - 0.06))
			root.add_child(grip)
		root.add_child(dev)
		if dev.has_method("set_interactive"):
			dev.set_interactive(false)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.45, 0.6)
	fill.light_color = Color(1.0, 0.95, 0.87)
	fill.light_energy = 0.65 if grip else 1.3
	fill.omni_range = 2.0
	fill.shadow_enabled = false
	root.add_child(fill)

	var skin := Color(0.82, 0.62, 0.50)
	var skin_dark := Color(0.72, 0.52, 0.41)
	var sleeve := Color(0.17, 0.21, 0.29)
	for s in [-1.0, 1.0]:
		if grip:
			_hold_box(grip, Vector3(0.029, 0.056, 0.087), Vector3(s * (edge + 0.014), -0.009, 0), skin)
			_hold_box(grip, Vector3(0.021, 0.021, 0.059), Vector3(s * (edge + 0.011), 0.021, 0.012), skin_dark)
			for f in 4:
				_hold_box(grip, Vector3(0.055, 0.018, 0.018), Vector3(s * (edge - 0.019), -0.011, f * 0.021 - 0.032), skin)
			var wrist := Vector3(s * (edge + 0.024), -0.054, 0.024)
			_hold_box(grip, Vector3(0.068, 0.052, 0.071), wrist, sleeve)
			_hold_bar(root, grip.transform * wrist, Vector3(s * 0.29, -0.34, 0.31), 0.068, sleeve)
			continue
		_hold_box(root, Vector3(0.032, 0.095, 0.15), Vector3(s * 0.176, -0.028, 0.05), skin)
		for f in range(4):
			_hold_box(root, Vector3(0.085, 0.021, 0.022), Vector3(s * 0.125, 0.012, 0.085 + f * 0.032), skin_dark)
		_hold_box(root, Vector3(0.032, 0.03, 0.06), Vector3(s * 0.212, -0.006, 0.085), skin_dark)
		var a := Vector3(s * 0.195, -0.075, 0.16)
		var b := Vector3(s * 0.33, -0.52, 0.34)
		_hold_bar(root, a, b, 0.095, sleeve)
		_hold_box(root, Vector3(0.10, 0.07, 0.075), Vector3(s * 0.205, -0.085, 0.185), sleeve)

	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", target, 0.28)

func _hold_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation_degrees = rot
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	m.material_override = mat
	parent.add_child(m)

func _hold_bar(parent: Node3D, a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var dir := b - a
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, thickness, dir.length())
	m.mesh = bm
	m.position = (a + b) * 0.5
	m.basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	m.material_override = mat
	parent.add_child(m)

func _clear_held_visual() -> void:
	if _held_visual != null and is_instance_valid(_held_visual):
		_held_visual.queue_free()
	_held_visual = null

func _drop_held() -> void:
	if field.pending or field.active:
		field.cancel()
		return
	if held_device in Hardware.PC.CASES and player.ray.is_colliding():
		var surface: String = player.ray.get_collider().get_meta("surface","")
		if surface in ["desk","floor"]:
			field.place_pc(player.ray.get_collider())
			return
	var type := held_device
	if type != "" and type != "side_panel" and player.ray != null:
		var target = player.ray.get_collider()
		var desk_return: bool = target is DeskSlot and target.device_type == type and not target.device.visible
		if type == "crimper" and target is StorageScript:
			_message("Zaciskarkę odłóż na uchwyt nad stołem")
			return
		if desk_return or target is StorageScript or (target is Node and target.is_in_group("tool_docks")):
			target.interact(player)
			return
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var p := player.global_position + fwd * 0.55
	p.y = 0.02
	if Hardware.is_unit(type):
		var drop_pos: Vector3 = player.global_position + fwd * 0.85
		var drop_rot: float = player.global_rotation.y
		if type in Hardware.PC.CASES:
			field.place_pc(null)
			return
		if is_instance_valid(_held_server_node):
			var srv: Node3D = _held_server_node
			held_device = ""
			_held_server_node = null
			_update_held()
			srv.drop_loose_server(drop_pos, drop_rot)
			_message("[E] Podnieś  |  Serwis tylko na stole roboczym")
			return
		var srv_new: Node3D = DeviceFactory.make(held_device)
		add_child(srv_new)
		held_device = ""
		_update_held()
		srv_new.drop_loose_server(drop_pos, drop_rot)
		_message("[E] Podnieś  |  Serwis tylko na stole roboczym")
		return
	if Hardware.is_part(type) and is_instance_valid(_service_bench) and player.ray != null and player.ray.is_colliding() and player.ray.get_collider() == _service_bench:
		if spawn_bench_part(type, _service_bench,held_media):
			held_device = ""
			_update_held()
			_message("Położono na stole: %s" % device_label(type))
			return
	if type == "side_panel" and is_instance_valid(_held_side_panel):
		var panel: Node3D = _held_side_panel
		held_device = ""
		_held_side_panel = null
		_update_held()
		var drop := player.global_position + fwd * 0.85
		var angle := player.global_rotation.y
		var rack: Node3D = panel._rack
		if panel.rear and rack.to_local(player.global_position).z < -rack.front_z:
			# Lay the long side along the aisle, clear of the cabinet and wall.
			drop = player.global_position
			drop.x = maxf(drop.x, -ROOM_W/2 + panel.panel_height/2 + 0.04)
			drop.z = rack.to_global(Vector3(0,0,-rack.front_z-0.41)).z
			angle = 0.0
		panel.drop_loose(drop,angle)
		_message("%s odłożony  |  [E] weź, a przy szafie [E] zamontuj" % panel.title())
		return
	var drop_label := device_label(type)
	_spawn_pickup(type, p)
	held_device = ""
	_update_held()
	_message("Upuszczono: %s  |  [C] kucnij, [E] podnies" % drop_label)

func _spawn_pickup(type: String, pos: Vector3) -> void:
	var p = PickupScript.new()
	p.device_type = type
	p.set_meta("medium",held_media)
	p.position = pos
	p.rotation.y = player.global_rotation.y
	add_child(p)

func _message(text: String) -> void:
	if service_active and is_instance_valid(service_panel):
		service_panel.status.text = text
		return
	if not is_instance_valid(hud_msg):
		return
	hud_msg.text = text
	hud_msg.modulate.a = 1.0
	if _msg_tween and _msg_tween.is_valid():
		_msg_tween.kill()
	if field and field.cabling.preview: return
	_msg_tween = create_tween()
	_msg_tween.tween_interval(2.0)
	_msg_tween.tween_property(hud_msg, "modulate:a", 0.0, 0.8)

# --------------------------------------------------- rails & device mounting
func request_remove(rack: Node, slot := -2) -> bool:
	if rack == null or not is_instance_valid(rack):
		return false
	if held_device != "":
		_message("Najpierw odłóż trzymane (Q)")
		return false
	if is_instance_valid(rack.open_kvm):
		_message("Najpierw wsuń konsolę KVM [E]")
		return false
	if not rack.is_door_open():
		_message("Otwórz najpierw drzwi szafy")
		return false
	if slot==-2:
		slot = rack.action_slot()
	if slot<0 or slot>=rack.units:
		_message("Wyceluj w urządzenie lub szyny")
		return false
	var target: Node3D = rack.slots[slot]
	if target:
		slot = rack.slots.find(target)
		var type: String = target.get_meta("device_type")
		if target.has_meta("on_shelf") or rack.shelf_loads.has(slot):
			_message("Zdejmij urządzenie z półki [R]")
			return false
		if target.get_meta("wired",0)>0:
			_message("Zwolnij tory organizera przy złączach [T] → [O]" if type in ["guide1","guide2"] else "Odepnij przewody [T]")
			return false
		if Hardware.on_rails(type):
			if rack.extended_server!=target or not rack.sliding:
				_message("Wysuń urządzenie po szynach [E], aby go zdjąć")
				return false
			if rack._slide_tween and rack._slide_tween.is_running():
				_message("Poczekaj na wysunięcie urządzenia")
				return false
			var server: Node3D = rack.detach_device(target)
			if not server:
				return false
			_carry_server(server)
			_message("Zdjęto urządzenie z szafy. Połóż je na stole roboczym [E].")
			return true
		if not has_screwdriver:
			_message("Weź śrubokręt ze stołu roboczego w magazynie")
			return false
		_begin_service(rack,"ears",type,slot,target)
		return true
	if rack.has_rails(slot):
		if not has_screwdriver:
			_message("Weź śrubokręt ze stołu roboczego w magazynie")
			return false
		_begin_service(rack,"rails","rails",slot,rack.rail_slots[slot])
		return true
	_message("Nie ma nic do zdjęcia")
	return false

func _begin_service(rack: Node, kind: String, type: String, slot: int, visual: Node3D) -> void:
	if mount_active:
		return
	mount_active = true
	mount_removing = true
	mount_rack = rack
	mount_kind = kind
	mount_type = type
	mount_step = 1
	mount_screw = 0
	mount_slot = slot
	screw_progress = 0.0
	_screw_spin = 0.0
	_last_screw_pct = -1
	_screwing = false
	_clear_held_visual()
	_saved_pos = player.position
	_saved_rot = player.rotation.y
	_saved_pitch = player.cam.rotation.x
	_saved_fov = player.cam.fov
	player.input_locked = true
	player.velocity = Vector3.ZERO
	if is_instance_valid(player.ray):
		player.ray.enabled = false
	if is_instance_valid(hud_prompt):
		hud_prompt.text = ""
	mount_visual = visual
	_build_preview_screws()
	_spawn_screwdriver()
	_focus_screw(0)
	mount_panel.visible = true
	_update_mount_hud()
	_message("Odkręcanie — trzymaj [E] (lub LPM), aby wykręcić śruby")

func _finish_remove() -> void:
	var rack = mount_rack
	var kind = mount_kind
	var type = mount_type
	var slot = mount_slot
	var target := mount_visual
	mount_active = false
	mount_removing = false
	_screwing = false
	screw_progress = 0.0
	_last_screw_pct = -1
	mount_visual = null
	_clear_screwdriver()
	_clear_preview_screws()
	mount_screw = 0
	if is_instance_valid(mount_ghost):
		mount_ghost.queue_free()
	mount_ghost = null
	_hide_mount_hud()
	var removed := false
	var state := Appliance.snapshot(target) if is_instance_valid(target) else {}
	if is_instance_valid(rack) and is_instance_valid(target):
		if kind=="rails":
			removed = rack.rail_slots.get(slot)==target and rack.remove_rails(slot)
		elif rack.slots[slot]==target:
			removed = rack.remove_item_direct(target)==type
	if not removed:
		_restore_player_view(0.5)
		_message("Nie udało się zdjąć wybranego urządzenia")
		return
	held_device = type
	held_media = state
	_update_held()
	_restore_player_view(0.5)
	_message("Odkręcono i zdjęto: %s" % device_label(type))

func _nearest_yaw(target: float) -> float:
	return player.rotation.y + angle_difference(player.rotation.y, target)


func _mount_distance() -> float:
	# Leave room for the open doors opposite a rolled-out cabinet.
	return 1.05 if mount_rack.wheels_unlocked else maxf(1.05, mount_rack.height)


func _start_mount_mode(rack: Node) -> void:
	if mount_active or held_device == "" or rack == null or is_instance_valid(rack.open_kvm):
		return
	if not is_instance_valid(rack):
		return
	if Hardware.is_part(held_device):
		_message("Części montuje się na stole roboczym")
		return
	if held_device in Hardware.PC.CASES and held_device not in Hardware.PC.RACK:
		_message("Komputer PC połóż na stole roboczym")
		return
	if held_device in Hardware.ACCESS_POINTS:
		_message("Zamocuj AP w uchwycie na ścianie lub suficie")
		return
	if held_device not in Hardware.NETWORK and not Hardware.on_rails(held_device) and held_device != "rails":
		_message("Tego elementu nie montuje się w szafie")
		return
	var shelf: int = rack.shelf_at(rack.aimed_slot())
	if Hardware.shelf_candidate(held_device) and (shelf >= 0 or Hardware.needs_tray(held_device)):
		var error: String = rack.shelf_error(held_device,shelf)
		if error != "":
			_message(error)
			return
		var load_unit: Node = rack.place_on_shelf(held_device,shelf)
		if load_unit:
			Appliance.restore(load_unit,held_media)
			held_device = ""
			_update_held()
			_message("Ustawiono urządzenie na półce U%d" % (shelf+1))
		return
	if rack.too_deep(held_device):
		_message(rack.SHALLOW_HINT)
		return
	var kind := "rails"
	if held_device != "rails":
		kind = "device" if Hardware.on_rails(held_device) else "ears"
	var slot := -1
	if kind == "rails":
		if not has_screwdriver:
			_message("Weź śrubokręt ze stołu roboczego w magazynie")
			return
		slot = rack.first_install_slot()
		if slot < 0:
			_message("Brak wolnego miejsca na szyny w %s" % str(rack.rack_name))
			return
	elif kind == "device":
		slot = rack.best_rail_slot(held_device)
		if slot < 0:
			_message("Potrzebne szyny i %dU wolnego miejsca od poziomu szyn" % Hardware.units(held_device))
			return
	else:
		if not has_screwdriver:
			_message("Weź śrubokręt ze stołu roboczego w magazynie")
			return
		slot = rack.first_free_no_rails(held_device)
		if slot < 0:
			if Hardware.is_kvm(held_device):
				_message("Brak miejsca na otwarcie KVM. Zwolnij miejsce do U%d." % rack.last_kvm_u())
			else:
				_message("Potrzebne %dU obok siebie bez szyn" % Hardware.units(held_device))
			return
	mount_active = true
	mount_removing = false
	mount_rack = rack
	mount_kind = kind
	mount_type = held_device
	mount_step = 0
	mount_slot = slot
	_clear_held_visual()

	_saved_pos = player.position
	_saved_rot = player.rotation.y
	_saved_pitch = player.cam.rotation.x
	_saved_fov = player.cam.fov
	player.input_locked = true
	player.velocity = Vector3.ZERO
	if is_instance_valid(player.ray):
		player.ray.enabled = false
	if is_instance_valid(hud_prompt):
		hud_prompt.text = ""

	if not Hardware.needs_ears(mount_type):
		var eye: Vector3 = rack.to_global(Vector3(0, rack.height * 0.5, rack.front_z + _mount_distance()))
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(player, "position", eye - Vector3.UP * player.cam.position.y, 0.45)
		tw.parallel().tween_property(player, "rotation:y", _nearest_yaw(rack.global_rotation.y), 0.45)
		var pitch := atan2(rack.slot_y(slot) - rack.height * 0.5, _mount_distance())
		tw.parallel().tween_property(player.cam, "rotation:x", pitch, 0.45)
		tw.parallel().tween_property(player.cam, "fov", 64.0, 0.45)

	if kind == "rails":
		mount_visual = RailsFactory.make(rack.depth)
	else:
		if Hardware.on_rails(mount_type) and is_instance_valid(_held_server_node):
			# reuse the server built on the bench (components stay inside)
			mount_visual = _held_server_node
			mount_visual.visible = true
			_mount_uses_held_server = true
			_held_server_node = null
			if mount_visual.has_method("set_lid"):
				mount_visual.set_lid(false)
			if mount_visual.get_parent() != rack:
				mount_visual.reparent(rack, false)
		else:
			mount_visual = DeviceFactory.make(mount_type, true)
	# Do not obscure the selected U with the loose preview.
	mount_visual.visible = false
	if mount_visual.get_parent() != rack:
		rack.add_child(mount_visual)

	_build_mount_ghost()
	_update_mount_ghost()
	if Hardware.needs_ears(mount_type):
		mount_step = -3
		mount_ghost.hide()
		mount_visual.position = Vector3(0,rack.height/2-0.09,rack.front_z+0.15)
		mount_visual.show()
		for item in mount_visual.get_children():
			if item.name != "Chassis":
				item.hide()
		_mount_view(true)
	mount_panel.visible = true
	_update_mount_hud()
	if kind == "rails":
		_message("Wybierz wysokość szyn")
	elif kind == "ears":
		_message("Załóż uchwyty na obudowę [E]" if mount_step < 0 else "Wybierz wysokość urządzenia")
	else:
		_message("Wybierz wolne szyny")

func _build_mount_ghost() -> void:
	mount_ghost = Node3D.new()
	mount_rack.add_child(mount_ghost)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.28, 0.82, 1.0, 0.45)
	_ghost_mat.emission_enabled = true
	_ghost_mat.emission = Color(0.22, 0.75, 1.0)
	_ghost_mat.emission_energy_multiplier = 1.6
	var band := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.55, 0.02, 0.08)
	band.name = "Band"
	band.mesh = bb
	band.position = Vector3(0, 0, 0.455)
	band.material_override = _ghost_mat
	mount_ghost.add_child(band)
	for sx in [-0.275, 0.275]:
		var tab := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.012, 0.10, 0.08)
		tab.mesh = tb
		tab.position = Vector3(sx, 0, 0.455)
		tab.material_override = _ghost_mat
		mount_ghost.add_child(tab)
	var lbl := Label3D.new()
	lbl.name = "GhostLabel"
	lbl.font_size = 64
	lbl.pixel_size = 0.0016
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(0.8, 0.96, 1.0)
	lbl.position = Vector3(0.0, 0.10, 0.50)
	mount_ghost.add_child(lbl)

func _update_mount_ghost() -> void:
	if not is_instance_valid(mount_ghost) or not is_instance_valid(mount_rack):
		return
	mount_ghost.position = Vector3(0.0, mount_rack.slot_y(mount_slot), mount_rack.front_z - 0.45)
	var lbl := mount_ghost.get_node_or_null("GhostLabel")
	if lbl != null:
		var span := Hardware.units(mount_type)
		var band: MeshInstance3D = mount_ghost.get_node("Band")
		band.mesh.size.y = 0.02 + (span - 1) * mount_rack.SLOT_H
		band.position.y = (span - 1) * mount_rack.SLOT_H * 0.5
		lbl.text = "U%d–U%d" % [mount_slot + 1, mount_slot + span] if span > 1 else "U%d" % (mount_slot + 1)
		lbl.position.y = 0.10 + (span - 1) * mount_rack.SLOT_H

func _mount_view(fittings: bool) -> void:
	var y: float = mount_rack.height/2 if fittings else mount_rack.slot_y(mount_slot)
	var z: float = mount_rack.front_z + (0.90 if fittings else 1.12)
	player.global_position = mount_rack.to_global(Vector3(0,y,z)) - Vector3.UP*player.cam.position.y
	player.rotation.y = mount_rack.global_rotation.y
	player.cam.rotation = Vector3.ZERO
	player.cam.fov = 37.0 if fittings else 39.0

func _update_mount_hud() -> void:
	if not is_instance_valid(mount_hud):
		return
	var u := mount_slot + 1
	var lines: Array[String] = []
	if mount_kind == "rails" or mount_kind == "ears":
		if mount_removing:
			lines.append(("ODKRĘCANIE SZYN  |  " if mount_kind == "rails" else "ODKRĘCANIE USZU  |  ") + ("%s  ·  %dU" % [mount_rack.rack_name, mount_rack.slot_count()]))
		else:
			lines.append(("MONTAŻ SZYN  |  " if mount_kind == "rails" else "MONTAŻ NA USZACH  |  ") + ("%s  ·  %dU" % [mount_rack.rack_name, mount_rack.slot_count()]))
		if mount_kind == "rails":
			lines.append("Szyny montażowe (przód + tył)")
		else:
			var model: Dictionary = Hardware.NETWORK[mount_type]
			var fitting := "półka" if Hardware.needs_tray(mount_type) else "uchwyty"
			lines.append("%s  ·  %dU  ·  %s" % [model.model, Hardware.units(mount_type), fitting])
		lines.append("")
		match mount_step:
			-3,-2,-1:
				lines.append("Przygotowanie obudowy do szafy 19″")
				lines.append({-3:"[E] Zamontuj lewe ucho",-2:"[E] Zamontuj prawe ucho",-1:"[E] Oba uchwyty założone • wybierz U"}[mount_step])
			0:
				lines.append("1 / 3   Wybierz wysokość montażu")
				if Hardware.is_kvm(mount_type):
					lines.append("Do U%d • miejsce na otwarcie ekranu" % mount_rack.last_kvm_u())
				lines.append("Kółko myszy / W,S   ->   U%d" % u)
				lines.append("[E] zatwierdź wysokość")
			1:
				var la := "Wykręć lewe śruby (przód+tył)" if mount_removing else "Przykręć lewe śruby (przód+tył)"
				lines.append(("2 / 3   " + la) if mount_kind == "rails" else ("2 / 3   " + ("Wykręć lewe uszy" if mount_removing else "Przykręć lewe uszy")))
				lines.append("Wysokość: U%d   |   lewa: %d%%" % [u, int(round(screw_progress * 100.0))])
				lines.append("Trzymaj [E] / LPM lub kręć myszką")
			2:
				var ra := "Wykręć prawe śruby (przód+tył)" if mount_removing else "Przykręć prawe śruby (przód+tył)"
				lines.append(("3 / 3   " + ra) if mount_kind == "rails" else ("3 / 3   " + ("Wykręć prawe uszy" if mount_removing else "Przykręć prawe uszy")))
				lines.append("Wysokość: U%d   |   prawa: %d%%" % [u, int(round(screw_progress * 100.0))])
				lines.append("Trzymaj [E] / LPM lub kręć myszką")
	else:
		lines.append("MONTAŻ URZĄDZENIA  |  " + ("%s  ·  %dU" % [mount_rack.rack_name, mount_rack.slot_count()]))
		lines.append(device_label(mount_type))
		lines.append("")
		match mount_step:
			0:
				lines.append("1 / 2   Wybierz wysokość na szynach")
				lines.append("Kółko myszy / W,S   ->   U%d" % u)
				lines.append("[E] zatwierdź wysokość")
			1:
				lines.append("2 / 2   Wsuń urządzenie na szyny")
				lines.append("Wysokość: U%d" % u)
				lines.append("[E] wsuń do szafy")
	lines.append("")
	lines.append("[Esc] anuluj")
	mount_hud.text = "\n".join(lines)

func _move_mount_slot(dir: int) -> void:
	if not mount_active or mount_step != 0:
		return
	var n := mount_slot
	var count: int = mount_rack.slot_count()
	for _i in range(count):
		n += dir
		if n < 0 or n >= count:
			return
		var ok := false
		if mount_kind == "rails":
			ok = mount_rack.is_slot_free(n) and not mount_rack.has_rails(n)
		elif mount_kind == "device":
			ok = mount_rack.fits(mount_type, n) and mount_rack.has_rails(n)
		else:
			ok = mount_rack.fits(mount_type, n)
		if ok:
			mount_slot = n
			_update_mount_ghost()
			_update_mount_hud()
			_aim_camera_at_slot()
			return

func _aim_camera_at_slot() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.cam) or not is_instance_valid(mount_rack):
		return
	if Hardware.needs_ears(mount_type):
		_mount_view(false)
		return
	var dy: float = mount_rack.slot_y(mount_slot) - mount_rack.height * 0.5
	var pitch := atan2(dy, _mount_distance())
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(player.cam, "rotation:x", pitch, 0.18)

func _set_ghost_done(c: Color) -> void:
	if _ghost_mat:
		_ghost_mat.albedo_color = Color(c.r, c.g, c.b, 0.5)
		_ghost_mat.emission = c
	if is_instance_valid(mount_ghost):
		var lbl := mount_ghost.get_node_or_null("GhostLabel")
		if lbl != null:
			lbl.modulate = Color(1.0, 0.94, 0.8)

func _mount_advance() -> void:
	if not mount_active:
		return
	if mount_step < 0:
		for item in mount_visual.get_children():
			if item.name != "Chassis" and (item.position.x < 0) == (mount_step == -3):
				item.show()
		mount_step += 1
		if mount_step == 0:
			mount_visual.hide()
			mount_ghost.show()
			_mount_view(false)
		_update_mount_hud()
		return
	if mount_step == 0:
		mount_step = 1
		if mount_kind == "rails":
			_set_ghost_done(Color(0.35, 1.0, 0.5))
			_begin_rail_screw()
			_message("Wysokość U%d zatwierdzona - przykręć szyny śrubokrętem" % (mount_slot + 1))
		elif mount_kind == "ears":
			_set_ghost_done(Color(0.35, 1.0, 0.5))
			_begin_ear_screw()
			_message("Wysokość U%d zatwierdzona - przykręć uszy do szafy" % (mount_slot + 1))
		else:
			_set_ghost_done(Color(1.0, 0.72, 0.25))
			_message("Wysokość U%d zatwierdzona - wsuń urządzenie" % (mount_slot + 1))
		_update_mount_hud()
		return
	if mount_kind == "device":
		_finish_device()

func _begin_rail_screw() -> void:
	mount_screw = 0
	screw_progress = 0.0
	_screw_spin = 0.0
	_last_screw_pct = -1
	_screwing = false
	if is_instance_valid(mount_ghost):
		mount_ghost.visible = false
	if is_instance_valid(mount_visual) and is_instance_valid(mount_rack):
		var slot_y: float = mount_rack.slot_y(mount_slot)
		mount_visual.position = Vector3(0.0, slot_y, mount_rack.front_z + 0.12)
		mount_visual.visible = true
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mount_visual, "position", Vector3(0.0, slot_y, RailsFactory.RAIL_OFFSET), 0.35)
		tw.parallel().tween_property(mount_visual, "rotation", Vector3.ZERO, 0.35)
		_build_preview_screws()
	_spawn_screwdriver()
	_focus_screw(0)
	_update_mount_hud()

func _begin_ear_screw() -> void:
	mount_screw = 0
	screw_progress = 0.0
	_screw_spin = 0.0
	_last_screw_pct = -1
	_screwing = false
	if is_instance_valid(mount_ghost):
		mount_ghost.visible = false
	if is_instance_valid(mount_visual) and is_instance_valid(mount_rack):
		var slot_y: float = mount_rack.slot_y(mount_slot)
		mount_visual.position = Vector3(0.0, slot_y, mount_rack.front_z + 0.12)
		mount_visual.visible = true
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mount_visual, "position", Vector3(0.0, slot_y, mount_rack.device_z(mount_type)), 0.35)
		tw.parallel().tween_property(mount_visual, "rotation", Vector3.ZERO, 0.35)
		_build_preview_screws()
	_spawn_screwdriver()
	_focus_screw(0)
	_update_mount_hud()

func _finish_ears() -> void:
	var rack := mount_rack
	var slot := mount_slot
	var type := mount_type
	var preview := mount_visual
	mount_active = false
	mount_visual = null
	_screwing = false
	screw_progress = 0.0
	_last_screw_pct = -1
	_clear_screwdriver()
	_clear_preview_screws()
	mount_screw = 0
	if is_instance_valid(mount_ghost):
		mount_ghost.queue_free()
	mount_ghost = null
	var state := held_media
	held_device = ""
	_update_held()
	_hide_mount_hud()
	if is_instance_valid(rack):
		var installed: Node = rack.install_device(type, slot)
		if installed: Appliance.restore(installed,state)
	if is_instance_valid(preview):
		preview.queue_free()
	_restore_player_view(0.5)
	_message("Zamontowano %s na uszach (U%d)" % [device_label(type), slot + 1])

func _build_preview_screws() -> void:
	_clear_preview_screws()
	if not mount_removing:
		mount_rack.refresh_mounts(mount_slot, mount_type)
	_screw_sides = [[], []]
	for pivot in RailsFactory.add_screws(mount_visual):
		_screw_sides[0 if pivot.position.x < 0 else 1].append(pivot)
		pivot.visible = mount_removing
		pivot.get_meta("bore").visible = not mount_removing
		pivot.position.z = pivot.get_meta("z1" if mount_removing else "z0")


func _clear_preview_screws() -> void:
	for side in _screw_sides:
		for pivot in side:
			if is_instance_valid(pivot):
				pivot.position.z = pivot.get_meta("z1")
				pivot.rotation.z = 0.0
				pivot.scale = Vector3.ONE
				pivot.visible = true
				pivot.get_meta("bore").visible = false
	if not _screw_sides.is_empty() and is_instance_valid(mount_rack):
		mount_rack.refresh_mounts()
	_screw_sides.clear()


func _screw_target(side: int) -> Vector3:
	var z: float = mount_rack.front_z + RailsFactory.PLATE + RailsFactory.HEAD_HEIGHT
	z += RailsFactory.TRAVEL * (screw_progress if mount_removing else 1.0 - screw_progress)
	var x := -RailsFactory.EAR_X if side == 0 else RailsFactory.EAR_X
	return Vector3(x, mount_rack.slot_y(mount_slot) + RailsFactory.SCREW_DY, z)


func _focus_screw(side: int) -> void:
	if not is_instance_valid(player) or not is_instance_valid(mount_rack) or not is_instance_valid(player.cam):
		return
	_screwing = false
	var target := _screw_target(side)
	var offset := Vector3(-signf(target.x) * 0.095, 0.036, 0.31)
	var eye: Vector3 = mount_rack.to_global(target + offset)
	var yaw: float = mount_rack.global_rotation.y + atan2(offset.x, offset.z)
	var pitch := -atan2(offset.y, Vector2(offset.x, offset.z).length())
	_place_screwdriver(side)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", eye - Vector3.UP * player.cam.position.y, 0.5)
	tw.parallel().tween_property(player, "rotation:y", _nearest_yaw(yaw), 0.5)
	tw.parallel().tween_property(player.cam, "rotation:x", pitch, 0.5)
	tw.parallel().tween_property(player.cam, "fov", 35.0, 0.5)
	tw.tween_callback(_start_rail_side.bind(side))


func _start_rail_side(side: int) -> void:
	if not mount_active or (mount_kind != "rails" and mount_kind != "ears"):
		return
	_reveal_side_screws(side)
	_screwing = true
	_last_screw_pct = -1
	_message("Odkręć śruby [E] lub LPM" if mount_removing else "Dokręć śruby [E] lub LPM")
	_update_mount_hud()

func _reveal_side_screws(side: int) -> void:
	if side < 0 or side >= _screw_sides.size():
		return
	for p in _screw_sides[side]:
		if is_instance_valid(p):
			p.visible = true
			if mount_removing:
				continue
			p.scale = Vector3(0.2, 0.2, 0.2)
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(p, "scale", Vector3.ONE, 0.18)

func _tighten_screw(amount: float) -> void:
	if not _screwing or (mount_kind != "rails" and mount_kind != "ears"):
		return
	if amount <= 0.0:
		return
	screw_progress = minf(screw_progress + amount, 1.0)
	var spin_dir := -1.0 if mount_removing else 1.0
	_screw_spin += amount * TAU * 5.0 * spin_dir
	if is_instance_valid(_screwdriver):
		_place_screwdriver(mount_screw)
		var spin: Node3D = _screwdriver.get_node_or_null("Spin")
		if spin:
			spin.rotation.z = _screw_spin
	if mount_screw < _screw_sides.size():
		for p in _screw_sides[mount_screw]:
			if is_instance_valid(p):
				var z_from: float = float(p.get_meta("z1")) if mount_removing else float(p.get_meta("z0"))
				var z_to: float = float(p.get_meta("z0")) if mount_removing else float(p.get_meta("z1"))
				p.rotation.z = spin_dir * screw_progress * TAU * 4.0
				p.position.z = lerpf(z_from, z_to, screw_progress)
				p.get_meta("bore").visible = p.position.z > float(p.get_meta("z1")) + 0.0001
				p.visible = not (mount_removing and screw_progress >= 1.0)
	var pct := int(round(screw_progress * 100.0))
	if pct != _last_screw_pct:
		_last_screw_pct = pct
		_update_mount_hud()
	if screw_progress >= 1.0:
		_screwing = false
		_finish_rail_side()

func _finish_rail_side() -> void:
	mount_screw += 1
	if mount_screw < 2:
		mount_step = 2
		screw_progress = 0.0
		_last_screw_pct = -1
		_message("Lewa strona odkręcona - teraz prawa strona" if mount_removing else "Lewa strona dokręcona - teraz prawa strona")
		_focus_screw(mount_screw)
	elif mount_removing:
		_finish_remove()
	elif mount_kind == "ears":
		_message("Uszy przykręcone do szafy")
		_finish_ears()
	else:
		_message("Szyny przykręcone śrubokrętem")
		_finish_rails()

func _spawn_screwdriver() -> void:
	_clear_screwdriver()
	if not is_instance_valid(player) or not is_instance_valid(player.cam) or not is_instance_valid(mount_rack):
		return
	var root := Node3D.new()
	root.scale = Vector3(0.7, 0.7, 0.7)
	mount_rack.add_child(root)
	_screwdriver = root
	_place_screwdriver(0)

	var spin := Node3D.new()
	spin.name = "Spin"
	root.add_child(spin)

	var handle := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.021
	hc.bottom_radius = 0.027
	hc.height = 0.11
	hc.radial_segments = 16
	handle.mesh = hc
	handle.rotation.x = deg_to_rad(90.0)
	handle.position = Vector3(0, 0, 0.06)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.86, 0.42, 0.10)
	hm.roughness = 0.5
	handle.material_override = hm
	spin.add_child(handle)

	_hold_box(spin, Vector3(0.048, 0.010, 0.085), Vector3(0, 0, 0.06), Color(0.55, 0.23, 0.05))
	_hold_box(spin, Vector3(0.010, 0.010, 0.17), Vector3(0, 0, -0.065), Color(0.72, 0.74, 0.78))
	_hold_box(spin, Vector3(0.018, 0.018, 0.014), Vector3(0, 0, 0.0), Color(0.55, 0.57, 0.61))
	_hold_box(spin, Vector3(0.007, 0.007, 0.026), Vector3(0, 0, -0.16), Color(0.30, 0.30, 0.33))

	_hold_box(root, Vector3(0.055, 0.055, 0.085), Vector3(0.0, -0.015, 0.075), Color(0.82, 0.62, 0.50))
	_hold_box(root, Vector3(0.035, 0.035, 0.075), Vector3(0.035, -0.038, 0.10), Color(0.72, 0.52, 0.41))
	_hold_bar(root, Vector3(0.05, -0.06, 0.16), Vector3(0.22, -0.46, 0.32), 0.09, Color(0.17, 0.21, 0.29))

	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.14, 0.22)
	fill.light_color = Color(1.0, 0.95, 0.87)
	fill.light_energy = 0.18
	fill.omni_range = 0.7
	fill.shadow_enabled = false
	root.add_child(fill)

func _place_screwdriver(side: int) -> void:
	if not is_instance_valid(_screwdriver) or not is_instance_valid(mount_rack):
		return
	var target := _screw_target(side)
	var dir := Vector3(0.30 * signf(target.x), -0.37, 1.0).normalized()
	_screwdriver.position = target + dir * 0.121
	if _screwdriver.is_inside_tree():
		_screwdriver.look_at(mount_rack.to_global(target))

func _clear_screwdriver() -> void:
	if _screw_tween and _screw_tween.is_valid():
		_screw_tween.kill()
	_screw_tween = null
	if is_instance_valid(_screwdriver):
		_screwdriver.queue_free()
	_screwdriver = null

func _finish_rails() -> void:
	var rack := mount_rack
	var slot := mount_slot
	var preview := mount_visual
	mount_active = false
	mount_visual = null
	_screwing = false
	screw_progress = 0.0
	_last_screw_pct = -1
	_clear_screwdriver()
	_clear_preview_screws()
	mount_screw = 0
	if is_instance_valid(mount_ghost):
		mount_ghost.queue_free()
	mount_ghost = null
	held_device = ""
	_update_held()
	_hide_mount_hud()
	if is_instance_valid(rack):
		rack.install_rails(slot)
	if is_instance_valid(preview):
		preview.queue_free()
	_restore_player_view(0.5)
	_message("Przykręcono szyny montażowe (U%d)" % (slot + 1))

func _finish_device() -> void:
	var rack := mount_rack
	var slot := mount_slot
	var type := mount_type
	var dev := mount_visual
	mount_active = false
	mount_visual = null
	if is_instance_valid(mount_ghost):
		mount_ghost.queue_free()
	mount_ghost = null
	held_device = ""
	_update_held()
	_hide_mount_hud()
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	dev.position = Vector3(0.0, rack.device_y(type, slot), rack.device_z(type) + 0.62)
	dev.visible = true
	tw.tween_property(dev, "position", Vector3(0.0, rack.device_y(type, slot), rack.device_z(type)), 0.5)
	tw.parallel().tween_property(dev, "rotation", Vector3.ZERO, 0.5)
	_restore_player_view(0.55)
	await tw.finished
	if is_instance_valid(rack) and is_instance_valid(dev):
		rack.register_device(dev, type, slot)
		_message("Zamontowano %s na szynach (U%d)" % [device_label(type), slot + 1])

func _restore_player_view(dur: float) -> void:
	if not is_instance_valid(player):
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", _saved_pos, dur)
	tw.parallel().tween_property(player, "rotation:y", _nearest_yaw(_saved_rot), dur)
	tw.parallel().tween_property(player.cam, "rotation:x", _saved_pitch, dur)
	tw.parallel().tween_property(player.cam, "fov", _saved_fov, dur)
	tw.tween_callback(_end_mount_mode)

func _end_mount_mode() -> void:
	if is_instance_valid(player):
		player.input_locked = false
		if is_instance_valid(player.ray):
			player.ray.enabled = true
	mount_rack = null
	mount_type = ""
	mount_kind = ""
	mount_step = 0
	mount_screw = 0
	mount_removing = false
	_mount_uses_held_server = false
	_screwing = false
	screw_progress = 0.0
	_last_screw_pct = -1
	_clear_screwdriver()
	_clear_preview_screws()
	_hide_mount_hud()
	_update_held()

func _cancel_mount() -> void:
	if not mount_active:
		return
	mount_active = false
	if not mount_removing and is_instance_valid(mount_visual):
		if _mount_uses_held_server:
			# keep the bench-built server (with its components) instead of freeing it
			mount_visual.reparent(self, false)
			mount_visual.visible = false
			mount_visual.position = Vector3(0, -5, 0)
			mount_visual.rotation = Vector3.ZERO
			if mount_visual.has_method("set_interactive"):
				mount_visual.set_interactive(false)
			if mount_visual.has_method("set_loose_context"):
				mount_visual.set_loose_context(false)
			_held_server_node = mount_visual
			held_device = mount_visual.case_id
		else:
			mount_visual.queue_free()
	mount_visual = null
	mount_removing = false
	_mount_uses_held_server = false
	_screwing = false
	screw_progress = 0.0
	_last_screw_pct = -1
	_clear_screwdriver()
	_clear_preview_screws()
	mount_screw = 0
	if is_instance_valid(mount_ghost):
		mount_ghost.queue_free()
	mount_ghost = null
	_hide_mount_hud()
	_restore_player_view(0.45)
	_message("Przerwano")

func _hide_mount_hud() -> void:
	if is_instance_valid(mount_panel):
		mount_panel.visible = false

func _debug_rails_flow(step: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		return
	has_screwdriver = true
	var rack = _racks[1]
	if not rack.is_door_open():
		rack.toggle_door()
	await get_tree().create_timer(0.45).timeout
	held_device = "rails"
	_update_held()
	_start_mount_mode(rack)
	await get_tree().create_timer(0.5).timeout
	for i in range(step):
		if not mount_active:
			break
		if mount_kind == "rails" and mount_step > 0:
			_tighten_screw(1.0)
			await get_tree().create_timer(0.7).timeout
		else:
			_mount_advance()
			await get_tree().create_timer(0.6).timeout

func _debug_mount_flow(step: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		return
	has_screwdriver = true
	var rack = _racks[1]
	if not rack.is_door_open():
		rack.toggle_door()
	if rack.best_rail_slot() < 0:
		rack.install_rails(rack.first_install_slot())
	await get_tree().create_timer(0.45).timeout
	held_device = "server"
	_update_held()
	_start_mount_mode(rack)
	await get_tree().create_timer(0.5).timeout
	for i in range(step):
		if not mount_active:
			break
		_mount_advance()
		await get_tree().create_timer(0.4).timeout

func _debug_unmount_device_flow(step: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		return
	has_screwdriver = true
	var rack = _racks[1]
	if not rack.is_door_open():
		rack.toggle_door()
	if rack.last_device == null:
		rack.install_device("router", rack.first_free_no_rails())
	await get_tree().create_timer(0.45).timeout
	request_remove(rack)
	await get_tree().create_timer(0.7).timeout
	for i in range(step):
		if not mount_active:
			break
		_tighten_screw(1.0)
		await get_tree().create_timer(0.8).timeout

func _debug_unmount_rails_flow(step: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		return
	has_screwdriver = true
	var rack = _racks[1]
	if not rack.is_door_open():
		rack.toggle_door()
	if not rack.has_any_rails():
		rack.install_rails(rack.first_install_slot())
	await get_tree().create_timer(0.45).timeout
	request_remove(rack)
	await get_tree().create_timer(0.7).timeout
	for i in range(step):
		if not mount_active:
			break
		_tighten_screw(1.0)
		await get_tree().create_timer(0.8).timeout

func _debug_store_pick_flow() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var shelf: Node = null
	for c in get_children():
		var sc = c.get_script()
		if sc and str(sc.resource_path).ends_with("storage.gd"):
			shelf = c
			break
	if shelf == null or shelf._item_nodes.size() <= 4:
		print("[STORETEST] shelf not found")
		return
	var target: Node3D = shelf._item_nodes[4]
	var target_pos: Vector3 = target.global_position
	var front: Vector3 = shelf.global_transform.basis.z.normalized()
	var feet: Vector3 = target_pos + front * 1.35 + Vector3(0.0, -1.58, 0.0)
	player.input_locked = true
	player.velocity = Vector3.ZERO
	player.global_position = feet
	var look_dir: Vector3 = -front
	player.global_transform = Transform3D(Basis.looking_at(look_dir, Vector3.UP), feet)
	player.cam.rotation = Vector3.ZERO
	await get_tree().process_frame
	await get_tree().process_frame
	print("[STORETEST] aimed=", shelf._aimed_index(), " expected=4 prompt=", shelf.get_prompt())
	shelf.interact(player)
	print("[STORETEST] held=", held_device, " screwdriver=", has_screwdriver)
	shelf.interact(player)
	print("[STORETEST] returned=", held_device == "" and shelf.items[4] == "router" and shelf._item_nodes[4].is_visible_in_tree())

func _debug_sidepanel_flow() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		print("[SIDETEST] no racks")
		return
	var rack = _racks[1]
	var panel: Node3D = null
	for c in rack.get_children():
		var sc = c.get_script()
		if sc and str(sc.resource_path).ends_with("side_panel.gd") and float(c.side) > 0.0:
			panel = c
			break
	if panel == null:
		print("[SIDETEST] panel not found")
		return
	print("[SIDETEST] start removed=", panel.removed, " loose=", panel._loose, " held=", held_device)
	panel.interact(player)
	await get_tree().create_timer(0.6).timeout
	print("[SIDETEST] after remove held=", held_device, " panel_is_held=", _held_side_panel == panel, " parts_visible=", panel._parts.visible)
	_drop_held()
	await get_tree().create_timer(0.3).timeout
	print("[SIDETEST] after drop held=", held_device, " loose=", panel._loose, " parts_visible=", panel._parts.visible, " parent_is_scene=", panel.get_parent() == get_tree().current_scene)
	panel.interact(player)
	await get_tree().process_frame
	print("[SIDETEST] after pickup held=", held_device, " loose=", panel._loose, " parts_visible=", panel._parts.visible)
	install_held_side_panel(rack)
	await get_tree().create_timer(0.5).timeout
	print("[SIDETEST] after reinstall held=", held_device, " removed=", panel.removed, " loose=", panel._loose, " parts_visible=", panel._parts.visible, " parent_is_rack=", panel.get_parent() == rack)

func _debug_server_build_flow() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _racks.size() < 2:
		print("[SERVERTEST] no racks")
		return
	has_screwdriver = true
	var rack = _racks[1]
	if not rack.is_door_open():
		rack.toggle_door()
	if rack.last_device == null:
		rack.install_device("server", rack.first_install_slot())
	await get_tree().create_timer(0.3).timeout
	rack.toggle_slide()
	await get_tree().create_timer(0.5).timeout
	var server = rack.last_device
	if server == null:
		print("[SERVERTEST] no server")
		return
	server.part_interact(server._lid_body, player)
	await get_tree().create_timer(0.5).timeout
	print("[SERVERTEST] rack_lid_blocked=", not server.is_lid_open())
	if not request_remove(rack) or not place_server_on_bench(_service_bench) or not server.service_detach_lid():
		print("[SERVERTEST] bench transfer failed")
		return
	print("[SERVERTEST] lid_open=", server.is_lid_open())
	var seq := [["motherboard", "motherboard"], ["cpu", "cpu"], ["cpu", "paste"], ["cooler", "cooler"], ["ram0", "ram"], ["ram1", "ram"], ["nic", "nic"], ["pcie", "gpu"], ["psu0", "psu"], ["psu1", "psu"], ["fan0", "fan"], ["fan1", "fan"], ["bay0", "ssd_adapter"], ["bay0", "ssd"], ["bay1", "hdd_sled"], ["bay1", "hdd"]]
	for step in seq:
		held_device = step[1]
		_update_held()
		server.part_interact(server._parts[step[0]], player)
		await get_tree().create_timer(0.08).timeout
		print("[SERVERTEST] install ", step[0], " held_after=", held_device)
		if server.needs_screws(step[0]):
			for si in range(4):
				server.part_interact(server._parts[step[0]], player)
				await get_tree().process_frame
			print("[SERVERTEST] ", step[0], "_screw=", server._slots[step[0]].get("screw", 0.0))
	# CPU removal must be blocked while cooler is installed
	server.part_interact(server._parts["cpu"], player)
	await get_tree().process_frame
	print("[SERVERTEST] cpu_blocked_by_cooler=", server._slots["cpu"].comp == "cpu", " held=", held_device)
	# remove cooler, then CPU
	for i in range(4):
		server.part_interact(server._parts["cooler"], player)
	await get_tree().process_frame
	print("[SERVERTEST] cooler_removed held=", held_device)
	held_device = ""
	_update_held()
	server.part_interact(server._parts["cpu"], player)
	await get_tree().process_frame
	print("[SERVERTEST] cpu_removed held=", held_device, " cpu_comp=", server._slots["cpu"].comp)
	held_device = ""
	_update_held()
	# park the camera above the bench for the debug screenshot
	var sc: Vector3 = server.global_position
	var eye: Vector3 = sc + Vector3(0.55, 0.30, 0.80)
	var feet: Vector3 = eye + Vector3(0.0, -1.58, 0.0)
	player.input_locked = true
	player.velocity = Vector3.ZERO
	player.global_position = feet
	player.global_transform = Transform3D(Basis.looking_at((sc - eye).normalized(), Vector3.UP), feet)
	player.cam.rotation = Vector3.ZERO
	player.cam.fov = 60.0

func _debug_bench_flow() -> void:
	has_screwdriver = true
	await get_tree().process_frame
	await get_tree().process_frame
	var bench = _service_bench
	if bench == null or not is_instance_valid(bench):
		print("[BENCHTEST] bench not found")
		return
	held_device = "server"
	_update_held()
	print("[BENCHTEST] place=", place_server_on_bench(bench), " held=", held_device)
	await get_tree().process_frame
	var server = bench.placed_server
	if server == null:
		print("[BENCHTEST] no placed server")
		return
	server.part_interact(server._lid_body, player)
	await get_tree().create_timer(0.5).timeout
	print("[BENCHTEST] lid_open=", server.is_lid_open())
	print("[BENCHTEST] service_active_after_lid_click=", service_active)
	exit_service_mode()
	await get_tree().create_timer(0.6).timeout
	print("[BENCHTEST] service_active_after_exit=", service_active)
	held_device = "motherboard"
	_update_held()
	server.part_interact(server._parts["motherboard"], player)
	await get_tree().process_frame
	print("[BENCHTEST] motherboard_comp=", server._slots["motherboard"].comp, " held=", held_device)
	for si in range(4):
		server.part_interact(server._parts["motherboard"], player)
		await get_tree().process_frame
	print("[BENCHTEST] motherboard_screw=", server._slots["motherboard"].get("screw", 0.0))
	has_screwdriver = false
	held_device = "psu"
	_update_held()
	server.part_interact(server._parts["psu0"], player)
	print("[BENCHTEST] psu_inserted=", held_device == "" and server._secured("psu0"))
	server.part_interact(server._parts["psu0"], player)
	print("[BENCHTEST] psu_released=", held_device == "psu" and not server._occupied("psu0"))
	server.part_interact(server._parts["psu0"], player)
	has_screwdriver = true
	print("[BENCHTEST] take=", take_bench_server(bench), " held=", held_device, " same_node=", _held_server_node == server)
	_drop_held()
	await get_tree().process_frame
	print("[BENCHTEST] after_drop held=", held_device, " loose_ctx=", server._loose_context, " chassis_layer=", server._chassis_body.collision_layer)
	server.part_interact(server._chassis_body, player)
	await get_tree().process_frame
	print("[BENCHTEST] after_floor_pickup held=", held_device, " same_node=", _held_server_node == server, " motherboard_preserved=", server._slots["motherboard"].comp == "motherboard")
	print("[BENCHTEST] replace=", place_server_on_bench(bench), " motherboard_preserved=", server._slots["motherboard"].comp == "motherboard")
	# service mode: lay CPU + paste on the bench, enter via the lid, ghost-place both
	held_device = "cpu"
	_update_held()
	print("[BENCHTEST] place_cpu_on_bench=", place_component_on_bench(bench), " bench_parts=", bench.part_pickups.size())
	held_device = "paste"
	_update_held()
	print("[BENCHTEST] place_paste_on_bench=", place_component_on_bench(bench), " bench_parts=", bench.part_pickups.size())
	server.part_interact(server._lid_body, player)
	await get_tree().create_timer(0.7).timeout
	print("[BENCHTEST] service_active=", service_active)
	var cpu_pickup = null
	var paste_pickup = null
	for p in bench.part_pickups:
		if str(p.device_type) == "cpu":
			cpu_pickup = p
		elif str(p.device_type) == "paste":
			paste_pickup = p
	if cpu_pickup != null:
		_service_pickup_ghost_from_bench(cpu_pickup)
		print("[BENCHTEST] ghost_cpu_place=", _service_place_ghost_at("cpu"), " cpu_comp=", server._slots["cpu"].comp)
	if paste_pickup != null:
		_service_pickup_ghost_from_bench(paste_pickup)
		print("[BENCHTEST] ghost_paste_place=", _service_place_ghost_at("cpu"), " paste=", server._slots["cpu"].get("paste", false))
	# extraction + reinsertion of the CPU through the ghost hand
	print("[BENCHTEST] extract_cpu=", _service_take_out_to_ghost("cpu"), " held=", service_held_type)
	print("[BENCHTEST] replace_cpu=", _service_place_ghost_at("cpu"), " cpu_comp=", server._slots["cpu"].comp)
	# unscrew the motherboard in service mode, then screw it back
	_service_take_out_to_ghost("cpu")
	spawn_bench_part("cpu", bench)
	_service_reset_held(false)
	service_unscrew_slot = "motherboard"
	for i in range(4):
		_service_screw_tick(0.3)
	print("[BENCHTEST] after_unscrew held=", service_held_type, " mb_screw=", server._slots["motherboard"].get("screw", 1.0), " mb_comp=", server._slots["motherboard"].comp)
	print("[BENCHTEST] replace_mb_loose=", _service_place_ghost_at("motherboard"))
	for i in range(4):
		_service_screw_tick(0.3)
	print("[BENCHTEST] mb_rescrewed=", server._slots["motherboard"].get("screw", 0.0))
	print("[BENCHTEST] incompatible_blocked=", not server.install_into("cpu2", "cpu_amd"))
	print("[BENCHTEST] second_cpu=", server.install_into("cpu2", "cpu"), " paste=", server.apply_paste("cpu2"), " cooler=", server.install_into("cooler2", "cooler"))
	print("[BENCHTEST] nic=", server.install_into("nic", "nic"), " gpu=", server.install_into("pcie", "gpu"), " nvme=", server.install_into("nvme", "nvme"))
	# Verify that the two extra LAN ports follow the physical expansion card.
	var before: int = server.lan_port_count()
	_service_remove_to_bench("nic")
	var after: int = server.lan_port_count()
	var nic = bench.part_pickups.back()
	if nic.device_type == "nic":
		_service_pickup_ghost_from_bench(nic)
		_service_place_ghost_at("nic")
	print("[BENCHTEST] nic_on_bench_and_back=", before == 3 and after == 1 and server.lan_port_count() == 3)
	print("[BENCHTEST] loose_cooler_blocks_cover=", not server.service_attach_lid())
	service_screw_slot = "cooler2"
	_service_screw_tick(1.2)
	_service_remove_to_bench("cooler2")
	_service_process(1.2)
	print("[BENCHTEST] awaits_unscrewing=", server._secured("cooler2") and _service_to_bench)
	_service_screw_tick(1.2)
	print("[BENCHTEST] removed_cooler=", not server._occupied("cooler2") and bench.part_pickups.back().device_type == "cooler")
	_service_remove_to_bench("pcie")
	print("[BENCHTEST] ram_slots=", server.candidate_slots("ram").size(), " adapter=", server.install_into("pcie", "nvme_card"))
	for bay in server.M2_SLOTS:
		server.install_into(bay, "nvme")
	print("[BENCHTEST] nvme_full=", server.candidate_slots("nvme").is_empty(), " adapter_blocked=", server.take_out("pcie") == "")
	_update_service_hud()
	print("[BENCHTEST] service_active_at_shot=", service_active)
	# park the camera fully top-down, zoomed in, for the screenshot (mode stays on)
	var sc: Vector3 = server.global_position
	var eye: Vector3 = sc + Vector3(0.0, 0.95, 0.02)
	var feet: Vector3 = eye + Vector3(0.0, -1.58, 0.0)
	player.input_locked = true
	player.velocity = Vector3.ZERO
	player.global_position = feet
	player.rotation = Vector3.ZERO
	player.cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	player.cam.fov = 50.0

func _unhandled_input(event: InputEvent) -> void:
	if service_active:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_F:
					_service_toggle_view()
				KEY_ESCAPE:
					exit_service_mode()
				KEY_Q:
					if service_held_type != "":
						_service_put_held_on_bench()
					else:
						exit_service_mode()
				KEY_E:
					if service_screw_slot == "" and service_unscrew_slot == "":
						_service_click()
				KEY_R:
					_service_remove_to_bench(_service_hover_slot(get_viewport().get_mouse_position()))
				_:
					return
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion and _svc_rmb_active:
			_svc_rmb_moved += absf(event.relative.x) + absf(event.relative.y)
			if _svc_front:
				return
			_svc_orbit_yaw -= event.relative.x * 0.009
			_svc_orbit_pitch = clampf(_svc_orbit_pitch - event.relative.y * 0.007, deg_to_rad(10.0), deg_to_rad(84.0))
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_svc_rmb_active = true
				_svc_rmb_moved = 0.0
			else:
				if _svc_rmb_active and _svc_rmb_moved < 3.0 and _service_to_bench:
					service_server.set_slot_screw(service_unscrew_slot, _service_original_screw)
					service_unscrew_slot = ""
					_service_to_bench = false
					_update_service_hud()
					_message("Anulowano demontaż")
				elif _svc_rmb_active and _svc_rmb_moved < 3.0 and service_held_type != "":
					_service_reset_held(true)
					_message("Część wróciła na miejsce")
				_svc_rmb_active = false
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_svc_cam_fov_target = clampf(_svc_cam_fov_target - 4.0, 28.0, 75.0)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_svc_cam_fov_target = clampf(_svc_cam_fov_target + 4.0, 28.0, 75.0)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_service_click(event.position)
			get_viewport().set_input_as_handled()
		return
	if mount_active:
		if mount_kind == "rails" and mount_step >= 1:
			if event is InputEventKey and event.pressed and not event.echo:
				if event.keycode == KEY_ESCAPE or event.keycode == KEY_Q:
					_cancel_mount()
					get_viewport().set_input_as_handled()
			elif event is InputEventMouseMotion and _screwing:
				_tighten_screw(event.relative.length() * 0.0012)
				get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE, KEY_Q:
					_cancel_mount()
				KEY_E:
					_mount_advance()
				KEY_UP, KEY_W:
					_move_mount_slot(1)
				KEY_DOWN, KEY_S:
					_move_mount_slot(-1)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_move_mount_slot(1)
				get_viewport().set_input_as_handled()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_move_mount_slot(-1)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Q:
		if held_device != "":
			_drop_held()
