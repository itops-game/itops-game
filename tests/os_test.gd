extends "res://tests/post_test.gd"
## godot --headless --script res://tests/os_test.gd
const Media := preload("res://scripts/os_media.gd")

func press_row(app, index: int):
	app.row = index
	app.key(key_event(KEY_ENTER))
	if app.host.desktop.auth and app.host.desktop.auth.visible:
		approve(app.host.desktop)

func installer_password(app):
	press_row(app,4)
	send_password(app.host.desktop)
	send_password(app.host.desktop,"different")
	check(not app.plan.ready() and app.message!="" and not str(app.rows).contains("different"),"Require matching masked passwords")
	send_password(app.host.desktop)
	press_row(app,2)
	check(app.plan.ready() and app.plan.page=="","Confirm password before installing")

func choose_usb(machine):
	var bios = machine.bios
	bios.enter()
	for i in 5:
		bios.handle(KEY_RIGHT)
	bios.handle(KEY_MINUS)
	bios.page = bios.tabs.find("USB")
	bios.row = 1
	bios.refresh()
	bios.handle(KEY_ENTER)
	check(not bios.draft.usb1 and not Media.boot_usb(machine,bios.draft) and Media.boot_usb(machine)=="usb1","USB port draft blocks boot only after save")
	bios.handle(KEY_ENTER)
	check(bios.draft.boot=="usb" and bios.boot_disk().contains("USB"),"USB is selectable in Boot")
	bios.handle(KEY_F10)
	bios.handle(KEY_ENTER)
	await wait_phase(machine,machine.Phase.READY)
	check(machine.bios_settings.boot=="usb","Persist boot order on reboot")
	machine.finish_bios(false)

func server_cmd(app,cmd):
	app._execute("sudo "+cmd)
	approve(app.host.desktop)

func test_settings(app):
	server_cmd(app,"hostnamectl set-hostname node-02")
	check(app.config.host=="node-02","Edit and commit the hostname")
	server_cmd(app,"apt install openssh-server")
	check("internetu" in app.history.back() and not app.config.remote,"Offline apt blocked")
	server_cmd(app,"nmcli con mod eth0 ipv4.addresses 192.168.10.999/24")
	check(app.config.dhcp and "IPv4" in app.history.back(),"Invalid IPv4 rejected")
	server_cmd(app,"nmcli con mod eth0 ipv4.addresses 192.168.10.42/24 ipv4.gateway 192.168.20.1")
	check(app.config.dhcp and "Brama" in app.history.back(),"Reject a gateway outside the subnet")
	server_cmd(app,"nmcli con mod eth0 ipv4.addresses 192.168.10.42/24 ipv4.gateway 192.168.10.1")
	server_cmd(app,"nmcli con up eth0")
	check(not app.config.dhcp and app.config.ip=="192.168.10.42","Apply IPv4")

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var rack = game._racks[0]
	for model in ["kvm","kvm16","kvm32"]:
		for slot in range(36,42):
			check(not rack.fits(model,slot) and rack.install_device(model,slot)==null,"Keep LCD below roof "+model)
		check(rack.fits(model,35),"Highest safe position "+model)
	var ups = rack.install_device("ups_core",12)
	var kvm = rack.install_device("kvm",20)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	var pc = get_nodes_in_group("kvm_hosts")[0]
	var monitor = pc.get_parent().get_children().filter(func(n):return n.is_in_group("desk_slots") and n.device_type=="monitor")[0]
	var wall = game.SocketScript.new()
	wall.device_type = "power_socket"
	game.add_child(wall)
	wall.global_position = pc.global_position+Vector3(0,0.2,-1)
	pair("cord_pc",jack(wall,"230 V"),jack(pc,"C14"))
	pair("cord_pc",jack(wall,"230 V",1),jack(monitor,"C14"))
	pair("hdmi",jack(pc,"HDMI OUT"),jack(monitor,"HDMI IN"))
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(kvm,"C14"))
	pair("vga",jack(server,"VGA OUT"),jack(kvm,"VGA IN"))
	pair("usb_ab",jack(server,"USB-A"),jack(kvm,"USB-B"))
	server.press_power()
	pc.press_power()
	await wait_phase(server,server.Phase.READY)
	pc.finish_bios(false)
	server.finish_bios(false)
	check(server.desktop.system.mode=="error" and not server.desktop.editor.visible,"POST passes but an empty disk cannot run an OS")
	sign_in(pc.desktop)
	pc.desktop.send(key_event(KEY_TAB),false,true,false)
	pc.desktop.send(key_event(KEY_TAB),false,true,false)
	var app = pc.desktop.system
	check(app.heading=="Przeglądarka" and app.net!="","Office technician workstation with network")
	var downloads = Media.Files.named(app.disk.root,"Pobrane")
	app.config.wifi = false
	app.download("luna_srv")
	check(not app.job and not downloads.items,"Offline download blocked")
	app.config.wifi = true
	app.download("luna_srv")
	var wifi: String = pc.take_out("nic")
	app.tick(5)
	check(not downloads.items and not app.job,"Interrupted download")
	pc.install_into("nic",wifi)
	app.download("luna_srv")
	app.tick(app.job.duration+1.0)
	var source = app.recent_download
	check(downloads.items==[source] and source.get("image")=="luna_srv","Download only the selected edition")
	app.download("puls")
	app.tick(3)
	pc.desktop.shell.open_package(app.recent_download)
	pc.desktop.system.install_package(app.recent_download,false)
	approve(pc.desktop)
	pc.desktop.shell.tick(3)
	check(app.config.puls,"Install Puls USB before preparing media")
	game.held_device = "flash"
	check(field.attach(jack(pc,"USB-A",3))=="","Insert stick in front USB")
	pc.desktop.shell.open_iso(source)
	app = pc.desktop.system
	check(not Media.boot_usb(pc),"A downloaded ISO alone is not bootable")
	app.prepare_usb()
	press_row(app,1)
	field.unplug(jack(pc,"USB-A",3))
	app.tick(5)
	check(not game.held_media.has("iso"),"Unplugging cancels the write")
	field.attach(jack(pc,"USB-A",3))
	app.refresh()
	app.prepare_usb()
	press_row(app,0)
	check(not Media.boot_usb(pc),"Cancel confirmation")
	app.prepare_usb()
	press_row(app,1)
	app.tick(5)
	check(Media.boot_usb(pc)=="usb3","Burn selected ISO")
	check(field.unplug(jack(pc,"USB-A",3))=="" and game.held_media.iso=="luna_srv","ISO travels with pendrive")
	check(field.attach(jack(server,"USB-A"))!="","KVM USB already occupies the first socket")
	check(field.context(server._parts.usb1,true)!="" and field.active,"Open server USB view with flash in hand")
	check(field.view.ports[field.view.selected].slot=="usb1","Skip the occupied KVM USB socket")
	field.view.handle(key_event(KEY_E))
	check(server._slots.usb1.comp=="flash" and not field.active,"Plug flash in server")
	check(Media.boot(server).mode=="error","USB requires firmware boot selection")
	server.desktop.send(key_event(KEY_ENTER),false,true,true)
	await wait_phase(server,server.Phase.READY)
	await choose_usb(server)
	app = server.desktop.system
	check(app.mode=="install","USB boots installer")
	press_row(app,0)
	installer_password(app)
	press_row(app,5)
	press_row(app,1)
	check(app.job.kind=="install","Installation started before USB removal")
	app.tick(2)
	field.unplug(jack(server,"USB-A",1))
	app.tick(9)
	check(app.mode=="error" and server.medium("bay0").is_empty(),"Interrupted setup never commits a partial OS")
	field.attach(jack(server,"USB-A",1))
	server.finish_bios(true)
	await wait_phase(server,server.Phase.READY)
	server.finish_bios(false)
	app = server.desktop.system
	press_row(app,0)
	check(app.target=="bay0","Selectable target disk")
	press_row(app,1)
	press_row(app,0)
	send_password(server.desktop,"99999")
	check(app.editing=="size" and not app.plan.sizes,"Reject oversized partition")
	app.key(key_event(KEY_TAB))
	press_row(app,0)
	send_password(server.desktop,"1")
	press_row(app,0)
	press_row(app,0)
	check(app.message!="" and app.plan.page=="edit","Refuse system partition below minimum")
	press_row(app,1)
	check(app.plan.sizes.is_empty(),"Remove a planned partition")
	press_row(app,0)
	send_password(server.desktop,"1")
	press_row(app,1)
	app.key(key_event(KEY_ENTER))
	check(app.plan.sizes.size()==2 and app.plan.free_gb()==0,"Split disk and reserve EFI")
	press_row(app,1)
	press_row(app,0)
	press_row(app,2)
	installer_password(app)
	press_row(app,5)
	press_row(app,1)
	app.tick(10)
	check(server.bios_settings.boot=="bay0" and server.medium("nvme").is_empty(),"Boot installed disk only")
	field.unplug(jack(server,"USB-A",1))
	await wait_phase(server,server.Phase.READY)
	server.finish_bios(false)
	check(server.desktop.auth.selected().has("digest"),"Password set during setup")
	sign_in(server.desktop)
	app = server.desktop.system
	check(app.disk.partition==2 and app.disk.volumes[0].gb==1,"Persist system and data partitions")
	var data_root = app.disk.volumes[0].root
	var note = Media.Files.text_file("Volume.txt")
	check(Media.Files.put(server,data_root,note)=="" and Media.Files.path(server,note).contains("P1"),"Mount data partition")
	check(app.mode=="system" and app.disk.edition=="luna_srv","Boot installed server without USB")
	var iso = Media.Files.download(app.disk,"fen")
	check(Media.Files.paste(server,data_root,iso,true).contains("miejsca") and Media.Files.locate(server,iso),"Oversized ISO leaves source intact")
	test_settings(app)
	app.change_page(6)
	app.command = "ip addr"
	app.key(key_event(KEY_ENTER))
	check(app.history.back().contains("192.168.10.42/24"),"Terminal shows configured adapter")
	var router = rack.install_device("router",25)
	var switch = rack.install_device("switch",27)
	pair("cord_rack",jack(ups,"C13",2),jack(router,"C14"))
	pair("cord_rack",jack(ups,"C13",3),jack(switch,"C14"))
	pair("patch6a",jack(server,"RJ45"),jack(switch,"RJ45"))
	check(Media.uplink(server,app.config)=="","Switch without upstream cannot fetch ISO")
	server_cmd(app,"apt install nginx")
	check("nginx" not in app.disk.lunaris.installed,"Isolated switch cannot reach apt repository")
	pair("patch6a",jack(router,"RJ45"),jack(switch,"RJ45",1))
	check(Media.uplink(server,app.config)=="Ethernet","Ethernet via a powered switch and router")
	var wan = app.Discovery.internet_path(server)
	check(wan.get("wan")==2000 and wan.get("mbps")==1000,"Physical router and onboard port speed")
	server_cmd(app,"ip link set eth0 down")
	check(not Media.uplink(server,app.config),"Disable the connected Ethernet interface")
	server_cmd(app,"ip link set eth0 up")
	server_cmd(app,"apt install openssh-server kea-dhcp4-server samba")
	server_cmd(app,"systemctl enable --now ssh kea-dhcp4 smbd")
	check(app.config.dhcp_service and app.config.remote and app.config.files,"Install over powered LAN and enable services")
	var discovery := preload("res://scripts/network_discovery.gd")
	check(discovery.scan(server).size()==2,"Discover switch and router over the active LAN")
	server.bios_settings.onboard = false
	preload("res://scripts/device_power.gd").refresh(field.occupied)
	check(not Media.lan_up(server) and discovery.scan(server).is_empty(),"Onboard LAN disabled in firmware")
	server.bios_settings.onboard = true
	preload("res://scripts/device_power.gd").refresh(field.occupied)
	field.unplug(jack(router,"C14"))
	check(Media.uplink(server,app.config)=="","Unpowered router cuts access")
	check(discovery.scan(server).size()==1,"Local switch visible offline")
	# The two powered hosts have static LAN addresses, no Internet and no Wi-Fi.
	var net = pc.startup.disk.config
	net.wifi = false
	net.dhcp = false
	net.ip = "192.168.10.51"
	field.install_lead("patch7",pc,switch)
	var shares := preload("res://scripts/network_shares.gd")
	var docs = Media.Files.named(app.disk.root,"Dokumenty")
	var user = Media.Accounts.current(app.disk)
	check(shares.publish(server,docs,"Archiwum",{user.identity:1},true)=="","Publish from installed server")
	var smb = pc.desktop.shell.shares
	check(smb.authenticate(server,user.login,"test-34")=="" and smb.accessible().size()==1,"Authenticate through physical switch without Internet")
	game.held_device = ""
	check(field.unplug(jack(pc,"RJ45"))=="","Remove the network cable")
	check(not smb.valid(),"Unplug LAN during file sharing")
	server.press_power()
	pc.press_power()
	var drive: String = server.take_out("bay0")
	var data: Dictionary = server.ejected_media
	check(server.install_into("bay0",drive) and Media.boot(server).mode=="error","Identical replacement drive is blank")
	server.take_out("bay0")
	check(server.install_into("bay0",drive,data) and Media.boot(server).disk.config.host=="node-02","Settings follow original disk")
	var tower = rack.DeviceFactory.make("pc_dt4")
	check(Media.boot(tower).mode=="error","Warehouse computers have no system")
	for id in Media.IMAGES:
		Media.format_disk(tower.medium("nvme"),id,"pc-test","admin")
		tower.startup = Media.boot(tower)
		var client = preload("res://scripts/os_session.gd").new(tower)
		check(client.navigation().has("Role serwera")==Media.IMAGES[id].server,"Roles depend on edition "+id)
	game.add_child(tower)
	var keyboard = pc.station_keys
	var old_pos: Vector3 = pc.global_position
	var yaw: float = pc.get_parent().global_rotation.y
	pc.hide()
	tower.drop_loose_server(old_pos-Vector3.UP*0.208,yaw)
	check(tower.station_keys==keyboard and keyboard.keyboard_host==tower and keyboard.cable.visible,"Keyboard attached to replacement at vacated desk")
	check(tower.is_in_group("kvm_hosts"),"Warehouse PC selectable from KVM")
	await create_timer(0.5).timeout
	print("OS and media failures = ",failures)
	await game.shutdown(failures)
