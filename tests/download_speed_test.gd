extends "res://tests/transfer_speed_test.gd"

func run():
	var pc = workstation("biuro","192.168.10.45")
	var sh = pc.desktop.shell
	sh.launch(2)
	var browser = sh.windows[2]
	var app = browser.session
	browser._visit("fenora.com")
	var router = Node.new()
	var sw = Node.new()
	root.add_child(router)
	root.add_child(sw)
	for device in [pc,router,sw]: device.set_meta("internet",true)
	router.set_meta("network_id","router_core")
	sw.set_meta("network_id","switch_core")
	connect_pair(pc,sw,"eth1","eth0","patch7")
	connect_pair(sw,router,"eth1","eth0","patch5e")
	app.refresh()
	var downloads = Files.named(app.disk.root,"Pobrane")
	button(pc.desktop,browser,browser.download_rect())
	check(app.job.rate==117500000 and app.job.bytes==5800000000,"Internet download limited by 5e uplink")
	sh.tick(1.0)
	check(app.job.done==117500000 and not downloads.items,"No partial files")
	sw.get_meta("lan_paths")[1].cable = "patch6a"
	sh.tick(1.0)
	check(app.job.done==1292500000 and app.job.rate==1175000000,"Faster cable preserves transferred bytes")
	check(is_equal_approx(app.progress(app.job),1292.5/5800.0),"Taskbar progress uses bytes after speed change")
	sw.set_meta("network_id","switch")
	sh.tick(1.0)
	check(app.job.rate==293750000,"Switch limits browser transfer")
	pc._slots.nic.comp = "nic"
	sh.tick(1.0)
	check(app.job.rate==117500000,"Active adapter limit")
	pc._slots.nic.comp = "nic10"
	sw.set_meta("network_id","switch_core")
	router.set_meta("network_id","router_home")
	sh.tick(1.0)
	check(app.job.rate==35250000 and app.job.route.contains("300 Mb/s"),"ISP plan below port rate")
	router.set_meta("network_id","router_core")
	sh.tick(6.0)
	check(not app.job and downloads.items.size()==1,"ISO committed once")
	pc._slots.sata.comp = "pc_ssd1"
	var target = Files.root(pc.medium("sata"))
	app.download("fen","",target)
	check(app.job.rate==480000000,"Write speed of selected SATA SSD")
	sh.tick(5.0)
	app.activate(0)
	check(not app.job and not target.items,"Cancelled download leaves no file")
	pc._slots.sata.comp = "hdd"
	app.download("fen","",target)
	check(app.job.rate==140000000,"HDD write speed")
	sw.set_meta("lan_paths",[])
	sh.tick(0.6)
	check(not app.job and not target.items and "połączenie" in app.message,"Lost WAN stops transfer")
	pc.set_meta("internet",false)
	pc.set_meta("lan_paths",[])
	pc._slots.nic.comp = "wifi_pcie"
	app.config.wifi = true
	app.config.ssid = "Office"
	app.download("word")
	check(app.job.rate==90000000 and app.job.route.contains("Wi-Fi"),"Office radio speed")
	sh.tick(0.8)
	check(app.job.done==72000000,"Installer download progress")
	sh.tick(1.0)
	check(not app.job and app.recent_download.package=="word","Installer saved")
	var ap = preload("res://scripts/access_point.gd").new()
	root.add_child(ap)
	ap.device_type = "ap_straton"
	ap.set_meta("powered",true)
	ap.set_meta("internet",true)
	app.config.ssid = "Straton AX7"
	var bands = preload("res://scripts/wifi_bands.gd")
	check(not bands.configure(ap,"5",true,36,20,80),"Use 1200 Mbps radio for uplink comparison")
	connect_pair(ap,router,"eth0","eth1","patch5e")
	app.download("luna")
	check(app.job.rate==75000000,"AP limited by wired uplink")
	ap.get_meta("lan_paths")[0].cable = "patch6a"
	sh.tick(0.7)
	check(app.job.rate==90000000,"Radio limits faster AP uplink")
	check(not bands.configure(ap,"5",true,36,20,20),"Narrow live channel")
	sh.tick(0.7)
	check(app.job.rate==21450000,"Active download follows 20 MHz link")
	app.activate(0)
	for node in [pc,router,sw,ap]: node.queue_free()
	await process_frame
	print("Download speed failures = ",failures)
	quit(failures)
