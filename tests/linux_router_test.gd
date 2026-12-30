extends "res://tests/netplan_acl_test.gd"
const NAT := "iptables -t nat -A POSTROUTING -s 10.3.0.0/24 -o eth0 -j MASQUERADE"
const RETURN := "iptables -A FORWARD -i eth0 -o eth1 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT"

func online(client):
	return not Media.uplink(client,client.startup.disk.config).is_empty()

func run():
	var router = machine("luna_srv","brama")
	var outside = machine("luna","biuro")
	var inside = machine("luna_srv","hala")
	var admin = term(router)
	var disk = router.startup.disk
	var data = disk.lunaris
	var files = data.files
	sudo(admin,"apt install iptables kea-dhcp4-server openssh-server")
	sudo(admin,"systemctl enable --now ssh")
	sudo(term(outside),"apt install nginx")
	sudo(term(outside),"systemctl start nginx")
	router.take_out("nic")
	check(router.install_into("nic","nic"),"Two network cards")
	wire(router,outside,"eth0","192.168.10.25")
	wire(router,inside,"eth1","10.3.0.15")
	var a = outside.startup.disk.config
	var b = inside.startup.disk.config
	a.gateway = "192.168.10.8"
	b.gateway = "10.3.0.8"
	# Model a powered switch on the ISP-facing segment.
	var sw = Node.new()
	root.add_child(sw)
	sw.set_meta("network_id","switch")
	sw.set_meta("internet",true)
	router.set_meta("internet",true)
	sw.set_meta("lan_paths",[{"dev":"eth0","other":"eth0","id":router.get_instance_id()},{"dev":"eth1","other":"eth0","id":outside.get_instance_id()}])
	router.get_meta("lan_paths")[0].id = sw.get_instance_id()
	outside.get_meta("lan_paths")[0].id = sw.get_instance_id()
	var file = Media.Plan.DEFAULT
	edit_config(admin,file,files[file],YAML)
	sudo(admin,"netplan apply")
	check(online(router) and not online(inside),"Only WAN has the Internet")
	check(enter(router,"cat /proc/sys/net/ipv4/ip_forward")=="0","Forwarding defaults off")
	check("sudo" in enter(router,"sysctl -w net.ipv4.ip_forward=1") and not data.ip_forward,"Elevation required")
	check(not Roles.resolve(inside,a.ip),"Isolated before routing")
	check("= 1" in sudo(admin,"sysctl -w net.ipv4.ip_forward=1"),"Enable routing")
	check("Odpowiedź" in enter(inside,"ping "+a.ip) and Roles.site(inside,a.ip).get("ip")==a.ip,"Route ICMP and HTTP")
	check(Roles.Net.path_to(inside,outside).get("mbps")==1000,"Carry bandwidth across forwarding interfaces")
	check(Roles.Net.source_ip(inside,outside)==b.ip,"Routed traffic keeps source IP")
	check(not Roles.Net.scan(inside).any(func(item):return item.name=="biuro"),"Keep discovery local")
	check(not online(inside) and "internetu" in enter(inside,"sudo apt update"),"No Internet without NAT")
	a.gateway = "192.168.10.1"
	check(not Roles.site(inside,a.ip),"Return path required")
	sudo(admin,NAT.replace("eth0","eth1"))
	sudo(admin,NAT.replace("10.3","10.5"))
	check(not online(inside),"Wrong NAT device and source do not match")
	sudo(admin,"iptables -t nat -F")
	sudo(admin,NAT)
	check(online(inside) and Roles.site(inside,a.ip).size()>0,"Masquerade routes replies through WAN IP")
	var isp = Node.new()
	root.add_child(isp)
	isp.set_meta("network_id","router_home")
	sw.get_meta("lan_paths").append({"dev":"eth2","other":"eth0","id":isp.get_instance_id(),"cable":"patch6a"})
	var wan = Roles.Net.internet_path(inside)
	check(wan.get("wan")==300 and wan.get("mbps")==1000,"Carry ISP and LAN speeds through Linux NAT")
	sw.get_meta("lan_paths").pop_back()
	isp.queue_free()
	check(Roles.Net.source_ip(inside,outside)=="192.168.10.8","NAT rewrites source IP")
	check("Odpowiedź" in enter(inside,"ping -c 1 1.1.1.1"),"Simulated Internet ICMP")
	check("aktualne" in enter(inside,"sudo apt update"),"Internet via NAT for apt")
	sudo(admin,"iptables -P FORWARD DROP")
	sudo(admin,"iptables -A FORWARD -i eth1 -o eth0 -j ACCEPT")
	check(not online(inside),"Return blocked")
	sudo(admin,RETURN)
	check(online(inside),"Established connections can return")
	sudo(admin,"iptables -I FORWARD -s 10.3.0.15 -j DROP")
	check(not online(inside),"First matching FORWARD rule wins")
	sudo(admin,"iptables -D FORWARD -s 10.3.0.15 -j DROP")
	check(online(inside),"Delete specific rule")
	b.gateway = "10.3.0.22"
	check(not online(inside),"Wrong default gateway")
	b.gateway = "10.3.0.8"
	sudo(admin,"ip link set eth0 down")
	check(not online(inside) and Roles.resolve(inside,b.gateway)==router,"WAN cut keeps LAN working")
	sudo(admin,"ip link set eth0 up")
	check(online(inside),"WAN restored")
	enter(router,"echo 0 | sudo tee /proc/sys/net/ipv4/ip_forward")
	check(not online(inside) and enter(router,"sysctl -n net.ipv4.ip_forward")=="0","Disable via proc")
	enter(router,"sudo sysctl -w net.ipv4.ip_forward=1")
	sudo(admin,"iptables-save > /etc/iptables/rules.v4")
	var path = Linux.Config.PATHS.iptables
	var saved = files[path]
	check("MASQUERADE" in saved and "FORWARD DROP" in saved,"Save both tables")
	sudo(admin,"iptables -t nat -F POSTROUTING")
	check(not online(inside),"Flush only nat")
	sudo(admin,"iptables-restore < /etc/iptables/rules.v4")
	check(online(inside),"Restore tables")
	files[path] = saved.replace("MASQUERADE","INVALID")
	sudo(admin,"iptables-restore < /etc/iptables/rules.v4")
	check(online(inside),"Invalid restore is atomic")
	files[path] = saved
	Media.boot(router)
	check(not online(inside) and not data.ip_forward,"Runtime forwarding resets on boot")
	edit_config(admin,"/etc/sysctl.conf","#net.ipv4.ip_forward=1","net.ipv4.ip_forward = 1")
	sudo(admin,"sysctl -p")
	check(online(inside),"Load sysctl.conf")
	Media.boot(router)
	check(online(inside),"Routing and firewall survive boot")
	var kea = Linux.Config.PATHS["kea-dhcp4"]
	files[kea] = files[kea].replace("192.168.10.","10.3.0.").replace('"pools":','"option-data": [{"name":"routers","data":"10.3.0.8"}], "pools":')
	b.gateway = "192.168.10.1"
	b.dhcp = true
	sudo(admin,"systemctl start kea-dhcp4")
	check(b.gateway=="10.3.0.8" and online(inside),"Kea provides router to DHCP client")
	check(not a.has("lease"),"DHCP never forwarded")
	enter(router,"echo net.ipv4.ip_forward=0 | sudo tee /etc/sysctl.d/90-router.conf")
	sudo(admin,"sysctl -p /etc/sysctl.d/90-router.conf")
	check(not online(inside),"Explicit sysctl.d configuration")
	for unit in [inside,outside,router,sw]: unit.queue_free()
	await process_frame
	print("Linux router failures = ",failures)
	quit(failures)
