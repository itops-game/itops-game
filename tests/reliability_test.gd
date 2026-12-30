extends "res://tests/installation_test.gd"
const Post := preload("res://scripts/post_codes.gd")
const Power := preload("res://scripts/device_power.gd")

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	var pc = get_nodes_in_group("system_hosts").filter(func(h):return h.post_passed())[0]
	check(pc.FAILURE_RATES.hdd>pc.FAILURE_RATES.nvme and pc.FAILURE_RATES.nvme>pc.FAILURE_RATES.cpu,"Rare component rates")
	pc.fail_part("nvme")
	check(Post.check(pc)==Post.Result.DISK and pc.phase==pc.Phase.TEST,"Disk failure interrupts running PC")
	pc.fail_part("psu0")
	check(not Power.live(pc),"No power through broken PSU")
	game.has_screwdriver = true
	pc._slots.nvme.screw = 0.0
	var part = pc.take_out("nvme")
	var state = pc.ejected_media
	check(part!="" and state.get("part_failed",false),"Fault follows storage")
	check(pc.install_into("nvme",part,state) and pc._slots.nvme.faulty,"Reinstalling does not repair")
	pc._slots.nvme.screw = 0.0
	pc.take_out("nvme")
	check(pc.install_into("nvme",part) and Post.check(pc)==Post.Result.OK,"Healthy replacement")
	var server = field.Factory.make("server")
	game.add_child(server)
	server.fit_stock_build()
	var supply = preload("res://scripts/socket.gd").new()
	supply.device_type = "power_socket"
	game.add_child(supply)
	pair("cord_pc",jack(supply,"230 V"),jack(server,"C14"))
	pair("cord_pc",jack(supply,"230 V",1),jack(server,"C14",1))
	server.fail_part("psu0")
	check(Power.live(server),"Redundant PSU")
	server.fail_part("psu1")
	check(not Power.live(server),"Loss of both PSUs")
	server.fail_part("cpu")
	check(Post.check(server)==Post.Result.CPU,"Server CPU fault")
	server.fail_part("motherboard")
	check(not Post.can_start(server),"Motherboard cannot start")
	print("Reliability failures = ",failures)
	await game.shutdown(1 if failures else 0)
