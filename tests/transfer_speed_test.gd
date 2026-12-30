extends "res://tests/shares_test.gd"
const Ops := preload("res://scripts/file_operations.gd")
const Net := Ops.Net

func connect_pair(a,b,dev_a,dev_b,cable):
	for pair in [[a,b,dev_a,dev_b],[b,a,dev_b,dev_a]]:
		var paths = pair[0].get_meta("lan_paths",[])
		paths.append({"id":pair[1].get_instance_id(),"dev":pair[2],"other":pair[3],"cable":cable})
		pair[0].set_meta("lan_paths",paths)

func workstation(name,ip):
	var pc = machine("fen",name)
	pc.take_out("nic")
	check(pc.install_into("nic","nic10"),"10 Gb/s adapter")
	var cfg = pc.startup.disk.config
	cfg.wifi = false
	cfg.dhcp = false
	cfg.ip = ip
	cfg.firewall = false
	return pc

func run():
	var client = workstation("grafika","192.168.10.45")
	var server = workstation("archiwum","192.168.10.40")
	var sw1 = Node.new()
	var sw2 = Node.new()
	root.add_child(sw1)
	root.add_child(sw2)
	sw1.set_meta("network_id","switch_core")
	sw2.set_meta("network_id","switch_core")
	connect_pair(client,sw1,"eth1","eth0","patch7")
	connect_pair(sw1,sw2,"eth1","eth0","patch6a")
	connect_pair(sw2,server,"eth1","eth2","patch8")
	var sh = client.desktop.shell
	var remote = server.startup.disk
	var dest = Files.named(client.startup.disk.root,"Dokumenty")
	var iso = Files.download(remote,"fen")
	var folder = Files.named(remote.root,"Pobrane")
	check(not Shares.publish(server,folder,"Archiwum",{remote.users.technik.identity:2},true),"Publish remote folder")
	check(not sh.shares.authenticate(server,"technik","test-34") and sh.shares.enter(remote.shares[0]),"SMB through two switches")
	var plan = Ops.prepare(client,dest,[iso],false)
	check(plan.get("rate")==1175000000,"10 Gb/s net payload")
	check(plan.route=="NVMe → LAN 10 Gb/s → NVMe","Show physical endpoints")
	var local = Files.download(client.startup.disk,"luna_srv")
	var upload = Ops.prepare(client,folder,[local],false)
	check(upload.rate==plan.rate,"Symmetric link limit on upload")
	server._slots.nvme.comp = "hdd4"
	check(Ops.prepare(client,dest,[iso],false).rate==170000000,"HDD read cap on remote host")
	check(Ops.prepare(client,folder,[local],false).rate==140000000,"HDD write cap on remote host")
	server._slots.nvme.comp = "pc_m2_512"
	client._slots.sata.comp = "pc_ssd1"
	var sata = Files.root(client.medium("sata"))
	check(Ops.prepare(client,sata,[iso],false).rate==480000000,"Local SATA write cap")
	var ssd = Ops.prepare(client,sata,[local],false)
	client._slots.sata.comp = "hdd"
	var hdd = Ops.prepare(client,sata,[local],false)
	var nvme = Ops.prepare(client,dest,[local],false)
	check(nvme.duration<ssd.duration and ssd.duration<hdd.duration,"Same ISO, three disk speeds")
	check(Ops.prepare(client,dest,[local],true).duration==0,"Same-volume move does not stream data")
	client._slots.nic.comp = "nic25"
	check(Ops.prepare(client,dest,[iso],false).rate==293750000,"Client 2.5 Gb/s adapter")
	client._slots.nic.comp = "nic10"
	server._slots.nic.comp = "nic"
	check(Ops.prepare(client,dest,[iso],false).rate==117500000,"Remote 1 Gb/s adapter")
	server._slots.nic.comp = "nic10"
	sw2.set_meta("network_id","switch")
	check(Ops.prepare(client,dest,[iso],false).rate==293750000,"Second switch limits path to 2.5 Gb/s")
	sw1.set_meta("network_id","switch_home")
	check(Ops.prepare(client,dest,[iso],false).rate==117500000,"First switch limits path to 1 Gb/s")
	sw1.set_meta("network_id","switch_core")
	sw2.set_meta("network_id","switch_core")
	var trunk = sw1.get_meta("lan_paths")[1]
	trunk.cable = "patch5e"
	var view = explorer(client)
	view.browse(folder,iso)
	view.tool(2)
	view.browse(dest)
	view.tool(4)
	check(sh.copying.rate==117500000 and Ops.rate_text(sh.copying.rate)=="117,5 MB/s","Slower cable between switches")
	sh.tick(1.0)
	check(sh.copying.done==117500000,"One second of displayed throughput")
	trunk.cable = "patch6a"
	sh.tick(1.0)
	check(sh.copying.done==1292500000 and sh.copying.rate==1175000000,"Renegotiate without resetting transferred bytes")
	sh.tick(5.0)
	check(not sh.copying and Files.named(dest,iso.name),"Commit completed network copy")
	view.tool(4)
	sw1.set_meta("lan_paths",[])
	sh.tick(0.6)
	check(not sh.copying and dest.items.size()==2 and sh.permissions.visible,"Disconnect aborts without partial data")
	for node in [client,server,sw1,sw2]: node.queue_free()
	await process_frame
	print("Transfer speed failures = ",failures)
	quit(failures)
