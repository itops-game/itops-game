extends "res://tests/shares_test.gd"
const Grid := preload("res://scripts/office_grid.gd")
const Printers := preload("res://scripts/printers.gd")

func type_into(d,text):
	for ch in text:
		var e = key_event(KEY_A)
		e.unicode = ch.unicode_at(0)
		d.send(e,true,true,false)

func control(d,code):
	var e = key_event(code)
	e.ctrl_pressed = true
	d.send(e,true,true,false)

func exercise_office(os):
	var pc = machine(os,"office")
	var disk = pc.startup.disk
	var d = pc.desktop
	var sh = d.shell
	var unix = os.begins_with("luna")
	var docs = Files.named(disk.root,"Dokumenty")
	var index = sh.apps.find("ONLYOFFICE" if unix else "Word")
	check(index>=0 and sh.apps.has("Excel")!=unix,"Office programs per edition")
	sh.launch(index)
	var w = sh.windows[index]
	if unix:
		button(d,w,w.pick(0))
	type_into(d,"Protokół & sprzęt")
	control(d,KEY_B)
	d.send(key_event(KEY_ENTER),true,true,false)
	type_into(d,"Zażółć")
	control(d,KEY_S)
	type_into(d,"Raport")
	d.send(key_event(KEY_ENTER),true,true,false)
	var doc = Files.named(docs,"Raport.docx")
	check(doc and doc.data[0]==80 and doc.model.blocks[0].bold and doc.model.blocks[1].text=="Zażółć","Write DOCX")
	type_into(d,"!")
	sh.hide_app(index,true)
	check(w.visible and w.prompt=="confirm","Protect unsaved content")
	button(d,w,w.command(1))
	var f = explorer(pc)
	f.browse(docs,doc)
	f.open_item()
	w = sh.windows[index]
	check(sh.current==index and w.blocks[1].text=="Zażółć" and w.blocks[0].bold,"Reopen document")
	Printers.install(disk,"192.168.10.16")
	control(d,KEY_P)
	check(sh.printing.visible and sh.printing.pages[0].text.contains("Zażółć"),"Print from editor")
	sh.printing.close()
	if unix:
		control(d,KEY_N)
		button(d,w,w.pick(1))
	else:
		sh.launch(sh.apps.find("Excel"))
		w = sh.windows[sh.current]
	type_into(d,"12")
	d.send(key_event(KEY_ENTER),true,true,false)
	type_into(d,"8")
	d.send(key_event(KEY_ENTER),true,true,false)
	button(d,w,w.tool(5))
	check(w.grid.value("A3")=="20","Autosum")
	d.send(key_event(KEY_TAB),true,true,false)
	type_into(d,"=A3*2")
	control(d,KEY_S)
	type_into(d,"Koszty")
	d.send(key_event(KEY_ENTER),true,true,false)
	var book = Files.named(docs,"Koszty.xlsx")
	check(book and book.model.cells.B3.text=="=A3*2" and w.grid.value("B3")=="40","Save formulas")
	check(Files.paste(pc,Files.desktop_folder(disk),book,false)=="","Copy workbook")
	var copy = Files.named(Files.desktop_folder(disk),book.name)
	sh.items.selected = copy
	sh.items.open_item()
	check(is_same(w.file,copy) and w.grid.value("B3")=="40","Open from desktop")
	type_into(d,"22")
	d.send(key_event(KEY_ENTER),true,true,false)
	check(w.grid.value("B3")=="60","Dependency recalculation")
	copy.revision += 1
	control(d,KEY_S)
	check(w.prompt=="name" and copy.model.cells.A1.text=="12","Protect concurrent save")
	w.decide(0)
	Files.remove(pc,copy)
	sh.files_changed()
	check(not w.file and not w.grid.cells,"Clear inaccessible workbook")
	pc.queue_free()
	await process_frame

func cross_system():
	var server = machine("fen","dzial")
	var client = machine("luna","biuro")
	var disk = server.startup.disk
	var docs = Files.named(disk.root,"Dokumenty")
	var owner = server.desktop.shell
	var sh = client.desktop.shell
	owner.launch(owner.apps.find("Word"))
	var w = owner.windows[owner.current]
	w.insert_text("Wspólny raport")
	w.save_as()
	w.filename = "Odbiór"
	w.save(true)
	var doc = w.file
	check(Shares.publish(server,docs,"Dzial",{disk.users.technik.identity:2},true)=="","Publish office folder")
	var link = sh.shares
	check(link.authenticate(server,"technik","test-34")=="" and link.enter(disk.shares[0]),"Connect from Lunaris")
	sh.open_office(doc)
	var suite = sh.windows[sh.current]
	check(suite.app=="ONLYOFFICE" and suite.blocks[0].text=="Wspólny raport","Read Fenora document on Lunaris")
	suite.insert_text("Nowy ")
	suite.save()
	check(doc.model.blocks[0].text=="Nowy Wspólny raport","Write over SMB")
	disk.config.smb_rule = false
	sh.files_changed()
	check(not suite.file,"Access revoked after SMB disconnect")
	client.queue_free()
	server.queue_free()
	await process_frame

func run():
	var calc = Grid.new()
	calc.cells = {"A1":{"text":"=2+3*4"},"A2":{"text":"=(3-1)*2"},"A3":{"text":"=ŚREDNIA(A1:A2)"},"A4":{"text":"=A4"},"B1":{"text":"=A2/0"},"B2":{"text":"=MAX(A1:A2)+MIN(A1:A2)"}}
	check(calc.value("A3")=="9" and calc.value("B2")=="18","Ranges and precedence")
	check(calc.value("A4")=="#CYKL!" and calc.value("B1")=="#DZIEL/0!","Formula errors")
	for os in ["fen","luna","fen_srv","luna_srv"]:
		await exercise_office(os)
	await cross_system()
	print("Office applications failures = ",failures)
	quit(failures)
