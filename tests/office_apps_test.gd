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

func install_app(pc,key,pin := true):
	var d = pc.desktop
	var sh = d.shell
	var title = sh.Software.PRODUCTS[key].name
	var pending = sh.pending_office.get("file",{})
	sh.launch(2)
	var web = sh.windows[2]
	button(d,web,web.nav_rect(3))
	button(d,web,web.office_rect())
	check(web.history[web.cursor]==web.OFFICE,"Office link from download center")
	button(d,web,web.product_rect(web.Software.OFFICE.find(key)))
	button(d,web,web.office_button(0))
	check(web.session.job and not sh.apps.has(title),"Download required before launch")
	sh.tick(web.session.job.duration+1.0)
	var package = web.session.recent_download
	check(package and package.package==key and package.format==("deb" if d.unix else "exe"),"Compatible installer in Downloads")
	control(d,KEY_J)
	var files = sh.windows[sh.current]
	check(is_same(files.selected,package),"Download selected")
	files.open_item()
	var wizard = sh.windows[sh.current]
	check(wizard.app=="Instalator","Open native installer")
	if not pin:
		button(d,wizard,wizard.pin_rect())
	button(d,wizard,wizard.install_rect())
	check(d.auth.visible and not sh.apps.has(title),"Require elevation")
	approve(d)
	check(wizard.session.job and not sh.apps.has(title),"Wait for installation")
	sh.tick(4)
	check(sh.apps[sh.current]==title and (sh.current in sh.shortcuts)==pin,"Launch with optional shortcut")
	var w = sh.windows[sh.current]
	if key=="onlyoffice":
		check(w.prompt=="","ONLYOFFICE needs no key")
		if pending:
			check(is_same(w.file,pending),"Resume pending file in ONLYOFFICE")
		else:
			check(not w.kind,"Show ONLYOFFICE picker on clean launch")
		return
	check(w.prompt=="activation" and not w.kind,"Require product key before editor")
	type_into(d,"ABCDE")
	control(d,KEY_S)
	d.send(key_event(KEY_ENTER),true,true,false)
	check(w.key_error and w.prompt=="activation" and not w.dirty,"Reject invalid key and block editor shortcuts")
	button(d,w,w.license_button(0))
	check(sh.current==2 and web.product==key,"Find license in simulated browser")
	button(d,web,web.license_rect())
	var value = sh.office_clipboard
	check(value.length()==29 and value==sh.Software.product_key(w.session.config,key),"Copy product key")
	button(d,web,web.office_button(1))
	check(sh.current==w.id,"Return to activation")
	if key=="word":
		control(d,KEY_V)
		d.send(key_event(KEY_ENTER),true,true,false)
	else:
		d.send(key_event(KEY_DELETE),true,true,false)
		type_into(d,value.to_lower())
		button(d,w,w.license_button(2))
	check(w.prompt=="" and w.kind==("docx" if key=="word" else "xlsx"),"Activate correct editor")


func exercise_office(os):
	var pc = machine(os,"office")
	graphical_server(pc.desktop)
	var disk = pc.startup.disk
	var d = pc.desktop
	var sh = d.shell
	var unix = os.begins_with("luna")
	var docs = Files.named(disk.root,"Dokumenty")
	check(not sh.apps.has("Word") and not sh.apps.has("Excel") and not sh.apps.has("ONLYOFFICE"),"No preinstalled office tools")
	install_app(pc,"onlyoffice" if unix else "word")
	check(not sh.apps.has("Excel"),"Independent office packages")
	if not unix:
		install_app(pc,"excel",false)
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
	install_app(server,"word")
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
	check(sh.current==2 and sh.windows[2].product=="onlyoffice","Missing handler offers correct package")
	install_app(client,"onlyoffice")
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

func packages():
	var pc = machine("fen","pakiety")
	var d = pc.desktop
	var sh = d.shell
	var disk = pc.startup.disk
	sh.launch(2)
	var web = sh.windows[2]
	web.show_office("excel")
	disk.config.wifi = false
	web.session.download("excel")
	check(not web.session.job and web.session.message.contains("Internet"),"No offline downloads")
	disk.config.wifi = true
	var foreign_file = Files.download(disk,"onlyoffice","deb")
	sh.open_package(foreign_file)
	check(sh.permissions.error!="" and sh.current==2,"Reject foreign suite")
	sh.permissions.close()
	var source = Files.download(disk,"word")
	sh.open_package(source)
	var wizard = sh.windows[sh.current]
	button(d,wizard,wizard.install_rect())
	approve(d)
	button(d,wizard,wizard.row_rect(0))
	check(not wizard.session.job and not sh.apps.has("Word"),"Abort installation")
	button(d,wizard,wizard.install_rect())
	approve(d)
	Files.remove(pc,source)
	sh.tick(4)
	check(not sh.apps.has("Word") and not wizard.session.job,"Source lost during install")
	sh.hide_app(sh.current,true)
	install_app(pc,"excel")
	install_app(pc,"word")
	var w = sh.windows[sh.current]
	w.insert_text("Ważny dokument")
	w.save_as()
	w.filename = "Ważne"
	w.save(true)
	var doc = w.file
	var view = settings(d)
	button(d,view,view.settings_tab(4))
	button(d,view,view.product_rect(2))
	button(d,view,view.package_rect())
	button(d,view,view.package_rect())
	approve(d)
	check(not sh.apps.has("Excel") and sh.apps[w.id]=="Word" and w.id in sh.shortcuts,"Remove earlier app and preserve other window and shortcut")
	button(d,view,view.product_rect(1))
	button(d,view,view.package_rect())
	button(d,view,view.package_rect())
	approve(d)
	check(not sh.apps.has("Word") and Files.locate(pc,doc),"Uninstall leaves documents")
	sh.open_office(doc)
	check(sh.current==2 and web.product=="word","Reinstall prompt for existing document")
	pc.queue_free()
	await process_frame

func licenses():
	var pc = machine("fen","licencje")
	var d = pc.desktop
	var sh = d.shell
	var disk = pc.startup.disk
	var config = disk.config
	install_app(pc,"word")
	var w = sh.windows[sh.current]
	w.insert_text("Poufne")
	w.save_as()
	w.filename = "Protokół"
	w.save(true)
	var doc = w.file
	var key = sh.Software.product_key(config,"word")
	check(not sh.Software.activated(config,"excel"),"Word activation independent of Excel")
	logout(d)
	pc.startup = Media.boot(pc)
	sign_in(d)
	sh = d.shell
	sh.open_office(doc)
	w = sh.windows[sh.current]
	check(w.prompt=="" and is_same(w.file,doc),"Activation survives a new session")
	# Simulate a previous install without activation metadata.
	sh.hide_app(w.id,true)
	config.erase("licenses")
	sh.open_office(doc)
	w = sh.windows[sh.current]
	check(w.prompt=="activation" and not w.file,"Do not open an existing file without activation")
	sh.office_clipboard = key
	button(d,w,w.license_button(1))
	button(d,w,w.license_button(2))
	check(w.prompt=="activation" and w.key_error,"Reject key from another installation")
	sh.office_clipboard = sh.Software.product_key(config,"excel")
	control(d,KEY_V)
	button(d,w,w.license_button(2))
	check(w.prompt=="activation" and w.key_error,"Reject Excel key in Word")
	sh.office_clipboard = sh.Software.product_key(config,"word")
	button(d,w,w.license_button(1))
	button(d,w,w.license_button(2))
	check(is_same(w.file,doc) and w.blocks[0].text=="Poufne","Resume pending document after activation")
	pc.queue_free()
	await process_frame

func fenora_suite():
	var pc = machine("fen","pakiet")
	var d = pc.desktop
	var sh = d.shell
	install_app(pc,"onlyoffice")
	var w = sh.windows[sh.current]
	for i in 2:
		button(d,w,w.pick(i))
		type_into(d,"42")
		control(d,KEY_S)
		type_into(d,"Pakiet")
		d.send(key_event(KEY_ENTER),true,true,false)
		var doc = w.file
		check(doc.kind==("docx" if i==0 else "xlsx"),"Save in Fenora ONLYOFFICE")
		sh.hide_app(w.id,true)
		sh.open_office(doc)
		w = sh.windows[sh.current]
		check(w.app=="ONLYOFFICE" and is_same(w.file,doc),"File association with installed suite")
		control(d,KEY_N)
	install_app(pc,"word")
	check(sh.apps.has("ONLYOFFICE") and sh.apps.has("Word"),"Side by side installation")
	pc.queue_free()
	await process_frame

func run():
	await fenora_suite()
	await licenses()
	await packages()
	var calc = Grid.new()
	calc.cells = {"A1":{"text":"=2+3*4"},"A2":{"text":"=(3-1)*2"},"A3":{"text":"=ŚREDNIA(A1:A2)"},"A4":{"text":"=A4"},"B1":{"text":"=A2/0"},"B2":{"text":"=MAX(A1:A2)+MIN(A1:A2)"}}
	check(calc.value("A3")=="9" and calc.value("B2")=="18","Ranges and precedence")
	check(calc.value("A4")=="#CYKL!" and calc.value("B1")=="#DZIEL/0!","Formula errors")
	for os in ["fen","luna","fen_srv","luna_srv"]:
		await exercise_office(os)
	await cross_system()
	print("Office applications failures = ",failures)
	quit(failures)
