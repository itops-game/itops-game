extends "res://tests/printer_test.gd"
## Follow a document from a real supply shelf to another device and a user's disk.
const Files := Print.Media.Files
var stock_a
var stock_b
const Pdf := preload("res://scripts/scan_pdf.gd")

func refill(unit,id):
	var stock = stock_b if id.begins_with("toner820_") else stock_a
	var i = stock.items.find(id)
	check(i>=0,"Stocked "+id)
	var pos = stock.to_global(stock._cell_position(i)+Vector3.UP*0.095)
	aim(pos+stock.global_basis.z*1.35,pos)
	var count = stock.counts[i]
	stock.interact(player)
	check(game.held_device==id and stock.counts[i]==count-1,"Pick "+id)
	unit.interact(player)
	check(not game.held_device,"Insert "+id)

func run():
	await start_office()
	for child in game.get_children():
		if child.get_script()==game.StorageScript and child.shelf_id=="A":
			stock_a = child
		if child.get_script()==game.StorageScript and child.shelf_id=="B":
			stock_b = child
	var disk = pc.startup.disk
	if not pc.desktop.shell:
		pc.desktop.auth.hide()
		pc.desktop.start_session(disk.config.admin)
	var docs = Files.named(disk.root,"Dokumenty")
	var m = color_unit
	var body = "Wydanie sprzętu   Łódź\nData   2026\nNr 42"
	var lan = jack(m,"RJ45")
	var power = jack(m,"C14")
	check(m.start_scan()!="" and mono.start_scan()!="","No power or scanner")
	pair("cord_pc",outlet,power)
	check(m.start_scan()!="","Empty scanner")
	# Take a page from the smaller model in reading view, then load the ADF.
	mono.insert_original({"text":body,"title":"Wydanie.txt","pages":1,"number":1})
	mono.interact(player)
	mono.reader._input(key(KEY_G))
	check(game.held_device=="printed_a4" and mono.output.is_empty(),"Carry selected original")
	m.interact(player)
	check(m.original.text==body and not game.held_device and m.input_sheet,"Feed original")
	check(m.start_scan()!="" and m.start_scan(pc)!="","Copy requires supplies and remote scan requires LAN")
	pair("patch7",jack(pc,"RJ45"),lan)
	check(not m.can_scan_to(pc),"Require printer installation")
	Print.install(disk,m.ip)
	check(m.destinations().has(pc),"Discover logged-in destination")
	m.secondary_action()
	check(m.panel and m.panel.destination==pc,"Open front panel")
	m.panel._input(key(KEY_S))
	check(m.scan and not m.collect_original(game),"Lock document during scan")
	m._process(2.2)
	var file = Files.named(docs,"Skan.pdf")
	check(Pdf.read(file).get("text")==body and m.paper==0 and m.levels.K==0,"Scan text without paper or toner")
	m.panel.activate(3)
	unplug(lan)
	m._process(2.2)
	check(not Files.named(docs,"Skan (2).pdf"),"No delivery after disconnection")
	pair("patch7",jack(pc,"RJ45"),lan)
	m.panel.refresh()
	m.panel.activate(3)
	m._process(2.2)
	check(Pdf.read(Files.named(docs,"Skan (2).pdf")).get("text")==body,"Second scan leaves first intact")
	m.panel.activate(3)
	pc.desktop.sign_out()
	m._process(2.2)
	check(not Files.named(docs,"Skan (3).pdf"),"No scan to another login session")
	m.panel.close()
	player.input_locked = true
	unplug(lan)
	refill(m,"paper_a4")
	refill(m,"toner820_k")
	check(m.start_scan()=="" and m.start_scan()!="","One local copy at a time without LAN")
	m._process(2.1)
	m._process(2)
	check(m.output.size()==1 and m.output[0].text==body and m.original.text==body and m.paper==49 and m.levels.K==199,"Copy consumes supplies while preserving original")
	check(m.collect_original(game) and game.held_media.text==body,"Retrieve original")
	mono.interact(player)
	check(m.from_tray()=="" and not m.output,"Reuse locally printed sheet")
	pair("patch7",jack(pc,"RJ45"),lan)
	var printer = Print.find(disk,m.ip)
	m.paper = 1
	m.levels.K = 2
	Print.enqueue(disk,printer,"a.txt","Strona 1")
	Print.enqueue(disk,printer,"b.txt","Strona 2")
	Print.enqueue(disk,printer,"c.txt","Strona 3")
	Print.tick(pc,5)
	m._process(2)
	Print.tick(pc,5)
	check(m.status()=="Brak papieru" and m.levels.K==1 and printer.queue.size()==2,"Out of paper retains pending jobs")
	refill(m,"paper_a4")
	Print.tick(pc,5)
	m._process(2)
	Print.tick(pc,5)
	check(m.status()=="Brak toneru K" and m.paper==49 and printer.queue.size()==1,"Out of toner retains next job")
	refill(m,"toner820_k")
	Print.tick(pc,5)
	m._process(2)
	check(m.output.size()==3 and m.output[2].text=="Strona 3" and not printer.queue and m.levels.K==199,"Resume exactly once")
	for channel in "CMY":
		refill(m,m.cartridge(channel))
	check(m.levels=={"C":200,"M":200,"Y":200,"K":199},"Four independent cartridges")
	m.levels.M = 1
	check(m.test_color("M")=="","Magenta-only test")
	m._process(2)
	check(m.levels=={"C":200,"M":0,"Y":200,"K":199} and m.output.back().channels=="M","Only magenta depleted")
	check(m.load_item("toner820_y")!="" and m.load_item("toner410")!="","Reject full slot and wrong model")
	Print.enqueue(disk,printer,"CMYK","Test","CMYK")
	Print.tick(pc,5)
	check(printer.queue.size()==1 and m.supply_error("CMYK")=="Brak toneru M","Wait for correct color")
	refill(m,"toner820_m")
	Print.tick(pc,5)
	m._process(2)
	check(not printer.queue and m.levels=={"C":199,"M":199,"Y":199,"K":198},"Replace only M and resume full-color job")
	print("Copier and supplies failures = ",failures)
	await game.shutdown(1 if failures else 0)
