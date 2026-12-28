extends "res://tests/printer_test.gd"
const Files := Print.Media.Files
const Pdf := preload("res://scripts/scan_pdf.gd")

func run():
	await start_office()
	var m = color_unit
	var disk = pc.startup.disk
	var desk = pc.desktop
	if not desk.shell:
		desk.auth.hide()
		desk.start_session(disk.config.admin)
	var sh = desk.shell
	pair("cord_pc",outlet,jack(m,"C14"))
	pair("patch7",jack(pc,"RJ45"),jack(m,"RJ45"))
	Print.install(disk,mono.ip)
	Print.install(disk,m.ip)
	var printer = Print.find(disk,m.ip)
	m.load_item("paper_a4")
	for code in m.levels:
		m.load_item(m.cartridge(code))
	for i in 3:
		m.insert_original({"text":"Łódź "+str(i+1),"title":"Dane","channels":"CMK"[i],"number":i+1,"pages":3})
	check(m.start_scan(pc)=="","Start ADF")
	m._scan_step(2.1)
	var docs = Files.named(disk.root,"Dokumenty")
	check(m.scan.index==1 and not Files.named(docs,"Skan.pdf"),"No partial PDF")
	check(m.insert_original(m.original)!="","Busy ADF cannot change")
	m._scan_step(4.0)
	var file = Files.named(docs,"Skan.pdf")
	var pages = Pdf.read_pages(file)
	check(pages.size()==3 and pages[2].text=="Łódź 3" and pages[1].channels=="M","One ordered scan")
	sh.open_pdf(file)
	var viewer = sh.windows[sh.current]
	desk.send(key(KEY_RIGHT),true,true,false)
	check(viewer.page_index==1 and viewer.page.text=="Łódź 2","Next PDF page")
	viewer.action(4)
	var dialog = sh.printing
	check(dialog.visible and dialog.printer.ip==mono.ip,"Default printer")
	dialog.action(8)
	check(not dialog.visible and not printer.queue,"Cancel without printing")
	viewer.action(4)
	for index in [1,3,7,9]:
		sh.press(dialog.rect(index).get_center())
	check(printer.queue.size()==1 and not disk.printers[0].queue and Print.preferred(disk).ip==mono.ip,"Choose another printer for this job only")
	for i in 4:
		Print.tick(pc,5)
		m._process(2)
		if i==0:
			check(m.back_pending and m.moving.get_node("Back/Text").text=="Łódź 2","3D reverse")
		m._process(2)
	check(m.paper==46 and m.levels.C==198 and m.levels.M==198 and m.levels.K==198,"Four sheets and six toner passes")
	check(m.output.size()==4 and printer.pages==6 and not printer.queue,"Collated duplex sets")
	if m.output.size()==4:
		check(not m.output[1].has("reverse_side") and m.output[2].number==1 and m.output[2].copy_index==2,"Fresh sheet per copy")
		m.interact(player)
		m.reader._input(key(KEY_LEFT))
		m.reader._input(key(KEY_F))
		check(m.reader.flipped,"Inspect back")
		m.reader._input(key(KEY_ESCAPE))
		player.input_locked = true
		while m.originals:
			m.collect_original(game)
			game.held_device = ""
		check(m.from_tray(true)=="" and m.scan_pages().size()==6,"Move entire tray and read both sides")
		m.start_scan(pc)
		m._scan_step(12.1)
		var again = Pdf.read_pages(Files.named(docs,"Skan (2).pdf"))
		check(again==pages+pages,"Rescan preserves both sides in order")
	m.paper = 1
	m.levels.K = 1
	Print.submit(disk,printer,"Mono",pages.slice(0,2),1,false,true)
	Print.tick(pc,5)
	m._process(2)
	m._process(2)
	check(m.back_pending and m.status()=="Brak toneru K" and not m.paper,"Pause second pass")
	m.load_item(m.cartridge("K"))
	m._process(2)
	check(m.output.size()==1 and m.output[0].reverse_side.channels=="K" and m.levels.K==199 and m.levels.M==198,"Resume without new sheet or colour toner")
	print("Duplex failures = ",failures)
	await game.shutdown(1 if failures else 0)
