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
	for slot in pc._slots.values():
		if slot.comp: slot.usage = {"seconds":0.0,"limit":1000.0}
	pc._slots.nvme.usage = {"seconds":0.0,"limit":pc.exposure(2.0)}
	pc._process(120)
	check(pc.usage_text("nvme")=="0 h 02 min" and pc.post_passed(),"Actual runtime, not a random check per frame")
	check(pc.exposure(101.0)-pc.exposure(100.0)>pc.exposure(1.0),"Age increases risk")
	pc._slots.nvme.usage.limit = pc.exposure(121.0/3600.0)
	pc._process(1.0)
	check(Post.check(pc)==Post.Result.DISK and pc.phase==pc.Phase.TEST,"Disk failure interrupts running PC")
	pc.fail_part("psu0")
	check(not Power.live(pc),"No power through broken PSU")
	game.has_screwdriver = true
	pc._slots.nvme.screw = 0.0
	var part = pc.take_out("nvme")
	var state = pc.ejected_media
	check(part!="" and state.get("part_failed",false),"Fault follows storage")
	check(pc.install_into("nvme",part,state) and pc._slots.nvme.faulty,"Reinstalling does not repair")
	check(pc._slots.nvme.usage.seconds==121.0,"Age travels with disk")
	pc._process(1500.0)
	check(pc._slots.cpu.usage.seconds<130,"Machine off, clock stopped")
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
