extends "res://tests/shares_test.gd"

func run():
	var a = machine("fen","maria")
	var b = machine("luna","ola")
	for pc in [a,b]: pc.desktop.shell.launch(2)
	var w = a.desktop.shell.windows[2]
	var x = w.session
	var y = b.desktop.shell.windows[2].session
	w._visit("fenora.com")
	x.download("fen")
	check(x.job.rate==90000000,"One PCIe station")
	y.download("luna")
	check(x.job.rate==58750000 and y.job.rate==58750000,"Office ISP split equally")
	w.activate(w.back_button().get_center())
	check(x.browsing,"Continue browsing")
	w.activate(w.download_rect().get_center())
	check(x.downloads.size()==2 and x.downloads[1].rate==29375000 and y.job.rate==58750000,"Per-host fairness")
	x.tick(1.0)
	var first = x.job
	w.activate(w.transfer_button(0,0).get_center())
	x.tick(1.0)
	check(first.paused and first.done==29375000 and x.downloads[1].done==88125000,"Pause one file")
	w.activate(w.transfer_button(1,1).get_center())
	check(x.downloads.size()==1 and y.job.rate==90000000,"Cancelled jobs release bandwidth")
	w.activate(w.transfer_button(0,0).get_center())
	x.tick(1.0)
	check(first.done==88125000 and y.job.rate==58750000,"Resume at previous byte")
	x.download("fen")
	x.tick(240.0)
	var folder = Files.named(x.disk.root,"Pobrane")
	check(folder.items.size()==2 and folder.items[0].name!=folder.items[1].name,"Different names on simultaneous finish")
	for pc in [a,b]: pc.queue_free()
	await process_frame
	print("Concurrent download failures = ",failures)
	quit(failures)
