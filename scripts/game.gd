extends Node3D

const PlayerScript := preload("res://scripts/player.gd")
const RackScript := preload("res://scripts/rack.gd")
const SupplyScript := preload("res://scripts/supply.gd")
const DoorScript := preload("res://scripts/door.gd")
const SocketScript := preload("res://scripts/socket.gd")
const TrunkingScript := preload("res://scripts/trunking.gd")
const StorageScript := preload("res://scripts/storage.gd")
const ToolScript := preload("res://scripts/toolbox.gd")
const RailsSupplyScript := preload("res://scripts/rails_supply.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const DeviceFactory := preload("res://scripts/device_factory.gd")
const ServiceBenchScript := preload("res://scripts/service_bench.gd")

const COMPONENT_TYPES := ["motherboard", "motherboard_dual", "motherboard_amd", "cpu", "cpu_amd", "cooler", "ram", "nic", "raid", "psu", "fan", "ssd", "hdd", "hdd_sled", "paste", "atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]

const MODEL_LAMP := preload("res://assets/models/desk_lamp.glb")
const MODEL_MOUSE := preload("res://assets/models/mouse.glb")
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
const MODEL_POWERBOX := preload("res://assets/external/power_box_01/model.gltf")

# assets from the user's Fab download (converted to GLB)
const FAB_CHAIR := preload("res://assets/external/fab/office_chair.glb")
const FAB_BOOKCASE := preload("res://assets/external/fab/victorian_bookcase.glb")
const FAB_OUTLETS := preload("res://assets/external/fab/outlets.glb")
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
var held_device := ""
var _held_side_panel: Node3D
var _held_server_node: Node3D
var _service_bench: Node3D
var service_active := false
var service_server: Node3D
var service_panel: Panel
var service_list: VBoxContainer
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
var service_cable_start := ""
var service_cable_preview: Node3D
var _svc_driver: Node3D
var _svc_driver_spin: Node3D
var _svc_last_pct := -1
var _svc_last_preview_pt := Vector3(1e9, 0.0, 0.0)
var _svc_highlight: MeshInstance3D
var _held_visual: Node3D
var has_screwdriver := false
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
var _screw_holes: Array = []
var _screw_focus_x := 0.238
var _screw_focus_dy := 0.020
var _screw_focus_wz := 0.470
var _screw_z0 := 0.4475
var _screw_z1 := 0.4435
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
var mat_ceiling: StandardMaterial3D

var tex_keyboard: Texture2D
var tex_screens: Array = []
var tex_poster_net: Texture2D
var tex_poster_safety: Texture2D
var tex_poster_logo: Texture2D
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

func _ready() -> void:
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

func _process(delta: float) -> void:
	_update_clock(delta)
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
	tex_keyboard = _try_load("res://assets/textures/keyboard.png")
	tex_poster_net = _try_load("res://assets/textures/poster_network.png")
	tex_poster_safety = _try_load("res://assets/textures/poster_safety.png")
	tex_poster_logo = _try_load("res://assets/textures/poster_logo.png")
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
	get_tree().quit()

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
	_add_window_dressing()

	# player's executive office zone
	_add_room_sign("TWOJE BIURO", Vector3(0.8, 2.98, -7.90), 0.0, 1.3)
	_add_clock(Vector3(2.15, 2.58, -7.87))
	_add_water_cooler(Vector3(8.3, 0.0, -7.0))
	_add_extinguisher(Vector3(-8.55, 0.0, -2.2))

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
	_box(Vector3(5.6, 0.02, 5.4), Vector3(-6.2, 0.02, -5.3), Color(0.16, 0.17, 0.19), 0.0, 0.9)
	for i in range(1, 5):
		_box(Vector3(5.6, 0.005, 0.02), Vector3(-6.2, 0.033, -8.0 + i * 1.08), Color(0.09, 0.09, 0.11))
	for i in range(1, 5):
		_box(Vector3(0.02, 0.005, 5.4), Vector3(-9.0 + i * 1.12, 0.033, -5.3), Color(0.09, 0.09, 0.11))

	# enclosing walls (solid): right wall + front wall with a doorway
	_box_mat(Vector3(0.2, ROOM_H, 5.6), Vector3(-3.3, ROOM_H * 0.5, -5.3), mat_wall)
	_box_mat(Vector3(4.4, ROOM_H, 0.2), Vector3(-6.8, ROOM_H * 0.5, -2.6), mat_wall)
	_box_mat(Vector3(0.3, ROOM_H, 0.2), Vector3(-3.45, ROOM_H * 0.5, -2.6), mat_wall)
	_box_mat(Vector3(1.0, ROOM_H - 2.1, 0.2), Vector3(-4.1, (ROOM_H + 2.1) * 0.5, -2.6), mat_wall)

	# doorway frame
	_box(Vector3(0.08, 2.1, 0.26), Vector3(-4.6, 1.05, -2.6), frame, 0.4, 0.5)
	_box(Vector3(0.08, 2.1, 0.26), Vector3(-3.6, 1.05, -2.6), frame, 0.4, 0.5)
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

	# overhead cable trays running into the room
	for cx in [-7.6, -5.2]:
		_box(Vector3(0.12, 0.05, 5.2), Vector3(cx, 2.95, -5.3), Color(0.5, 0.4, 0.18), 0.6, 0.4)
		for ci in range(5):
			_box(Vector3(0.04, 0.04, 4.9), Vector3(cx - 0.04 + ci * 0.016, 2.9, -5.3), Color(0.1, 0.1, 0.12))

	# NOC display on the back wall (right of the racks)
	_box(Vector3(1.7, 1.05, 0.06), Vector3(-4.35, 1.9, -7.95), Color(0.05, 0.06, 0.08), 0.3, 0.5)
	var screen := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(1.55, 0.9, 0.03)
	screen.mesh = sb
	screen.position = Vector3(-4.35, 1.9, -7.9)
	if tex_screens.size() > 1:
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = tex_screens[1]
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
	_box(Vector3(0.3, 0.45, 0.95), Vector3(-3.6, 2.6, -6.6), Color(0.7, 0.71, 0.73), 0.2, 0.6)
	for i in range(5):
		_box(Vector3(0.02, 0.02, 0.8), Vector3(-3.78, 2.46 + i * 0.05, -6.6), Color(0.38, 0.38, 0.4))

	# distribution board
	_add_power_box(Vector3(-3.28, 1.65, -6.2), -90.0, 1.0)

	var names := ["RACK A1", "RACK A2", "RACK B1", "RACK B2"]
	var xs := [-8.5, -7.6, -6.7, -5.8]
	for i in names.size():
		var rack = RackScript.new()
		rack.rack_name = names[i]
		rack.position = Vector3(xs[i], 0.0, -7.4)
		add_child(rack)
		rack.interacted.connect(_on_rack_interacted)
		_racks.append(rack)

	var toolbox = ToolScript.new()
	toolbox.position = Vector3(-6.95, 0.0, -3.15)
	toolbox.rotation.y = deg_to_rad(28.0)
	add_child(toolbox)

	var rails_supply = RailsSupplyScript.new()
	rails_supply.position = Vector3(-5.45, 0.0, -4.05)
	rails_supply.rotation.y = deg_to_rad(12.0)
	add_child(rails_supply)
	rails_supply.interacted.connect(_on_rails_supply_interacted)
	_rails_supply = rails_supply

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
	_box(Vector3(0.24, 2.1, 0.08), Vector3(3.2, 1.05, 3.3), frame, 0.4, 0.5)
	_box(Vector3(0.24, 2.1, 0.08), Vector3(3.2, 1.05, 4.4), frame, 0.4, 0.5)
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
	_add_boss_desk(Vector3(7.0, 0.0, 5.4), 90.0)
	_add_chair(Vector3(8.35, 0.0, 5.4), -90.0)
	_add_bookshelf(Vector3(4.6, 0.0, 2.65), 0.0, 2.0, 2.05)
	_add_outlets(Vector3(3.28, 1.15, 4.6), -90.0, 1.0)
	_add_outlets(Vector3(2.90, 1.15, -7.90), 0.0, 1.0)

	# ---- employee desks on the left wall ----
	for dz in [-0.9, 1.3]:
		_add_desk(Vector3(-8.30, 0.0, dz), 90.0, false)
		_add_chair(Vector3(-7.05, 0.0, dz), -90.0)

	# ---- player's private office ----
	_add_player_office()

	# ---- wall cable trunking + LAN sockets (sockets sit centred on the cover) ----
	var back_trunk = _add_trunking(Vector3(0.8, 1.55, -7.90), 0.0, 3.2)
	_mount_socket(back_trunk, true)
	_mount_socket(back_trunk, false)
	var side_trunk = _add_trunking(Vector3(-8.995, 1.26, 0.65), 90.0, 4.9)
	_mount_socket(side_trunk, true)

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
	_box(Vector3(0.24, 2.1, 0.08), Vector3(-3.4, 1.05, 3.3), frame, 0.4, 0.5)
	_box(Vector3(0.24, 2.1, 0.08), Vector3(-3.4, 1.05, 4.4), frame, 0.4, 0.5)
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
	_add_room_sign("MAGAZYN", Vector3(-8.72, 2.62, 5.15), 90.0, 1.25)
	_add_storage_details()
	# modular storage cabinet against the partition (Poly Haven CC0)
	_add_outlets(Vector3(-8.65, 1.30, 2.52), 180.0, 1.0)
	_panel_light(Vector3(-6.2, ROOM_H - 0.02, 5.0))

func _add_storage_details() -> void:
	var steel := Color(0.33, 0.35, 0.39)
	var dark := Color(0.10, 0.11, 0.13)
	var yellow := Color(0.80, 0.63, 0.16)
	# dark tool wall + pegboard on the back wall
	_mesh(self, Vector3(3.55, 1.65, 0.035), Vector3(-6.35, 1.52, 2.485), Color(0.16, 0.18, 0.21), 0.15, 0.72)
	_mesh(self, Vector3(3.35, 1.45, 0.025), Vector3(-6.35, 1.50, 2.515), Color(0.25, 0.27, 0.30), 0.35, 0.55)
	for i in range(12):
		_mesh(self, Vector3(3.25, 0.012, 0.012), Vector3(-6.35, 0.86 + i * 0.108, 2.532), Color(0.12, 0.13, 0.15), 0.2, 0.65)
	for i in range(16):
		_mesh(self, Vector3(0.012, 1.36, 0.012), Vector3(-7.88 + i * 0.20, 1.50, 2.532), Color(0.12, 0.13, 0.15), 0.2, 0.65)
	_add_room_sign("NARZĘDZIA", Vector3(-6.35, 2.44, 2.50), 0.0, 1.35)
	# hanging tools
	for i in range(4):
		var x := -7.45 + i * 0.24
		_cyl(self, 0.017, 0.10, Vector3(x, 1.58, 2.57), [Color(0.62, 0.12, 0.10), Color(0.13, 0.34, 0.62), Color(0.78, 0.60, 0.12), Color(0.14, 0.48, 0.24)][i])
		_cyl(self, 0.004, 0.13, Vector3(x, 1.465, 2.57), Color(0.72, 0.73, 0.76))
		_cyl(self, 0.009, 0.012, Vector3(x, 1.398, 2.57), Color(0.10, 0.10, 0.12), PI * 0.5)
	# wrench and hammer silhouettes
	_mesh(self, Vector3(0.030, 0.30, 0.018), Vector3(-6.55, 1.52, 2.57), Color(0.55, 0.57, 0.60), 0.75, 0.3)
	_mesh(self, Vector3(0.10, 0.075, 0.022), Vector3(-6.55, 1.69, 2.57), Color(0.55, 0.57, 0.60), 0.75, 0.3)
	_mesh(self, Vector3(0.032, 0.30, 0.020), Vector3(-6.15, 1.50, 2.57), Color(0.42, 0.27, 0.13), 0.0, 0.7)
	_mesh(self, Vector3(0.18, 0.055, 0.05), Vector3(-6.15, 1.66, 2.57), Color(0.24, 0.25, 0.27), 0.7, 0.35)
	# safety vest and hard hat
	_mesh(self, Vector3(0.38, 0.52, 0.035), Vector3(-5.62, 1.44, 2.555), Color(0.86, 0.60, 0.10), 0.0, 0.82)
	_mesh(self, Vector3(0.38, 0.045, 0.040), Vector3(-5.62, 1.47, 2.552), Color(0.92, 0.92, 0.86), 0.0, 0.7)
	var hat := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.14
	hat.mesh = hs
	hat.position = Vector3(-5.02, 1.66, 2.57)
	hat.scale = Vector3(1.0, 0.65, 0.55)
	hat.material_override = _mat(Color(0.90, 0.88, 0.78), 0.0, 0.5)
	add_child(hat)
	_mesh(self, Vector3(0.24, 0.018, 0.16), Vector3(-5.02, 1.60, 2.58), Color(0.70, 0.68, 0.60), 0.0, 0.55)
	# detailed workbench (Blender model) with collision
	_spawn_model(MODEL_WORKBENCH, self, Vector3(-6.35, 0.0, 2.94), 0.0, 1.0)
	_add_collider(self, Vector3(2.78, 0.96, 0.86), Vector3(-6.35, 0.48, 2.94))
	var bench = ServiceBenchScript.new()
	bench.position = Vector3(-5.85, 0.96, 3.05)
	add_child(bench)
	_service_bench = bench
	# toolbox, spools and small parts sitting on the bench top
	_mesh(self, Vector3(0.48, 0.17, 0.26), Vector3(-7.45, 1.015, 2.92), Color(0.55, 0.12, 0.11), 0.35, 0.45)
	_mesh(self, Vector3(0.16, 0.025, 0.04), Vector3(-7.45, 1.11, 3.03), Color(0.10, 0.10, 0.11), 0.6, 0.35)
	# yellow floor safety markings and mat
	_mesh(self, Vector3(4.25, 0.008, 0.09), Vector3(-6.35, 0.016, 3.48), yellow, 0.0, 0.7)
	_mesh(self, Vector3(0.09, 0.008, 1.85), Vector3(-4.28, 0.016, 4.40), yellow, 0.0, 0.7)
	_mesh(self, Vector3(2.55, 0.010, 1.30), Vector3(-6.35, 0.012, 4.35), Color(0.14, 0.15, 0.17), 0.0, 0.95)

func _add_trunking(pos: Vector3, rot_y: float, length: float) -> Node:
	var t = TrunkingScript.new()
	t.length = length
	t.position = pos
	t.rotation.y = deg_to_rad(rot_y)
	add_child(t)
	return t

func _mount_socket(trunk: Node, wired := true) -> Node:
	var s = SocketScript.new()
	s.wired = wired
	s.installed = true
	s.ports = 2
	s.trunk = trunk
	trunk.mount_socket(s)
	return s

func mount_socket_on(trunk: Node) -> void:
	if held_device != "lan_socket":
		return
	if trunk.cable_count() + 2 > 8:
		_message("W maskownicy nie ma już wolnych par")
		return
	var s = _mount_socket(trunk, false)
	held_device = ""
	_update_held()
	_message("Domontowano gniazdo 2×RJ45 na maskownicy - dodano 2 kable")

func trunk_cable_count() -> int:
	var total := 0
	for c in get_children():
		var sc = c.get_script()
		if sc and str(sc.resource_path).ends_with("trunking.gd"):
			total += c.cable_count()
	return total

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
	# top with edge banding
	_mesh(root, Vector3(2.52, 0.075, 1.20), Vector3(0, 0.760, 0), wood, 0.02, 0.33)
	_mesh(root, Vector3(2.56, 0.020, 1.24), Vector3(0, 0.718, 0), wood_edge, 0.05, 0.30)
	_mesh(root, Vector3(2.36, 0.016, 1.10), Vector3(0, 0.804, 0), wood_dark, 0.0, 0.42)
	_mesh(root, Vector3(2.44, 0.006, 1.16), Vector3(0, 0.813, 0), wood_edge, 0.05, 0.30)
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
	# cable grommet + tray
	_cyl(root, 0.052, 0.014, Vector3(0, 0.822, -0.30), Color(0.055, 0.055, 0.065), PI * 0.5)
	_mesh(root, Vector3(1.55, 0.035, 0.34), Vector3(-0.15, 0.685, -0.26), Color(0.09, 0.10, 0.12), 0.2, 0.6)
	# monitors
	if dual:
		_add_monitor(root, Vector3(-0.37, 0.800, -0.20), 0, 1.0)
		_add_monitor(root, Vector3(0.37, 0.800, -0.20), 1, 1.0)
	else:
		_add_monitor(root, Vector3(0, 0.800, -0.20), 0, 1.18)
	# input devices
	_add_keyboard(root, Vector3(0, 0.812, 0.105))
	# papers, notebook, pen cup, mug
	_mesh(root, Vector3(0.28, 0.010, 0.36), Vector3(-0.70, 0.818, 0.22), Color(0.93, 0.93, 0.90), 0.0, 0.4)
	_mesh(root, Vector3(0.25, 0.008, 0.32), Vector3(-0.67, 0.829, 0.20), Color(0.88, 0.89, 0.86), 0.0, 0.4)
	_mesh(root, Vector3(0.24, 0.020, 0.31), Vector3(0.68, 0.821, 0.18), Color(0.10, 0.13, 0.20), 0.1, 0.5)
	_cyl(root, 0.045, 0.105, Vector3(0.93, 0.865, 0.08), Color(0.92, 0.92, 0.90))
	_cyl(root, 0.052, 0.060, Vector3(-0.98, 0.842, 0.03), Color(0.16, 0.18, 0.22))
	for i in range(3):
		_cyl(root, 0.006, 0.16, Vector3(-0.98 + (i - 1) * 0.020, 0.93, 0.03), Color(0.15 + i * 0.2, 0.18, 0.30), 0.0)
	# phone
	_mesh(root, Vector3(0.24, 0.045, 0.18), Vector3(0.95, 0.842, -0.22), Color(0.08, 0.09, 0.11), 0.3, 0.45)
	_mesh(root, Vector3(0.20, 0.035, 0.055), Vector3(0.95, 0.875, -0.27), Color(0.12, 0.13, 0.15), 0.35, 0.4)
	# lamp and nameplate
	_add_lamp(root, Vector3(-1.02, 0.818, -0.27))
	_mesh(root, Vector3(0.34, 0.012, 0.12), Vector3(0.90, 0.818, 0.30), Color(0.12, 0.10, 0.08), 0.2, 0.45)
	var nl := Label3D.new()
	nl.text = "DYREKTOR" if not dual else "TY"
	nl.font_size = 36
	nl.pixel_size = 0.00055
	nl.position = Vector3(0.90, 0.828, 0.36)
	nl.modulate = Color(0.85, 0.76, 0.52)
	root.add_child(nl)
	_add_collider(root, Vector3(2.56, 0.82, 1.24), Vector3(0, 0.41, 0))

func _add_bookshelf(pos: Vector3, rot_y: float, width := 2.0, height := 2.05) -> void:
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
	_add_collider(self, Vector3(1.95, 1.95, 0.95), pos + Vector3(0.51, 0.97, 0.31))

func _add_cupboard(pos: Vector3, rot_y: float, model_scale := 0.6) -> void:
	var model := _spawn_single(FAB_CUPBOARD, "cube_002", pos, rot_y, model_scale)
	model.name = "Cupboard"
	var wood := _mat(Color(0.30, 0.19, 0.10), 0.03, 0.5)
	for c in model.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_override = wood
	_add_collider(self, Vector3(0.9 * model_scale, 1.7 * model_scale, 0.6 * model_scale), pos + Vector3(0, 0.85 * model_scale, 0))

func _add_outlets(pos: Vector3, rot_y: float, model_scale := 1.0) -> void:
	_spawn_model(FAB_OUTLETS, self, pos, rot_y, model_scale)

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

func _add_credenza(pos: Vector3, rot_y: float, width := 2.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)
	var wood := Color(0.24, 0.15, 0.09)
	var wood_lt := Color(0.33, 0.22, 0.13)
	var wood_dark := Color(0.14, 0.09, 0.05)
	_mesh(root, Vector3(width, 0.66, 0.46), Vector3(0, 0.42, 0), wood, 0.02, 0.4)
	_mesh(root, Vector3(width + 0.05, 0.035, 0.50), Vector3(0, 0.755, 0), wood_lt, 0.03, 0.35)
	_mesh(root, Vector3(width - 0.06, 0.05, 0.42), Vector3(0, 0.075, 0), wood_dark, 0.0, 0.55)
	for lx in [-1.0, 1.0]:
		_mesh(root, Vector3(0.06, 0.14, 0.38), Vector3(lx * (width * 0.5 - 0.05), 0.07, 0), wood_dark, 0.2, 0.5)
	var doors := 3 if width > 1.7 else 2
	var dw := (width - 0.12) / doors
	for i in range(doors):
		var dx := -width * 0.5 + 0.06 + dw * (i + 0.5)
		_mesh(root, Vector3(dw - 0.020, 0.48, 0.016), Vector3(dx, 0.47, 0.235), wood_lt, 0.02, 0.38)
		_mesh(root, Vector3(0.016, 0.10, 0.020), Vector3(dx + dw * 0.30, 0.47, 0.248), Color(0.60, 0.61, 0.63), 0.8, 0.3)
	_mesh(root, Vector3(width - 0.10, 0.010, 0.44), Vector3(0, 0.68, 0), wood_dark, 0.0, 0.5)
	# decor: vase, books, small lamp
	_cyl(root, 0.070, 0.24, Vector3(-width * 0.28, 0.89, 0.0), Color(0.35, 0.52, 0.55))
	for i in range(3):
		_mesh(root, Vector3(0.035, 0.22, 0.16), Vector3(width * 0.16 + i * 0.045, 0.88, 0.0), [Color(0.52, 0.18, 0.15), Color(0.20, 0.30, 0.46), Color(0.62, 0.53, 0.30)][i], 0.0, 0.55)
	_add_lamp(root, Vector3(width * 0.34, 0.775, -0.06))
	_add_collider(root, Vector3(width + 0.05, 0.78, 0.50), Vector3(0, 0.39, 0))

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
	_add_boss_desk(Vector3(0.8, 0.0, -7.18), 0.0, true)
	_add_chair(Vector3(0.8, 0.0, -5.62), 180.0)
	_add_nameplate(Vector3(1.55, 0.845, -6.82))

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

func _add_collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)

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

func _add_nameplate(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	_mesh(root, Vector3(0.34, 0.055, 0.12), Vector3(0, 0.0, 0), Color(0.16, 0.13, 0.10), 0.3, 0.4)
	_mesh(root, Vector3(0.30, 0.036, 0.006), Vector3(0, 0.004, 0.062), Color(0.82, 0.76, 0.60), 0.2, 0.35)
	var lb := Label3D.new()
	lb.text = "TY"
	lb.font_size = 48
	lb.pixel_size = 0.00055
	lb.position = Vector3(0, 0.004, 0.066)
	lb.modulate = Color(0.07, 0.06, 0.05)
	root.add_child(lb)

func _add_poster(pos: Vector3, tex: Texture2D, size: Vector2, axis := "z") -> void:
	if tex == null:
		return
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	if axis == "z":
		b.size = Vector3(size.x, size.y, 0.04)
	else:
		b.size = Vector3(0.04, size.y, size.x)
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.55
	m.material_override = mat
	add_child(m)

func _add_desk(pos: Vector3, rot_y: float, lamp := false) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	add_child(root)

	_mesh(root, Vector3(1.75, 0.06, 0.88), Vector3(0, 0.75, 0), Color(0.45, 0.30, 0.18), 0.0, 0.45)
	_mesh(root, Vector3(1.72, 0.02, 0.85), Vector3(0, 0.785, 0), Color(0.34, 0.22, 0.13), 0.0, 0.45)
	_mesh(root, Vector3(1.79, 0.018, 0.022), Vector3(0, 0.735, 0.442), Color(0.26, 0.17, 0.10), 0.0, 0.5)
	_mesh(root, Vector3(0.012, 0.02, 0.86), Vector3(0.883, 0.735, 0), Color(0.30, 0.19, 0.11), 0.0, 0.5)
	_cyl(root, 0.048, 0.014, Vector3(0.50, 0.792, -0.20), Color(0.055, 0.055, 0.065), PI * 0.5)
	_mesh(root, Vector3(1.3, 0.028, 0.30), Vector3(0.0, 0.695, -0.20), Color(0.09, 0.10, 0.12), 0.2, 0.6)
	_mesh(root, Vector3(0.055, 0.20, 0.055), Vector3(-0.62, 0.60, 0.30), Color(0.12, 0.12, 0.14), 0.4, 0.5)
	_mesh(root, Vector3(0.10, 0.02, 0.10), Vector3(-0.62, 0.505, 0.30), Color(0.12, 0.12, 0.14), 0.4, 0.5)
	for lx in [-0.8, 0.8]:
		for lz in [-0.38, 0.38]:
			_mesh(root, Vector3(0.06, 0.75, 0.06), Vector3(lx, 0.375, lz), Color(0.13, 0.13, 0.15), 0.5, 0.5)
	_mesh(root, Vector3(1.6, 0.4, 0.04), Vector3(0, 0.45, -0.4), Color(0.28, 0.20, 0.13), 0.0, 0.6)
	_mesh(root, Vector3(0.5, 0.62, 0.6), Vector3(0.5, 0.31, 0.02), Color(0.30, 0.22, 0.15), 0.1, 0.6)
	for i in range(2):
		_mesh(root, Vector3(0.44, 0.24, 0.02), Vector3(0.5, 0.42 - i * 0.28, 0.325), Color(0.36, 0.27, 0.18), 0.1, 0.5)
		_mesh(root, Vector3(0.14, 0.02, 0.03), Vector3(0.5, 0.42 - i * 0.28, 0.34), Color(0.7, 0.7, 0.72), 0.6, 0.3)

	_add_monitor(root, Vector3(0, 0.78, -0.2), _mon_var)
	_mon_var += 1
	_add_keyboard(root, Vector3(0, 0.79, 0.13))
	_mesh(root, Vector3(0.22, 0.46, 0.46), Vector3(-0.72, 0.23, 0.0), Color(0.11, 0.11, 0.13), 0.4, 0.5)
	_mesh(root, Vector3(0.19, 0.42, 0.02), Vector3(-0.72, 0.24, 0.232), Color(0.075, 0.075, 0.09), 0.25, 0.5)
	for i in range(5):
		_mesh(root, Vector3(0.14, 0.008, 0.006), Vector3(-0.72, 0.12 + i * 0.025, 0.243), Color(0.16, 0.16, 0.18), 0.2, 0.5)
	_mesh(root, Vector3(0.02, 0.06, 0.02), Vector3(-0.72, 0.40, 0.235), Color(0.1, 0.1, 0.1), 0.0, 0.5, Color(0.2, 0.7, 1.0))
	_mesh(root, Vector3(0.012, 0.012, 0.005), Vector3(-0.63, 0.40, 0.243), Color(0.1, 0.1, 0.1), 0.0, 0.4, Color(0.2, 0.9, 0.4))
	_cyl(root, 0.04, 0.1, Vector3(0.62, 0.83, 0.12), Color(0.85, 0.86, 0.88))
	_mesh(root, Vector3(0.2, 0.01, 0.28), Vector3(-0.35, 0.786, 0.2), Color(0.92, 0.92, 0.9), 0.0, 0.4)
	if lamp:
		_add_lamp(root, Vector3(0.62, 0.79, -0.28))

	_add_collider(root, Vector3(1.75, 0.78, 0.88), Vector3(0, 0.39, 0))

func _add_monitor(root: Node3D, origin: Vector3, variant: int, ms := 1.0) -> void:
	var shell := Color(0.055, 0.060, 0.070)
	var frame := Color(0.105, 0.110, 0.125)
	var trim := Color(0.16, 0.17, 0.19)
	# weighted base
	_mesh(root, Vector3(0.34 * ms, 0.014 * ms, 0.22 * ms), origin + Vector3(0, 0.007 * ms, 0), shell, 0.35, 0.4)
	_mesh(root, Vector3(0.30 * ms, 0.006 * ms, 0.19 * ms), origin + Vector3(0, 0.017 * ms, 0), trim, 0.5, 0.3)
	# neck + VESA
	_mesh(root, Vector3(0.056 * ms, 0.21 * ms, 0.045 * ms), origin + Vector3(0, 0.125 * ms, -0.012), Color(0.14, 0.15, 0.17), 0.65, 0.35)
	_mesh(root, Vector3(0.105 * ms, 0.095 * ms, 0.024 * ms), origin + Vector3(0, 0.255 * ms, -0.018), shell, 0.4, 0.4)
	# panel shell
	var cy := origin.y + 0.315 * ms
	var w := 0.66 * ms
	var h := 0.405 * ms
	_mesh(root, Vector3(w, h, 0.030 * ms), Vector3(origin.x, cy, origin.z), shell, 0.35, 0.38)
	# front bezel strips
	var zf := origin.z + 0.019 * ms
	_mesh(root, Vector3(w, 0.012 * ms, 0.012 * ms), Vector3(origin.x, cy + h * 0.5 - 0.006 * ms, zf), frame, 0.3, 0.4)
	_mesh(root, Vector3(w, 0.018 * ms, 0.012 * ms), Vector3(origin.x, cy - h * 0.5 + 0.009 * ms, zf), frame, 0.3, 0.4)
	_mesh(root, Vector3(0.012 * ms, h, 0.012 * ms), Vector3(origin.x - w * 0.5 + 0.006 * ms, cy, zf), frame, 0.3, 0.4)
	_mesh(root, Vector3(0.012 * ms, h, 0.012 * ms), Vector3(origin.x + w * 0.5 - 0.006 * ms, cy, zf), frame, 0.3, 0.4)
	# inset screen
	var screen := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.612 * ms, 0.352 * ms, 0.004 * ms)
	screen.mesh = sb
	screen.position = Vector3(origin.x, cy, origin.z + 0.014 * ms)
	screen.material_override = _screen_mat(variant, ms)
	root.add_child(screen)
	# power LED, badge, rear cable
	_mesh(root, Vector3(0.012 * ms, 0.006 * ms, 0.004 * ms), Vector3(origin.x + w * 0.5 - 0.035 * ms, cy - h * 0.5 + 0.023 * ms, zf + 0.004), Color(0.1, 0.1, 0.1), 0.0, 0.4, Color(0.2, 0.9, 0.5))
	_mesh(root, Vector3(0.075 * ms, 0.014 * ms, 0.004 * ms), Vector3(origin.x, cy - h * 0.5 + 0.020 * ms, zf + 0.004), Color(0.42, 0.43, 0.46), 0.5, 0.3)
	var cab := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.007 * ms
	cc.bottom_radius = 0.007 * ms
	cc.height = 0.26 * ms
	cc.radial_segments = 8
	cab.mesh = cc
	cab.position = Vector3(origin.x + 0.09 * ms, origin.y + 0.14 * ms, origin.z - 0.055 * ms)
	cab.rotation.x = deg_to_rad(18)
	cab.material_override = _mat(Color(0.035, 0.035, 0.04), 0.05, 0.6)
	root.add_child(cab)

func _screen_mat(variant: int, _ms := 1.0) -> StandardMaterial3D:
	var key := "screen_%d" % (variant % 3)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	if tex_screens.size() > 0:
		var tex: Texture2D = tex_screens[variant % tex_screens.size()]
		mat.albedo_texture = tex
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission = Color(0.75, 0.82, 0.95)
		mat.emission_energy_multiplier = 0.72
		mat.albedo_color = Color(1.0, 1.0, 1.0)
		mat.roughness = 0.16
	else:
		mat.albedo_color = Color(0.04, 0.10, 0.17)
		mat.emission_enabled = true
		mat.emission = Color(0.08, 0.24, 0.50)
		mat.emission_energy_multiplier = 0.6
	_mat_cache[key] = mat
	return mat

func _add_keyboard(root: Node3D, origin: Vector3) -> void:
	_mesh(root, Vector3(0.48, 0.020, 0.185), origin + Vector3(0, -0.003, 0), Color(0.045, 0.045, 0.055), 0.25, 0.42)
	_mesh(root, Vector3(0.50, 0.007, 0.20), origin + Vector3(0, -0.012, 0), Color(0.09, 0.09, 0.11), 0.3, 0.45)
	_mesh(root, Vector3(0.44, 0.004, 0.02), origin + Vector3(0, -0.010, 0.085), Color(0.06, 0.06, 0.07), 0.15, 0.55)
	if tex_keyboard:
		var q := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.455, 0.172)
		q.mesh = pm
		q.position = origin + Vector3(0, 0.009, -0.002)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex_keyboard
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.42
		mat.albedo_color = Color(1, 1, 1)
		q.material_override = mat
		root.add_child(q)
	for i in range(4):
		_mesh(root, Vector3(0.445, 0.0015, 0.003), origin + Vector3(0, 0.011, -0.062 + i * 0.036), Color(0.03, 0.03, 0.035), 0.0, 0.5)
	var cable := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.004
	cm.bottom_radius = 0.004
	cm.height = 0.20
	cm.radial_segments = 8
	cable.mesh = cm
	cable.position = origin + Vector3(0.10, -0.012, -0.10)
	cable.rotation.x = deg_to_rad(86)
	cable.material_override = _mat(Color(0.04, 0.04, 0.05), 0.0, 0.6)
	root.add_child(cable)
	# mouse pad + detailed mouse model
	_mesh(root, Vector3(0.24, 0.004, 0.20), origin + Vector3(0.33, -0.008, 0.01), Color(0.045, 0.05, 0.06), 0.0, 0.82)
	_mesh(root, Vector3(0.235, 0.002, 0.195), origin + Vector3(0.33, -0.005, 0.01), Color(0.09, 0.10, 0.13), 0.0, 0.6)
	_spawn_model(MODEL_MOUSE, root, origin + Vector3(0.33, 0.0, 0.025), -10.0, 0.92)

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
	_add_collider(self, Vector3(0.66, 1.15, 0.66), pos + Vector3(0, 0.575, 0))

func _add_plant(pos: Vector3) -> void:
	var model := _spawn_model(MODEL_POT, self, pos, randf() * 360.0, 0.95)
	model.name = "PlantPotted"

func _add_power_box(pos: Vector3, rot_y: float, s := 1.0) -> void:
	_spawn_model(MODEL_POWERBOX, self, pos, rot_y, s)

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

func _add_water_cooler(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body_col := Color(0.82, 0.83, 0.85)
	_mesh(root, Vector3(0.46, 0.06, 0.46), Vector3(0, 0.03, 0), Color(0.30, 0.31, 0.33), 0.2, 0.6)
	_mesh(root, Vector3(0.42, 0.9, 0.42), Vector3(0, 0.48, 0), body_col, 0.1, 0.5)
	_mesh(root, Vector3(0.38, 0.10, 0.02), Vector3(0, 0.62, 0.215), Color(0.16, 0.17, 0.19), 0.3, 0.5)
	_mesh(root, Vector3(0.36, 0.08, 0.10), Vector3(0, 0.20, 0.235), Color(0.22, 0.23, 0.25), 0.2, 0.6)
	for tx in [-0.07, 0.07]:
		_mesh(root, Vector3(0.045, 0.06, 0.09), Vector3(tx, 0.56, 0.245), Color(0.75, 0.77, 0.80), 0.6, 0.3)
		_cyl(root, 0.012, 0.03, Vector3(tx, 0.53, 0.28), Color(0.55, 0.58, 0.62), PI * 0.5)
	for ci in range(3):
		_cyl(root, 0.030, 0.075, Vector3(0.14, 0.135 + ci * 0.026, 0.14), Color(0.95, 0.95, 0.93))
	var bottle := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.155
	bm.bottom_radius = 0.205
	bm.height = 0.5
	bottle.mesh = bm
	bottle.position = Vector3(0, 1.18, 0)
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.48, 0.74, 0.96, 0.42)
	bmat.roughness = 0.08
	bottle.material_override = bmat
	root.add_child(bottle)
	_cyl(root, 0.055, 0.05, Vector3(0, 1.45, 0), Color(0.20, 0.38, 0.60))
	_cyl(root, 0.025, 0.04, Vector3(0, 1.475, 0), Color(0.10, 0.20, 0.34))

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

func _add_coil(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.16
	tm.outer_radius = 0.28
	tm.rings = 24
	tm.ring_segments = 10
	m.mesh = tm
	m.position = pos + Vector3(0, 0.05, 0)
	m.rotation.x = deg_to_rad(90)
	m.material_override = _mat(Color(0.05, 0.05, 0.06), 0.1, 0.6)
	add_child(m)

# ----------------------------------------------------------------------- hud
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var cross := Label.new()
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
	hud_prompt.offset_top = -96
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
	hud_hint.text = "WASD ruch  |  Mysz rozgladanie  |  Shift bieg  |  E interakcja  |  R zdejmij  |  Q odloz  |  C kucnij  |  F kółka  |  Esc kursor"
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
func device_label(t: String) -> String:
	match t:
		"server":
			return "Serwer 1U"
		"switch":
			return "Switch 24-port"
		"patch":
			return "Panel krosowy"
		"router":
			return "Router"
		"rails":
			return "Szyny montażowe"
		"lan_socket":
			return "Gniazdo LAN 2×RJ45"
		"patchcord":
			return "Patchcord RJ45"
		"side_panel":
			return "Panel boczny"
		"motherboard":
			return "Płyta główna"
		"cpu":
			return "Procesor"
		"cooler":
			return "Chłodzenie CPU"
		"ram":
			return "RAM"
		"nic":
			return "Karta sieciowa"
		"raid":
			return "Kontroler RAID"
		"psu":
			return "Zasilacz"
		"fan":
			return "Wentylator"
		"ssd":
			return "SSD"
		"hdd":
			return "Dysk HDD"
		"motherboard_amd":
			return "Płyta główna AMD"
		"motherboard_dual":
			return "Płyta główna 2×CPU"
		"cpu_amd":
			return "Procesor AMD"
		"paste":
			return "Pasta termoprzewodząca"
		"atx_power":
			return "Kabel ATX 24-pin"
		"cpu_power":
			return "Kabel zasilania CPU 8-pin"
		"fan_cable":
			return "Kabel wentylatora"
		"sata_power":
			return "Kabel zasilania SATA"
		"sata_data":
			return "Kabel danych SATA/SAS"
		"hdd_sled":
			return "Sanki HDD"
	return t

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
	_message("Przykręcono panel boczny (%s)" % str(rack.rack_name))
	return true

func place_server_on_bench(bench: Node) -> bool:
	if bench == null or not is_instance_valid(bench):
		return false
	if is_instance_valid(bench.get("placed_server")):
		_message("Na stole roboczym już stoi serwer")
		return false
	if held_device != "server":
		return false
	var srv: Node3D = null
	if is_instance_valid(_held_server_node):
		srv = _held_server_node
		_held_server_node = null
		if srv.get_parent() != bench:
			srv.reparent(bench, false)
	else:
		srv = DeviceFactory.make("server")
		bench.add_child(srv)
	srv.visible = true
	srv.position = Vector3(0.0, 0.03, -0.11)
	srv.rotation = Vector3.ZERO
	if srv.has_method("set_interactive"):
		srv.set_interactive(true)
	if srv.has_method("set_loose_context"):
		srv.set_loose_context(false)
	bench.placed_server = srv
	held_device = ""
	_update_held()
	_message("Położono serwer na stole roboczym — [E] otwórz pokrywę, aby serwisować")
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
	bench.placed_server = null
	if srv.has_method("service_attach_lid") and bool(srv.get("_lid_detached")):
		srv.service_attach_lid()
	srv.reparent(self, false)
	srv.visible = false
	srv.position = Vector3(0, -5, 0)
	srv.rotation = Vector3.ZERO
	if srv.has_method("set_interactive"):
		srv.set_interactive(false)
	if srv.has_method("set_loose_context"):
		srv.set_loose_context(false)
	_held_server_node = srv
	held_device = "server"
	_update_held()
	_message("Wziąłeś serwer ze stołu roboczego")
	return true

func spawn_bench_part(t: String, bench: Node) -> bool:
	if bench == null or not is_instance_valid(bench):
		return false
	var spot: Vector3 = bench.next_part_spot()
	if spot == Vector3.INF:
		_message("Brak miejsca na stole roboczym")
		return false
	var p = PickupScript.new()
	p.device_type = t
	p.position = spot
	p.rotation.y = 0.0
	add_child(p)
	bench.register_part(p)
	return true

func place_component_on_bench(bench: Node) -> bool:
	if held_device not in COMPONENT_TYPES:
		return false
	if not spawn_bench_part(held_device, bench):
		return false
	var t := held_device
	held_device = ""
	_update_held()
	_message("Położono na stole: %s" % device_label(t))
	return true

func enter_service_mode(server: Node3D) -> bool:
	if service_active or mount_active or server == null or not is_instance_valid(server):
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
	_svc_cam_fov = 50.0
	_svc_cam_fov_target = 50.0
	_svc_orbit_yaw = 0.0
	_svc_orbit_pitch = deg_to_rad(58.0)
	_svc_orbit_dist = 0.95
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
	if is_instance_valid(mount_panel):
		mount_panel.visible = true
	if service_panel == null or not is_instance_valid(service_panel):
		_build_service_menu()
	service_panel.visible = true
	_update_service_hud()
	_message("Tryb serwisowy: pokrywa zdjęta i odłożona obok. [Esc] wyjście")
	return true

func exit_service_mode() -> void:
	if not service_active:
		return
	if service_held_type != "":
		_service_reset_held(true)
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

func _service_apply_camera() -> void:
	if not is_instance_valid(service_server) or not is_instance_valid(player) or not is_instance_valid(player.cam):
		return
	var target: Vector3 = service_server.global_position + Vector3(0.0, 0.035, 0.0)
	var pitch: float = clampf(_svc_orbit_pitch, deg_to_rad(10.0), deg_to_rad(84.0))
	var yaw: float = _svc_orbit_yaw
	var dir := Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var eye: Vector3 = target + dir * _svc_orbit_dist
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
	if is_instance_valid(mount_panel):
		mount_panel.visible = false
	if is_instance_valid(service_panel):
		service_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if is_instance_valid(hud_prompt):
		hud_prompt.text = ""

func _build_service_menu() -> void:
	service_panel = Panel.new()
	service_panel.anchor_left = 0.0
	service_panel.anchor_top = 0.0
	service_panel.anchor_right = 0.0
	service_panel.anchor_bottom = 0.0
	service_panel.offset_left = 16
	service_panel.offset_top = 110
	service_panel.offset_right = 246
	service_panel.offset_bottom = 640
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.05, 0.07, 0.10, 0.92)
	msb.border_color = Color(0.30, 0.72, 1.0, 0.9)
	msb.set_border_width_all(2)
	msb.set_corner_radius_all(6)
	service_panel.add_theme_stylebox_override("panel", msb)
	service_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	service_panel.visible = false
	add_child(service_panel)
	service_list = VBoxContainer.new()
	service_list.set_anchors_preset(Control.PRESET_FULL_RECT)
	service_list.offset_left = 10
	service_list.offset_top = 10
	service_list.offset_right = -10
	service_list.offset_bottom = -10
	service_list.add_theme_constant_override("separation", 6)
	service_panel.add_child(service_list)

func _on_service_menu_part(pickup: Node) -> void:
	if service_active and is_instance_valid(pickup):
		_service_pickup_ghost_from_bench(pickup)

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
	service_cable_start = ""
	if is_instance_valid(_svc_driver):
		_svc_driver.visible = false
	if is_instance_valid(service_cable_preview):
		service_cable_preview.queue_free()
	service_cable_preview = null
	_svc_last_preview_pt = Vector3(1e9, 0.0, 0.0)
	if is_instance_valid(_svc_highlight):
		_svc_highlight.visible = false

func _service_reset_held(cancel_restore: bool) -> void:
	if cancel_restore and service_held_type != "":
		if service_held_from_slot != "" and is_instance_valid(service_server):
			service_server.install_into(service_held_from_slot, service_held_type)
			service_server.set_slot_screw(service_held_from_slot, service_held_from_screw)
		elif is_instance_valid(service_held_pickup):
			service_held_pickup.visible = true
			service_held_pickup.collision_layer = 1
	service_held_type = ""
	service_held_pickup = null
	service_held_from_slot = ""
	service_held_from_screw = 1.0
	service_screw_slot = ""
	service_unscrew_slot = ""
	_service_clear_ghost_visual()
	_update_service_hud()

func _service_pickup_ghost_from_bench(pickup: Node) -> bool:
	if service_held_type != "":
		_message("Najpierw umieść trzymaną część (klik) lub odłóż ją ([PPM])")
		return false
	service_held_type = str(pickup.get("device_type"))
	service_held_pickup = pickup
	service_held_from_slot = ""
	pickup.visible = false
	pickup.collision_layer = 0
	_service_spawn_ghost(service_held_type)
	_update_service_hud()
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
	if slot_id.begins_with("ssd") or slot_id.begins_with("hddbay"):
		local_pos += Vector3(0.0, 0.032, 0.0)
	elif slot_id == "psu0":
		local_pos += Vector3(0.0, 0.010, 0.045)
	elif slot_id == "psu1":
		local_pos += Vector3(0.0, 0.010, -0.045)
	var pos: Vector3 = service_server.to_global(local_pos)
	if service_held_type == "hdd":
		pos += Vector3(0.0, 0.004, 0.0).rotated(Vector3.UP, service_server.rotation.y)
	elif service_held_type == "paste":
		pos += Vector3(0.0, 0.008, 0.0)
	return pos

func _service_position_ghost_at_slot(slot_id: String) -> void:
	service_ghost_slot = slot_id
	if service_ghost == null:
		return
	service_ghost.visible = true
	service_ghost.rotation = service_server.rotation
	service_ghost.global_position = _service_ghost_origin(slot_id)
	var s: Dictionary = service_server._slots[slot_id]
	var hc: Vector3 = service_server.to_global(s.pos + s.hit_off)
	_svc_highlight.visible = true
	_svc_highlight.global_position = hc
	_svc_highlight.scale = s.hit_size + Vector3(0.02, 0.004, 0.02)
	var hm: StandardMaterial3D = _svc_highlight.material_override
	hm.albedo_color = Color(0.2, 1.0, 0.35, 0.35)
	hm.emission = Color(0.2, 1.0, 0.35)

func _service_nearest_endpoint(t: String, screen_pos: Vector2) -> String:
	if service_server == null or not service_server.has_method("cable_endpoint_ids"):
		return ""
	var pt_world := _service_plane_point(screen_pos)
	var pt_local: Vector3 = service_server.to_local(pt_world)
	var best := ""
	var bestd := 0.08
	for ep in service_server.cable_endpoint_ids(t):
		if not service_server.endpoint_available(ep):
			continue
		var p: Vector3 = service_server.endpoint_pos(ep)
		var d := Vector2(pt_local.x - p.x, pt_local.z - p.z).length()
		if d < bestd:
			bestd = d
			best = str(ep)
	return best

func _service_cable_choose(ep: String) -> bool:
	var server = service_server
	if server == null or service_held_type == "":
		return false
	if service_cable_start == "":
		service_cable_start = ep
		_message("Zaczepiono: %s — kliknij drugie złącze" % server.endpoint_label(ep))
		return true
	var t := service_held_type
	var a := service_cable_start
	if server.connect_cables(t, a, ep):
		if is_instance_valid(service_held_pickup):
			_service_bench.unregister_part(service_held_pickup)
			service_held_pickup.queue_free()
		_service_reset_held(false)
		_message("Podłączono: %s" % device_label(t))
		_update_service_hud()
		return true
	_message("Nieprawidłowe złącza dla tego kabla")
	return false

func _service_ghost_update() -> void:
	if service_held_type == "" or service_ghost == null or service_server == null:
		return
	var mp := get_viewport().get_mouse_position()
	if service_held_type in ["atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]:
		var pt_c := _service_plane_point(mp)
		var local_pt: Vector3 = service_server.to_local(pt_c)
		var ep := _service_nearest_endpoint(service_held_type, mp)
		if service_cable_start == "":
			service_ghost.visible = true
			service_ghost.rotation = service_server.rotation
			service_ghost.global_position = Vector3(pt_c.x, service_server.global_position.y + 0.040, pt_c.z)
			_svc_highlight.visible = ep != ""
			if ep != "":
				var ep_pos: Vector3 = service_server.to_global(service_server.endpoint_pos(ep))
				_svc_highlight.global_position = Vector3(ep_pos.x, service_server.global_position.y + 0.032, ep_pos.z)
				_svc_highlight.scale = Vector3(0.07, 0.004, 0.07)
				var hm0: StandardMaterial3D = _svc_highlight.material_override
				hm0.albedo_color = Color(0.2, 1.0, 0.35, 0.4)
				hm0.emission = Color(0.2, 1.0, 0.35)
		else:
			service_ghost.visible = false
			if local_pt.distance_to(_svc_last_preview_pt) > 0.01 or service_cable_preview == null:
				_svc_last_preview_pt = local_pt
				if is_instance_valid(service_cable_preview):
					service_cable_preview.queue_free()
				var col: Color = service_server.CABLE_COLORS.get(service_held_type, Color(0.08, 0.08, 0.09))
				var rad := 0.0018 if service_held_type == "fan_cable" else 0.0028
				service_cable_preview = service_server.make_cable_preview(service_server.endpoint_pos(service_cable_start), local_pt, col, rad)
				service_server.add_child(service_cable_preview)
			_svc_highlight.visible = ep != ""
			if ep != "":
				var ep_pos2: Vector3 = service_server.to_global(service_server.endpoint_pos(ep))
				_svc_highlight.global_position = Vector3(ep_pos2.x, service_server.global_position.y + 0.032, ep_pos2.z)
				_svc_highlight.scale = Vector3(0.07, 0.004, 0.07)
				var hm3: StandardMaterial3D = _svc_highlight.material_override
				hm3.albedo_color = Color(0.2, 1.0, 0.35, 0.4)
				hm3.emission = Color(0.2, 1.0, 0.35)
		return
	var candidates: Array = service_server.candidate_slots(service_held_type) if service_server.has_method("candidate_slots") else []
	var hover := _service_hover_slot(mp)
	var snapped := ""
	if hover != "" and hover in candidates:
		snapped = hover
	else:
		var pt := _service_plane_point(mp)
		var bestd := 1e9
		for sid in candidates:
			var sp: Vector3 = service_server.to_global(service_server._slots[sid].pos)
			var d := Vector2(pt.x - sp.x, pt.z - sp.z).length()
			var thr := 0.17 if sid == "motherboard" else 0.10
			if d < thr and d < bestd:
				bestd = d
				snapped = sid
	if snapped != "":
		_service_position_ghost_at_slot(snapped)
	else:
		service_ghost_slot = ""
		var pt2 := _service_plane_point(mp)
		service_ghost.visible = true
		service_ghost.rotation = service_server.rotation
		service_ghost.global_position = Vector3(pt2.x, service_server.global_position.y + 0.040, pt2.z)
		_svc_highlight.visible = true
		_svc_highlight.global_position = Vector3(pt2.x, service_server.global_position.y + 0.032, pt2.z)
		_svc_highlight.scale = Vector3(0.09, 0.004, 0.09)
		var hm2: StandardMaterial3D = _svc_highlight.material_override
		hm2.albedo_color = Color(1.0, 0.25, 0.2, 0.35)
		hm2.emission = Color(1.0, 0.25, 0.2)

func _service_place_ghost() -> bool:
	if service_held_type == "":
		return false
	_service_ghost_update()
	if service_ghost_slot == "":
		_message("Umieść część nad właściwym gniazdem")
		return false
	return _service_place_ghost_at(service_ghost_slot)

func _service_place_ghost_at(slot_id: String) -> bool:
	if service_held_type == "":
		return false
	var server = service_server
	var bench = _service_bench
	var t := service_held_type
	var pickup = service_held_pickup
	var from_slot := service_held_from_slot
	if t == "paste":
		if server.apply_paste():
			if is_instance_valid(pickup):
				bench.unregister_part(pickup)
				pickup.queue_free()
			_service_reset_held(false)
			_message("Nałożono pastę termoprzewodzącą na CPU")
			_update_service_hud()
			return true
		_message(server.install_block_reason("paste"))
		return false
	if not server.install_into(slot_id, t):
		_message("Nie udało się zamontować: %s" % device_label(t))
		return false
	if from_slot == slot_id:
		server.set_slot_screw(slot_id, service_held_from_screw)
	if is_instance_valid(pickup):
		bench.unregister_part(pickup)
		pickup.queue_free()
	_service_reset_held(false)
	if slot_id == "motherboard" or slot_id == "psu":
		service_screw_slot = slot_id
		_message("Położono %s — przytrzymaj [LPM] nad nią, aby przykręcić" % device_label(t))
	else:
		_message("Zamontowano: %s" % device_label(t))
	_update_service_hud()
	return true

func _service_take_out_to_ghost(slot_id: String) -> bool:
	if service_held_type != "":
		_message("Najpierw umieść trzymaną część (klik) lub odłóż ją ([PPM])")
		return false
	var server = service_server
	var prev_screw := float(server._slots[slot_id].get("screw", 1.0))
	var t: String = server.take_out(slot_id)
	if t == "":
		return false
	service_held_type = t
	service_held_pickup = null
	service_held_from_slot = slot_id
	service_held_from_screw = prev_screw
	_service_spawn_ghost(t)
	_update_service_hud()
	_message("W ręku: %s — kliknij miejsce na stole, aby odłożyć" % device_label(t))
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
	var pts: Array = []
	if slot_id == "motherboard":
		pts = [Vector3(-0.11, 0.006, -0.15), Vector3(0.11, 0.006, -0.15), Vector3(-0.11, 0.006, 0.15), Vector3(0.11, 0.006, 0.15)]
	else:
		pts = [Vector3(-0.020, 0.040, -0.08), Vector3(0.020, 0.040, -0.08), Vector3(-0.020, 0.040, 0.08), Vector3(0.020, 0.040, 0.08)]
	var idx := clampi(int(prog * 4.0), 0, 3)
	var target: Vector3 = service_server.to_global(s.pos + pts[idx])
	_svc_driver.visible = true
	_svc_driver.rotation = Vector3(0.0, service_server.rotation.y, 0.0)
	_svc_driver.global_position = target + Vector3(0.0, 0.002, 0.0)
	var dir_sign := 1.0 if service_screw_slot != "" else -1.0
	_svc_driver_spin.rotation.y = dir_sign * prog * TAU * 6.0

func _service_screw_tick(delta: float) -> void:
	if service_screw_slot != "":
		var cur := float(service_server._slots[service_screw_slot].get("screw", 0.0))
		var done: bool = service_server.set_slot_screw(service_screw_slot, cur + delta / 1.1)
		var pct := int(round(float(service_server._slots[service_screw_slot].get("screw", 0.0)) * 100.0))
		if pct != _svc_last_pct:
			_svc_last_pct = pct
			if is_instance_valid(mount_hud):
				mount_hud.text = "TRYB SERWISOWY  |  stół roboczy\nPrzykręcanie: %d%%\nTrzymaj [LPM]…" % pct
		if done:
			_message("Przykręcono: %s" % device_label(str(service_server._slots[service_screw_slot].comp)))
			service_screw_slot = ""
			_svc_last_pct = -1
			_update_service_hud()
	elif service_unscrew_slot != "":
		var cur2 := float(service_server._slots[service_unscrew_slot].get("screw", 1.0)) - delta / 1.1
		service_server.set_slot_screw(service_unscrew_slot, maxf(cur2, 0.0))
		var pct2 := int(round(maxf(cur2, 0.0) * 100.0))
		if pct2 != _svc_last_pct:
			_svc_last_pct = pct2
			if is_instance_valid(mount_hud):
				mount_hud.text = "TRYB SERWISOWY  |  stół roboczy\nOdkręcanie: %d%%\nTrzymaj [LPM]…" % pct2
		if cur2 <= 0.0:
			var sid := service_unscrew_slot
			service_unscrew_slot = ""
			_svc_last_pct = -1
			_service_take_out_to_ghost(sid)
	_service_update_driver()

func _service_process(delta: float) -> void:
	if not service_active:
		return
	if is_instance_valid(service_server):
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
	var holding := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_E)
	if holding and (service_screw_slot != "" or service_unscrew_slot != ""):
		_service_screw_tick(delta)
	else:
		_service_update_driver()

func _update_service_hud() -> void:
	if is_instance_valid(mount_hud):
		mount_hud.text = "TRYB SERWISOWY  |  stół roboczy\nPokrywa zdjęta i odłożona obok — kliknij ją, aby założyć/zdjąć.\nKliknij komponent w serwerze, aby go wyjąć, potem kliknij stół, aby odłożyć. [R] wyjmij pod kursorem.\nPPM + ruch myszy obraca widok (swobodna perspektywa), kółko myszy zoom,\n[A]/[D] obraca serwer na stole.\nPrzytrzymaj [LPM] nad płytą/PSU, aby przykręcić. [Esc] wyjście"
	if service_panel == null or not is_instance_valid(service_panel):
		_build_service_menu()
	for c in service_list.get_children():
		service_list.remove_child(c)
		c.queue_free()
	var title := Label.new()
	title.text = "CZĘŚCI NA STOLE"
	_style(title, 15, Color(0.55, 0.85, 1.0))
	service_list.add_child(title)
	var any := false
	if is_instance_valid(_service_bench):
		for p in _service_bench.part_pickups:
			if not is_instance_valid(p) or p == service_held_pickup:
				continue
			any = true
			var b := Button.new()
			b.text = device_label(str(p.device_type))
			b.custom_minimum_size = Vector2(0, 34)
			b.pressed.connect(_on_service_menu_part.bind(p))
			service_list.add_child(b)
	if not any:
		var empty_lbl := Label.new()
		empty_lbl.text = "— brak części —\nPołóż części na stole\nprzed wejściem w tryb."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style(empty_lbl, 13, Color(0.75, 0.82, 0.90))
		service_list.add_child(empty_lbl)

func _service_install_pickup(pickup: Node) -> bool:
	var server = service_server
	var bench = _service_bench
	if server == null or not is_instance_valid(server) or bench == null or not is_instance_valid(bench):
		return false
	var t: String = str(pickup.get("device_type"))
	var slot_id: String = server.find_install_slot(t) if server.has_method("find_install_slot") else ""
	if slot_id == "":
		_message(server.install_block_reason(t) if server.has_method("install_block_reason") else "Brak wolnego gniazda")
		return false
	bench.unregister_part(pickup)
	pickup.queue_free()
	server.install_into(slot_id, t)
	_message("Zamontowano: %s" % device_label(t))
	_update_service_hud()
	return true

func _service_put_held_on_bench() -> bool:
	if service_held_type == "" or not is_instance_valid(_service_bench):
		return false
	var t := service_held_type
	if is_instance_valid(service_held_pickup):
		service_held_pickup.visible = true
		service_held_pickup.collision_layer = 1
		_service_reset_held(false)
		_message("Odłożono na stole: %s" % device_label(t))
		_update_service_hud()
		return true
	if not spawn_bench_part(t, _service_bench):
		return false
	_service_reset_held(false)
	_message("Odłożono na stole: %s" % device_label(t))
	_update_service_hud()
	return true

func _service_remove_hovered() -> void:
	if not service_active or service_held_type != "":
		return
	var sid := _service_hover_slot(get_viewport().get_mouse_position())
	if sid == "" or sid == "lid" or sid == "chassis":
		return
	var server = service_server
	if not server.is_lid_open():
		_message("Otwórz pokrywę serwera")
		return
	var occupied: bool = str(server._slots[sid].get("comp", "")) != "" or str(server._slots[sid].get("state", "empty")) != "empty"
	if not occupied:
		return
	if (sid == "motherboard" or sid == "psu") and float(server._slots[sid].get("screw", 1.0)) >= 1.0:
		service_unscrew_slot = sid
		service_screw_slot = ""
		_message("Przytrzymaj [LPM] nad komponentem, aby odkręcić")
		return
	if server._removal_blocker(sid) != "":
		_message("Najpierw wyjmij: %s" % server._removal_blocker(sid))
		return
	_service_take_out_to_ghost(sid)

func _service_click(screen_pos: Vector2 = Vector2(-1, -1)) -> void:
	if not service_active or player == null or player.cam == null:
		return
	if service_held_type in ["atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]:
		var mp2 := get_viewport().get_mouse_position() if screen_pos.x < 0.0 else screen_pos
		var ep2 := _service_nearest_endpoint(service_held_type, mp2)
		if ep2 == "":
			_message("Celuj w złącze tego kabla na serwerze")
			return
		_service_cable_choose(ep2)
		return
	# holding a part: place it where the ghost currently snaps, or put it on the bench
	if service_held_type != "":
		var mp3 := get_viewport().get_mouse_position() if screen_pos.x < 0.0 else screen_pos
		var colh = _service_ray_collider(mp3)
		if colh != null and colh == _service_bench:
			_service_put_held_on_bench()
			return
		_service_place_ghost()
		return
	var col = null
	if screen_pos.x >= 0.0:
		col = _service_ray_collider(screen_pos)
	else:
		if player.ray == null or not player.ray.is_colliding():
			return
		col = player.ray.get_collider()
	if col == null:
		return
	var server = service_server
	var bench = _service_bench
	if server == null or bench == null:
		return
	if col in bench.part_pickups:
		_service_pickup_ghost_from_bench(col)
		return
	if col == server.get("_lid_body"):
		if bool(server.get("_lid_detached")):
			if server.service_attach_lid():
				_message("Założono pokrywę serwera")
		else:
			if server.service_detach_lid():
				_message("Zdjęto pokrywę serwera i odłożono obok na stole")
		_update_service_hud()
		return
	if col in server._all_parts:
		var sid: String = str(col.slot_id)
		if sid == "chassis" or sid == "lid":
			return
		if not server.is_lid_open():
			_message("Otwórz pokrywę serwera")
			return
		var occupied: bool = str(server._slots[sid].get("comp", "")) != "" or str(server._slots[sid].get("state", "empty")) != "empty"
		if not occupied:
			_message("Wybierz część z menu po lewej lub kliknij ją na stole")
			return
		if sid == "motherboard" or sid == "psu":
			var sc := float(server._slots[sid].get("screw", 1.0))
			if sc >= 1.0:
				service_unscrew_slot = sid
				service_screw_slot = ""
				_message("Przytrzymaj [LPM] nad komponentem, aby odkręcić")
			else:
				service_screw_slot = sid
				service_unscrew_slot = ""
				_message("Przytrzymaj [LPM] nad komponentem, aby przykręcić")
			return
		var blocker: String = server._removal_blocker(sid)
		if blocker != "":
			_message("Najpierw wyjmij: %s" % blocker)
			return
		_service_take_out_to_ghost(sid)
		return
	_message("Klikaj części z menu po lewej lub komponenty w serwerze")

func _on_rack_interacted(rack: Node) -> void:
	if held_device == "":
		return
	if held_device == "side_panel":
		install_held_side_panel(rack)
		return
	if held_device in COMPONENT_TYPES:
		_message("Komponent montuje się w serwerze, nie bezpośrednio w szafie")
		return
	if not rack.is_door_open():
		_message("Otworz najpierw drzwi szafy")
		return
	if held_device == "rails":
		if not has_screwdriver:
			_message("Potrzebny srubokret - podnies go ze skrzynki narzedziowej")
			return
		if rack.first_install_slot() < 0:
			_message("Brak wolnego miejsca na szyny")
			return
	elif held_device == "server":
		if rack.best_rail_slot() < 0:
			_message("Najpierw przykrec szyny montazowe do szafy")
			return
	else:
		if not has_screwdriver:
			_message("Potrzebny srubokret do przykrecenia uszu")
			return
		if rack.first_free_no_rails() < 0:
			_message("Brak wolnego miejsca w szafie (sloty z szynami są tylko dla serwera)")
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
	if is_instance_valid(hud_held):
		var label := "—"
		if held_device != "":
			label = device_label(held_device)
		var tool := "srubokret" if has_screwdriver else "—"
		hud_held.text = "W reku: %s   |   Narzedzie: %s" % [label, tool]
	if held_device == "":
		_clear_held_visual()
	elif _held_visual == null or not is_instance_valid(_held_visual):
		_spawn_held_visual(held_device)

func _spawn_held_visual(type: String) -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.cam):
		return
	var root := Node3D.new()
	var target := Vector3(0.03, -0.31, -0.58)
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
	elif type in COMPONENT_TYPES:
		var comp: Node3D = DeviceFactory.make_component(type)
		var cs := 0.55 if type == "motherboard" else 0.7
		comp.scale = Vector3(cs, cs, cs)
		comp.rotation_degrees = Vector3(8.0, -6.0, 0.0)
		root.add_child(comp)
	elif type == "patchcord":
		var coil := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.05
		tm.outer_radius = 0.09
		tm.rings = 24
		tm.ring_segments = 8
		coil.mesh = tm
		coil.rotation.x = deg_to_rad(90)
		coil.material_override = _mat(Color(0.10, 0.22, 0.52), 0.05, 0.55)
		root.add_child(coil)
		var plug := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.03, 0.02, 0.045)
		plug.mesh = pb
		plug.position = Vector3(0.0, -0.02, 0.02)
		plug.material_override = _mat(Color(0.8, 0.8, 0.78), 0.0, 0.45)
		root.add_child(plug)
	elif type == "lan_socket":
		var plate := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.16, 0.12, 0.03)
		plate.mesh = cb
		plate.material_override = _mat(Color(0.88, 0.89, 0.91), 0.1, 0.35)
		root.add_child(plate)
		for px in [-0.035, 0.035]:
			var port := MeshInstance3D.new()
			var qb := BoxMesh.new()
			qb.size = Vector3(0.045, 0.038, 0.012)
			port.mesh = qb
			port.position = Vector3(px, 0.005, 0.02)
			port.material_override = _mat(Color(0.05, 0.05, 0.06), 0.0, 0.5)
			root.add_child(port)
	else:
		var dev: Node3D = DeviceFactory.make(type)
		dev.scale = Vector3(0.7, 0.7, 0.7)
		dev.rotation_degrees = Vector3(8.0, -6.0, 0.0)
		root.add_child(dev)
		if dev.has_method("set_interactive"):
			dev.set_interactive(false)

	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 0.45, 0.6)
	fill.light_color = Color(1.0, 0.95, 0.87)
	fill.light_energy = 1.3
	fill.omni_range = 2.0
	fill.shadow_enabled = false
	root.add_child(fill)

	var skin := Color(0.82, 0.62, 0.50)
	var skin_dark := Color(0.72, 0.52, 0.41)
	var sleeve := Color(0.17, 0.21, 0.29)
	for s in [-1.0, 1.0]:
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
	var type := held_device
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var p := player.global_position + fwd * 0.55
	p.y = 0.02
	if type == "server":
		var drop_pos: Vector3 = player.global_position + fwd * 0.85
		var drop_rot: float = player.global_rotation.y
		if is_instance_valid(_held_server_node):
			var srv: Node3D = _held_server_node
			held_device = ""
			_held_server_node = null
			_update_held()
			srv.drop_loose_server(drop_pos, drop_rot)
			_message("Odłożono serwer  |  [E] otwórz pokrywę / weź serwer")
			return
		var srv_new: Node3D = DeviceFactory.make("server")
		add_child(srv_new)
		held_device = ""
		_update_held()
		srv_new.drop_loose_server(drop_pos, drop_rot)
		_message("Odłożono serwer  |  [E] otwórz pokrywę / weź serwer")
		return
	if type in COMPONENT_TYPES and is_instance_valid(_service_bench) and player.ray != null and player.ray.is_colliding() and player.ray.get_collider() == _service_bench:
		if spawn_bench_part(type, _service_bench):
			held_device = ""
			_update_held()
			_message("Położono na stole: %s" % device_label(type))
			return
	if type == "side_panel" and is_instance_valid(_held_side_panel):
		var panel: Node3D = _held_side_panel
		held_device = ""
		_held_side_panel = null
		_update_held()
		panel.drop_loose(player.global_position + fwd * 0.85, player.global_rotation.y)
		_message("Odłożono panel boczny  |  [E] weź, a przy szafie [E] przykręć")
		return
	_spawn_pickup(type, p)
	held_device = ""
	_update_held()
	_message("Upuszczono: %s  |  [C] kucnij, [E] podnies" % device_label(type))

func _spawn_pickup(type: String, pos: Vector3) -> void:
	var p = PickupScript.new()
	p.device_type = type
	p.position = pos
	p.rotation.y = player.global_rotation.y
	add_child(p)

func _message(text: String) -> void:
	if not is_instance_valid(hud_msg):
		return
	hud_msg.text = text
	hud_msg.modulate.a = 1.0
	if _msg_tween and _msg_tween.is_valid():
		_msg_tween.kill()
	_msg_tween = create_tween()
	_msg_tween.tween_interval(2.0)
	_msg_tween.tween_property(hud_msg, "modulate:a", 0.0, 0.8)

# --------------------------------------------------- rails & device mounting
func request_remove(rack: Node) -> bool:
	if rack == null or not is_instance_valid(rack):
		return false
	if held_device != "":
		_message("Najpierw odłóż trzymane (Q)")
		return false
	if not rack.is_door_open():
		_message("Otwórz najpierw drzwi szafy")
		return false
	if rack.last_device != null and is_instance_valid(rack.last_device):
		if rack.last_type == "server":
			if not rack.sliding:
				_message("Wysuń serwer po szynach [E], aby go zdjąć")
				return false
			if rack.last_device.has_method("is_lid_open") and rack.last_device.is_lid_open():
				_message("Zamknij pokrywę serwera, aby go zdjąć")
				return false
			rack.remove_item_direct()
			return true
		if not has_screwdriver:
			_message("Potrzebny śrubokręt, aby odkręcić urządzenie")
			return false
		_begin_service(rack, "ears", rack.last_type, rack.last_slot, rack.last_device)
		return true
	if rack.has_any_rails():
		if not has_screwdriver:
			_message("Potrzebny śrubokręt, aby odkręcić szyny")
			return false
		var slot: int = rack.last_rail_slot
		var r = rack.rail_slots.get(slot)
		if r == null or not is_instance_valid(r):
			return false
		var slot_dev = rack.slots[slot] if slot >= 0 and slot < rack.slots.size() else null
		if slot_dev != null and is_instance_valid(slot_dev) and slot_dev.has_method("is_lid_open") and slot_dev.is_lid_open():
			_message("Zamknij pokrywę serwera, aby odkręcić szyny")
			return false
		_begin_service(rack, "rails", "rails", slot, r)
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
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", Vector3(rack.position.x, 0.1, rack.position.z + 2.2), 0.45)
	tw.parallel().tween_property(player, "rotation:y", 0.0, 0.45)
	tw.parallel().tween_property(player.cam, "rotation:x", deg_to_rad(-6.0), 0.45)
	tw.parallel().tween_property(player.cam, "fov", 64.0, 0.45)
	mount_visual = visual
	if kind == "rails":
		_build_preview_screws()
	else:
		_build_ear_screws()
	_spawn_screwdriver()
	_focus_screw(0)
	_update_mount_hud()
	_message("Odkręcanie — trzymaj [E] (lub LPM), aby wykręcić śruby")

func _finish_remove() -> void:
	var rack = mount_rack
	var kind = mount_kind
	var type = mount_type
	var slot = mount_slot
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
	if is_instance_valid(rack):
		if kind == "rails":
			rack.remove_rails(slot)
		else:
			rack.remove_item_direct()
	held_device = type
	_update_held()
	_restore_player_view(0.5)
	_message("Odkręcono i zdjęto: %s" % device_label(type))

func _start_mount_mode(rack: Node) -> void:
	if mount_active or held_device == "" or rack == null:
		return
	if not is_instance_valid(rack):
		return
	if held_device in COMPONENT_TYPES:
		_message("Komponent montuje się w serwerze, nie bezpośrednio w szafie")
		return
	var kind := "rails"
	if held_device != "rails":
		kind = "device" if held_device == "server" else "ears"
	var slot := -1
	if kind == "rails":
		if not has_screwdriver:
			_message("Potrzebny srubokret - wez go ze skrzynki narzedziowej")
			return
		slot = rack.first_install_slot()
		if slot < 0:
			_message("Brak wolnego miejsca na szyny w %s" % str(rack.rack_name))
			return
	elif kind == "device":
		slot = rack.best_rail_slot()
		if slot < 0:
			_message("Najpierw przykrec szyny montazowe do szafy")
			return
	else:
		if not has_screwdriver:
			_message("Potrzebny srubokret do przykrecenia uszu")
			return
		slot = rack.first_free_no_rails()
		if slot < 0:
			_message("Brak wolnego miejsca w %s" % str(rack.rack_name))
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

	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", Vector3(rack.position.x, 0.1, rack.position.z + 2.2), 0.45)
	tw.parallel().tween_property(player, "rotation:y", 0.0, 0.45)
	tw.parallel().tween_property(player.cam, "rotation:x", deg_to_rad(-6.0), 0.45)
	tw.parallel().tween_property(player.cam, "fov", 64.0, 0.45)

	if kind == "rails":
		mount_visual = Node3D.new()
		mount_visual.position = Vector3(0.0, 1.35, 0.92)
		mount_visual.rotation_degrees = Vector3(0.0, 26.0, 0.0)
		mount_visual.add_child(RailsFactory.make())
	else:
		if mount_type == "server" and is_instance_valid(_held_server_node):
			# reuse the server built on the bench (components stay inside)
			mount_visual = _held_server_node
			_mount_uses_held_server = true
			_held_server_node = null
			if mount_visual.has_method("set_lid"):
				mount_visual.set_lid(false)
			if mount_visual.get_parent() != rack:
				mount_visual.reparent(rack, false)
		else:
			mount_visual = DeviceFactory.make(mount_type)
		mount_visual.rotation_degrees = Vector3(5.0, 14.0, 0.0)
		mount_visual.position = Vector3(0.0, 1.42, 0.92)
	if mount_visual.get_parent() != rack:
		rack.add_child(mount_visual)

	_build_mount_ghost()
	_update_mount_ghost()
	mount_panel.visible = true
	_update_mount_hud()
	if kind == "rails":
		_message("Tryb montazu szyn: wybierz wysokosc")
	elif kind == "ears":
		_message("Montaz na uszach: wybierz wysokosc")
	else:
		_message("Tryb montazu: wybierz wolne szyny")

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
	mount_ghost.position = Vector3(0.0, mount_rack.slot_y(mount_slot), 0.0)
	var lbl := mount_ghost.get_node_or_null("GhostLabel")
	if lbl != null:
		lbl.text = "U%d" % (mount_slot + 1)

func _update_mount_hud() -> void:
	if not is_instance_valid(mount_hud):
		return
	var u := mount_slot + 1
	var lines: Array[String] = []
	if mount_kind == "rails" or mount_kind == "ears":
		if mount_removing:
			lines.append(("ODKRĘCANIE SZYN  |  " if mount_kind == "rails" else "ODKRĘCANIE USZU  |  ") + str(mount_rack.rack_name))
		else:
			lines.append(("MONTAZ SZYN  |  " if mount_kind == "rails" else "MONTAZ NA USZACH  |  ") + str(mount_rack.rack_name))
		lines.append("Szyny montażowe 1U (przód + tył)" if mount_kind == "rails" else device_label(mount_type))
		lines.append("")
		match mount_step:
			0:
				lines.append("1 / 3   Wybierz wysokość szyn")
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
		lines.append("MONTAZ URZĄDZENIA  |  " + str(mount_rack.rack_name))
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
			ok = mount_rack.is_slot_free(n) and mount_rack.has_rails(n)
		else:
			ok = mount_rack.is_slot_free(n) and not mount_rack.has_rails(n)
		if ok:
			mount_slot = n
			_update_mount_ghost()
			_update_mount_hud()
			_aim_camera_at_slot()
			return

func _aim_camera_at_slot() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.cam) or not is_instance_valid(mount_rack):
		return
	var eye_y: float = player.position.y + 1.6
	var dy: float = mount_rack.slot_y(mount_slot) - eye_y
	var pitch: float = clamp(atan2(dy, 1.28), deg_to_rad(-36.0), deg_to_rad(8.0))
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
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mount_visual, "position", Vector3(0.0, slot_y, 0.02), 0.35)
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
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mount_visual, "position", Vector3(0.0, slot_y, 0.15), 0.35)
		tw.parallel().tween_property(mount_visual, "rotation", Vector3.ZERO, 0.35)
		_build_ear_screws()
	_spawn_screwdriver()
	_focus_screw(0)
	_update_mount_hud()

func _make_screw(parent: Node3D, pos: Vector3, z1: float, metal: StandardMaterial3D, dark: StandardMaterial3D) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	pivot.set_meta("z0", pos.z)
	pivot.set_meta("z1", z1)
	pivot.visible = false
	parent.add_child(pivot)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0105
	hm.bottom_radius = 0.0105
	hm.height = 0.006
	hm.radial_segments = 6
	head.mesh = hm
	head.rotation.x = deg_to_rad(90.0)
	head.material_override = metal
	pivot.add_child(head)
	var sl := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.014, 0.0032, 0.0026)
	sl.mesh = sb
	sl.position = Vector3(0, 0, 0.0034)
	sl.material_override = dark
	pivot.add_child(sl)
	return pivot

func _build_ear_screws() -> void:
	_clear_preview_screws()
	if not is_instance_valid(mount_visual):
		return
	_screw_focus_x = 0.245
	_screw_focus_dy = 0.012
	_screw_focus_wz = 0.469
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.72, 0.73, 0.77)
	metal.metallic = 0.8
	metal.roughness = 0.28
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.20, 0.20, 0.23)
	dark.metallic = 0.6
	dark.roughness = 0.4
	_screw_sides = [[], []]
	for sx in [-0.245, 0.245]:
		for dy in [-0.012, 0.012]:
			var p := _make_screw(mount_visual, Vector3(sx, dy, 0.320), 0.314, metal, dark)
			_screw_sides[0 if sx < 0.0 else 1].append(p)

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
	held_device = ""
	_update_held()
	_hide_mount_hud()
	if is_instance_valid(rack):
		rack.install_device(type, slot)
	if is_instance_valid(preview):
		preview.queue_free()
	_restore_player_view(0.5)
	_message("Zamontowano %s na uszach (U%d)" % [device_label(type), slot + 1])

func _build_preview_screws() -> void:
	_clear_preview_screws()
	if not is_instance_valid(mount_visual):
		return
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.72, 0.73, 0.77)
	metal.metallic = 0.8
	metal.roughness = 0.28
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.20, 0.20, 0.23)
	dark.metallic = 0.6
	dark.roughness = 0.4
	_screw_focus_x = 0.238
	_screw_focus_dy = RailsFactory.SCREW_DY
	_screw_focus_wz = 0.455
	_screw_sides = [[], []]
	for si in range(2):
		var sx := -0.238 if si == 0 else 0.238
		for dy in [-RailsFactory.SCREW_DY, RailsFactory.SCREW_DY]:
			# przednie śruby
			_screw_sides[si].append(_make_screw(mount_visual, Vector3(sx, dy, RailsFactory.SCREW_Z0), RailsFactory.SCREW_Z1, metal, dark))
			# tylne śruby (szyna dochodzi do końca i tam też jest przykręcana)
			_screw_sides[si].append(_make_screw(mount_visual, Vector3(sx, dy, -RailsFactory.REAR_SCREW_Z0), -RailsFactory.REAR_SCREW_Z1, metal, dark))

func _clear_preview_screws() -> void:
	for side in _screw_sides:
		for s in side:
			if is_instance_valid(s):
				s.queue_free()
	_screw_sides.clear()
	for h in _screw_holes:
		if is_instance_valid(h):
			h.queue_free()
	_screw_holes.clear()

func _focus_screw(side: int) -> void:
	if not is_instance_valid(player) or not is_instance_valid(mount_rack) or not is_instance_valid(player.cam):
		return
	_screwing = false
	var sx := -_screw_focus_x if side == 0 else _screw_focus_x
	var focus_front := 0.95
	var eye_x: float = mount_rack.position.x + sx * 0.72
	var dx: float = sx * 0.28
	var dz: float = _screw_focus_wz - focus_front
	var horiz := sqrt(dx * dx + dz * dz)
	var yaw := atan2(-dx, -dz)
	var focus_y: float = mount_rack.slot_y(mount_slot) + _screw_focus_dy
	var eye_y: float = focus_y + 0.10
	var pitch: float = atan2(focus_y - eye_y, horiz)
	pitch = clamp(pitch, deg_to_rad(-55.0), deg_to_rad(35.0))
	_place_screwdriver(side)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "position", Vector3(eye_x, focus_y - 1.58, mount_rack.position.z + focus_front), 0.5)
	tw.parallel().tween_property(player, "rotation:y", yaw, 0.5)
	tw.parallel().tween_property(player.cam, "rotation:x", pitch, 0.5)
	tw.parallel().tween_property(player.cam, "fov", 45.0, 0.5)
	tw.tween_callback(_start_rail_side.bind(side))

func _start_rail_side(side: int) -> void:
	if not mount_active or (mount_kind != "rails" and mount_kind != "ears"):
		return
	_reveal_side_screws(side)
	_screwing = true
	_last_screw_pct = -1
	_message("Przytrzymaj [E] lub LPM (albo kręć myszką), aby wykręcić śruby" if mount_removing else "Przytrzymaj [E] lub LPM (albo kręć myszką), aby wkręcić śruby")
	_update_mount_hud()

func _reveal_side_screws(side: int) -> void:
	if side < 0 or side >= _screw_sides.size():
		return
	for p in _screw_sides[side]:
		if is_instance_valid(p):
			p.visible = true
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
	var sx := -_screw_focus_x if side == 0 else _screw_focus_x
	var target := Vector3(sx, mount_rack.slot_y(mount_slot) + _screw_focus_dy, _screw_focus_wz)
	var dir := Vector3(0.86, 0.32, 0.40).normalized()
	_screwdriver.position = target + dir * 0.118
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
	tw.tween_property(dev, "position", Vector3(0.0, rack.slot_y(slot), 0.1), 0.5)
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
	tw.parallel().tween_property(player, "rotation:y", _saved_rot, dur)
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
			held_device = "server"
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
	print("[STORETEST] held=", held_device, " screwdriver=", has_screwdriver, " remaining=", shelf.items.size(), " items=", shelf.items)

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
	print("[SERVERTEST] lid_open=", server._lid_open)
	var seq := [["motherboard", "motherboard"], ["cpu", "cpu"], ["cpu", "paste"], ["cooler", "cooler"], ["ram0", "ram"], ["ram1", "ram"], ["nic", "nic"], ["raid", "raid"], ["psu0", "psu"], ["psu1", "psu"], ["fan0", "fan"], ["fan1", "fan"], ["ssd0", "ssd"], ["hddbay0", "hdd_sled"], ["hddbay0", "hdd"]]
	for step in seq:
		held_device = step[1]
		_update_held()
		server.part_interact(server._parts[step[0]], player)
		await get_tree().create_timer(0.08).timeout
		print("[SERVERTEST] install ", step[0], " held_after=", held_device)
		if step[0] == "motherboard" or str(step[0]).begins_with("psu"):
			for si in range(4):
				server.part_interact(server._parts[step[0]], player)
				await get_tree().process_frame
			print("[SERVERTEST] ", step[0], "_screw=", server._slots[step[0]].get("screw", 0.0))
	# CPU removal must be blocked while cooler is installed
	server.part_interact(server._parts["cpu"], player)
	await get_tree().process_frame
	print("[SERVERTEST] cpu_blocked_by_cooler=", server._slots["cpu"].comp == "cpu", " held=", held_device)
	# remove cooler, then CPU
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
	# park the camera above the slid-out server for the debug screenshot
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
	print("[BENCHTEST] lid_open=", server._lid_open)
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
	held_device = "psu"
	_update_held()
	server.part_interact(server._parts["psu0"], player)
	await get_tree().process_frame
	for si in range(4):
		server.part_interact(server._parts["psu0"], player)
		await get_tree().process_frame
	print("[BENCHTEST] psu_screw=", server._slots["psu0"].get("screw", 0.0))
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
	held_device = "atx_power"
	_update_held()
	print("[BENCHTEST] place_atx_on_bench=", place_component_on_bench(bench), " bench_parts=", bench.part_pickups.size())
	var atx_pickup = null
	for p in bench.part_pickups:
		if str(p.device_type) == "atx_power":
			atx_pickup = p
	if atx_pickup != null:
		_service_pickup_ghost_from_bench(atx_pickup)
		_service_cable_choose("psu_out")
		print("[BENCHTEST] cable_atx_connected=", _service_cable_choose("mb_atx"), " has=", server._cables.has("atx_power:mb_atx"))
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
			if event.keycode == KEY_ESCAPE or event.keycode == KEY_Q:
				exit_service_mode()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_E:
				_service_click()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_R:
				_service_remove_hovered()
				get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseMotion and _svc_rmb_active:
			_svc_rmb_moved += absf(event.relative.x) + absf(event.relative.y)
			_svc_orbit_yaw -= event.relative.x * 0.009
			_svc_orbit_pitch = clampf(_svc_orbit_pitch - event.relative.y * 0.007, deg_to_rad(10.0), deg_to_rad(84.0))
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_svc_rmb_active = true
				_svc_rmb_moved = 0.0
			else:
				if _svc_rmb_active and _svc_rmb_moved < 3.0 and service_held_type != "":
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
