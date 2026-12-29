extends "res://tests/shares_test.gd"
## Exercise the same desktop associations and access checks on all editions.
const Pdf := preload("res://scripts/scan_pdf.gd")
const Printers := preload("res://scripts/printers.gd")
const BODY := "Raport (test)   •   Łódź\nZażółć gęślą jaźń\n\nKoniec 100%"

func exercise_pdf(edition):
	var pc = machine(edition,"pdf-01")
	graphical_server(pc.desktop)
	var desk = pc.desktop
	var sh = desk.shell
	var disk = pc.startup.disk
	var docs = Files.named(disk.root,"Dokumenty")
	var scan = Pdf.create("Skan.pdf",{"text":BODY,"channels":"CMYK"})
	var source = scan.data.get_string_from_ascii()
	check(source.begins_with("%PDF-1.4") and source.ends_with("%%EOF\n"),"PDF header and trailer")
	check(Pdf.read(scan).get("text")==BODY and Files.byte_size(scan)==scan.data.size(),"Lossless text and data length")
	check(Files.put(pc,docs,scan)=="","Create PDF")
	var viewer_id = sh.apps.find("Czytnik PDF")
	check(viewer_id>=0,"PDF association")
	var w = explorer(pc)
	w.browse(docs,scan)
	w.open_item()
	check(sh.current==viewer_id,"Explorer opens reader")
	if sh.current!=viewer_id:
		pc.queue_free()
		return
	var reader = sh.windows[viewer_id]
	check(reader.page.get("text")==BODY and reader.page.get("channels")=="CMYK","Scan rendered with Polish text and colour bars")
	button(desk,reader,reader.tool(2))
	check(reader.zoom>100,"Zoom in")
	reader.scroll(4)
	check(reader.offset>0,"Scroll A4")
	button(desk,reader,reader.tool(3))
	check(reader.offset==0 and reader.zoom<100,"Fit page")
	Printers.install(disk,"192.168.10.16")
	var shortcut = key_event(KEY_P)
	shortcut.ctrl_pressed = true
	desk.send(shortcut,true,true,false)
	var jobs = disk.printers[0].queue
	check(sh.printing.visible and not jobs,"Print dialog waits for confirmation")
	desk.send(key_event(KEY_ENTER),true,true,false)
	check(jobs.size()==1 and jobs[0].sheets[0]==BODY and jobs[0].channels=="CMYK","Reprint preserves the document")
	var desktop = Files.desktop_folder(disk)
	check(Files.paste(pc,desktop,scan,false)=="","Copy to desktop")
	var duplicate = Files.named(desktop,"Skan.pdf")
	sh.items.selected = duplicate
	sh.items.open_item()
	check(sh.current==viewer_id and is_same(reader.document,duplicate),"Open from desktop")
	check(Files.remove(pc,duplicate)=="","Delete opened copy")
	sh.files_changed()
	check(not reader.page and not reader.document,"Do not retain deleted content")
	sh.launch(viewer_id)
	button(desk,reader,reader.tool(0))
	check(sh.current==w.id and is_same(w.directory,docs),"Documents shortcut")
	var bad = scan.duplicate(true)
	bad.data = bad.data.slice(0,55)
	check(not Pdf.read(bad),"Reject truncated file")
	pc.queue_free()
	await process_frame

func run():
	for os in ["fen","luna","fen_srv","luna_srv"]:
		await exercise_pdf(os)
	print("PDF reader failures = ",failures)
	quit(failures)
