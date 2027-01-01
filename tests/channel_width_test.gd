extends "res://tests/wireless_test.gd"
const Bands := Wifi.Bands

func run():
	var setup = await setup_air()
	var sw = setup[0]
	var ap = setup[4]
	var panel = web.device_site.dashboard
	var host = station("pomiar","luna_srv")
	host.global_position = ap.global_position+Vector3.RIGHT*0.5
	check(not Wifi.join(host,"Pracownicy","Praca123") and Roles.renew(host),"Wi-Fi DHCP")
	var lease = Net.address(host)
	var speeds := []
	panel.action("tab5")
	for width in [20,40,80,160]:
		panel.action("w:width"+str(width))
		check(Wifi.active(host).width==width,"Set width %d" % width)
		speeds.append(Net.internet_path(host).mbps)
	print("Link capacity 20 / 40 / 80 / 160 MHz = ",speeds)
	check(speeds==[286,574,1200,2400],"Width changes link capacity")
	check("160 MHz" in LinuxNet.run(host,["nmcli","dev","wifi","list"]),"Linux scan")
	check(140 not in Bands.channels("5",40) and 132 not in Bands.channels("5",80),"Reject incomplete blocks")
	check(Bands.overlap("5",36,80,{"channel":44,"width":20})==0.25,"Partial overlap")
	check(Bands.overlap("5",36,80,{"channel":52,"width":80})==0.0,"Separate blocks")
	check(Bands.overlap("6",1,160,{"channel":29,"width":80})==0.5,"6 GHz aligned block")
	check(Bands.overlap("2.4",1,40,{"channel":5,"width":20})>0,"2.4 GHz extension")
	panel.action("w:width80")
	var other = get_nodes_in_group("ap_mounts")[1]
	game.held_device = "ap_straton"
	other.interact(player)
	other.global_position = ap.global_position+Vector3.RIGHT
	pair("patch6a",jack(sw,"RJ45",6),jack(other,"RJ45"))
	Bands.configure(other,"5",true,44,20,80)
	var busy = Net.internet_path(host).mbps
	check(busy==600,"Different primaries sharing the same 80 MHz block")
	panel.action("w:auto")
	var cfg = Bands.settings(ap,"5")
	check(cfg.auto and cfg.channel==52 and cfg.width==80,"Auto moves to clean block")
	print("Manual shared / Auto Mbps = ",busy," / ",Net.internet_path(host).mbps)
	check(Net.internet_path(host).mbps==1200 and Net.address(host)==lease,"Auto restores throughput and IP")
	panel.action("w:power18")
	check(Bands.settings(ap,"5").auto,"Power preserves Auto")
	Bands.configure(other,"5",true,56,20,80)
	game._process(5.1)
	check(Wifi.active(host).channel==36,"Periodic scan follows neighbor change")
	Bands.configure(other,"5",true,36,20,80,true)
	Bands.rescan(self)
	check(Bands.settings(other,"5").channel==52 and Wifi.active(host).channel==36,"Two automatic APs remain stable")
	panel.action("w:channel56")
	Bands.rescan(self)
	check(not Bands.settings(ap,"5").auto and Wifi.active(host).channel==56,"Manual override")
	var cli = console(ap)
	check(cli.run("wifi radio 5 auto 20 160").begins_with("OK"),"Auto from serial")
	check(Bands.settings(ap,"5").width==160 and "Auto" in cli.run("show wifi"),"Report width and channel")
	check(not cli.run("wifi radio 5 140 20 80").begins_with("OK") and Bands.settings(ap,"5").auto,"Rejected change is atomic")
	check(cli.run("wifi radio 5 100 19").begins_with("OK") and Wifi.active(host).width==160,"Legacy CLI preserves width")
	check(not cli.run("wifi radio 2.4 auto 20 80").begins_with("OK"),"Reject 80 MHz on 2.4 GHz")
	check(cli.run("wifi radio 2.4 auto 16 40").begins_with("OK"),"Auto on 2.4 GHz")
	check(cli.run("wifi radio 6 auto 20 160").begins_with("OK"),"Auto on 6 GHz")
	var saved = Config.snapshot(ap)
	ap.set_meta("firmware",{"band_5":{"enabled":true,"channel":44,"power":18}})
	check(Bands.settings(ap,"5").width==20 and not Bands.settings(ap,"5").auto,"Old save")
	Config.restore(ap,saved)
	check(Bands.settings(ap,"6").auto and Bands.settings(ap,"6").width==160,"Firmware restore")
	other.device_type = "ap_nuvio"
	check(Bands.configure(other,"5",true,36,20,160)!="" and Bands.widths(other,"5")==[20,40,80],"Lower tier limit")
	print("Channel width failures = ",failures)
	await game.shutdown(1 if failures else 0)
