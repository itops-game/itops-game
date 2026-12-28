extends "res://tests/installation_test.gd"
## Real office, existing socket, game leads, LAN graph, physical sheets.
const Print := preload("res://scripts/printers.gd")
const Page := preload("res://scripts/print_page.gd")
var pc
var mono
var color_unit
var outlet := {}

func start_office():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	pc = game.player_pc
	for node in get_nodes_in_group("office_printers"):
		if node.large:
			color_unit = node
		else:
			mono = node
	for node in pc.get_parent().get_children():
		if node.get("device_type")=="power_socket":
			for p in Ports.ports_for(node):
				if not field.occupied.has(p.id):
					outlet = p
	check(mono and color_unit and outlet,"Models and free desk outlet")

func unplug(port):
	check(field.unplug(port)=="","Unplug "+port.kind)
	game.held_device = ""
	game._update_held()

func key(code):
	var e = InputEventKey.new()
	e.pressed = true
	e.keycode = code
	return e

func run():
	await start_office()
	var disk = pc.startup.disk
	check(Print.discover(pc).is_empty(),"No phantom Wi-Fi printers")
	for p in [mono,color_unit]:
		var point = p.global_position+Vector3.UP*(0.78 if p.large else 0.19)
		check(aim(point+Vector3(0,0.35,0.85),point)==p and field.target(p)==p,"Aim at printer")
		field.open(p)
		await process_frame
		check(field.view.ports.size()==2,"Both rear connectors")
		for i in 2:
			check(field.view._pick(field.view._screen(i))==i,"Select jack")
		field.view.close()
		player.input_locked = true
		await process_frame
		var lan = jack(p,"RJ45")
		var power = jack(p,"C14")
		pair("patch7",jack(pc,"RJ45"),lan)
		check(not Print.reachable(pc,p.ip),"Cable alone insufficient")
		pair("cord_pc",outlet,power)
		check(p.connected() and Print.discover(pc)==[p.ip],"Only wired & powered printer discovered")
		check(Print.install(disk,p.ip)=="","Install endpoint")
		var printer = Print.find(disk,p.ip)
		var message = "Raport IT   /   Łódź\nZażółć gęślą jaźń\n" + "Wiersz raportu\n".repeat(Page.ROWS-2) + "Druga strona"
		check(Print.enqueue(disk,printer,"raport.txt",message)=="" and printer.queue[0].pages==2,"A4 pagination")
		Print.tick(pc,10)
		check(printer.queue.size()==1 and not p.feeding and p.status()=="Brak papieru","Empty printer blocks queue")
		game.held_device = "paper_a4"
		p.interact(player)
		check(p.paper==50 and not game.held_device and p.status().begins_with("Brak toneru"),"Load A4 by hand")
		game.held_device = "toner410" if p.large else "toner820_k"
		p.interact(player)
		check(game.held_device!="" and p.levels.K==0,"Reject wrong cartridge")
		game.held_device = p.cartridge()
		p.interact(player)
		check(not game.held_device and p.levels.K>0,"Load correct cartridge")
		unplug(lan)
		Print.tick(pc,10)
		check(not Print.reachable(pc,p.ip) and not p.feeding and printer.queue.size()==1,"No output without LAN")
		pair("patch7",jack(pc,"RJ45"),lan)
		Print.tick(pc,4)
		check(p.feeding and p.moving,"Start first sheet")
		if not p.moving:
			break
		p._process(0.55)
		var pos = p.moving.position
		check(pos.z>p.exit_slot.z-0.149 and pos.z<p.exit_slot.z+0.151,"Moving sheet")
		unplug(power)
		p._process(2)
		check(p.moving.position==pos and not Print.reachable(pc,p.ip),"Power loss pauses rollers")
		pair("cord_pc",outlet,power)
		p._process(2)
		check(p.output.size()==1 and p.top.get_node("Text").text.contains("Zażółć gęślą jaźń"),"Actual document on paper")
		Print.tick(pc,4)
		p._process(2)
		check(p.paper==48 and p.levels.K==p.Kit.YIELD_PAGES[p.cartridge()]-2,"Exactly one sheet and one toner unit per page")
		check(printer.queue.is_empty() and p.output.size()==2 and p.top.get_node("Text").text=="Druga strona","Finish in order")
		p.interact(player)
		check(p.reader and p.reader.selected==1,"Inspect newest page")
		p.reader._input(key(KEY_LEFT))
		check(p.reader.selected==0,"Read previous page")
		p.reader._input(key(KEY_R))
		p.reader._input(key(KEY_ESCAPE))
		check(not p.reader and not player.input_locked and p.output.size()==1,"Remove one sheet and return")
		player.input_locked = true
		p.remove_sheet(0)
		unplug(power)
		unplug(lan)
		await process_frame
	check(Page.paginate("W".repeat(5000)).size()>1,"Wrap long lines")
	print("Physical printer failures = ",failures)
	await game.shutdown(1 if failures else 0)
