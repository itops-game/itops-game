extends "res://tests/linux_tty_test.gd"
const YAML := """network:
  version: 2
  renderer: networkd
  ethernets:
    eth0:
      addresses: [192.168.10.8/24]
      routes:
        - to: default
          via: 192.168.10.1
          metric: 50
      nameservers:
        addresses: [192.168.10.1, 192.168.10.2]
    eth1:
      dhcp4: no
      addresses:
        - 10.3.0.8/24
"""

func wire(server,client,port,ip):
	var list = server.get_meta("lan_paths",[])
	list.append({"dev":port,"other":"eth0","id":client.get_instance_id()})
	server.set_meta("lan_paths",list)
	client.set_meta("lan_paths",[{"dev":"eth0","other":port,"id":server.get_instance_id()}])
	client.startup.disk.config.wifi = false
	client.startup.disk.config.dhcp = false
	client.startup.disk.config.ip = ip

func run():
	var server = machine("luna_srv","nas")
	var a = machine("luna","biuro")
	var b = machine("luna","hala")
	var admin = term(server)
	var disk = server.startup.disk
	var files = disk.lunaris.files
	sudo(admin,"apt install openssh-server nginx samba kea-dhcp4-server")
	sudo(admin,"systemctl enable --now ssh nginx smbd")
	server.take_out("nic")
	check(server.install_into("nic","nic"),"Add second NIC")
	wire(server,a,"eth0","192.168.10.25")
	wire(server,b,"eth1","10.3.0.15")
	var file = Media.Plan.DEFAULT
	edit_config(admin,file,files[file],YAML)
	check("poprawna" in sudo(admin,"netplan generate") and not disk.lunaris.adapters,"Validate without applying")
	check("Zastosowano" in sudo(admin,"netplan apply"),"Apply Netplan")
	check(enter(server,"hostname -I")=="192.168.10.8 10.3.0.8","Multiple static addresses")
	check(enter(server,"ip addr show eth1").contains("10.3.0.8/24"),"Address by port")
	check(disk.config.ip=="192.168.10.8" and "192.168.10.2" in files["/etc/resolv.conf"],"Primary route and DNS")
	for host in [a,b]:
		var expected = "192.168.10.8" if host==a else "10.3.0.8"
		var wrong = "10.3.0.8" if host==a else "192.168.10.8"
		check(Roles.resolve(host,expected)==server and not Roles.resolve(host,wrong),"Reach only the directly connected peer address")
		check(Roles.site(host,"nas").get("ip")==expected and not Roles.site(host,wrong),"Serve HTTP on the right address")
		check(expected in Roles.Net.ping(host,"nas"),"Ping on ingress port")
		var client = term(host)
		connect_to(client,"ssh technik@"+expected)
		check("10.3.0.8" in client.linux_cli.remote(["hostname","-I"]),"SSH sees both server addresses")
		check("sudo" in client.linux_cli.remote(["netplan","apply"]),"SSH requires elevation for Netplan")
		check("poprawna" in client.linux_cli.remote(["sudo","netplan","generate"]),"SSH validates the remote plan")
		client._execute("exit")
	check(not Roles.resolve(a,"hala") and not Roles.resolve(b,"biuro"),"No unintended forwarding")
	sudo(admin,"ip link set eth1 down")
	check(not Roles.site(b,"nas") and Roles.site(a,"nas").size()>0,"Only one link lost")
	sudo(admin,"ip link set eth1 up")
	check(Roles.site(b,"nas").size()>0,"Restore link")
	for bad in [YAML.replace("10.3.0.8","192.168.10.8"),YAML.replace("10.3.0.8","10.3.0.999"),YAML.replace("eth1:","eth99:"),YAML.replace("via:","  via:"),YAML.replace("192.168.10.1\n","10.0.0.1\n")]:
		files[file] = bad
		check("Zastosowano" not in sudo(admin,"netplan apply") and Roles.site(b,"10.3.0.8").size()>0,"Reject invalid plan atomically")
	files[file] = YAML
	var kea = Linux.Config.PATHS["kea-dhcp4"]
	files[kea] = files[kea].replace("192.168.10.","10.3.0.")
	b.startup.disk.config.dhcp = true
	sudo(admin,"systemctl start kea-dhcp4")
	check(b.startup.disk.config.get("lease_server")=="10.3.0.8","DHCP server on second subnet")
	check(not a.startup.disk.config.has("lease"),"No cross-subnet DHCP")
	Accounts.add(disk,"ola","ola-123",false)
	Accounts.add(disk,"jan","jan-123",false)
	var docs = Files.named(disk.root,"Dokumenty")
	enter(server,"mkdir Dokumenty/dzial")
	var dir = Files.named(docs,"dzial")
	enter(server,"cd Dokumenty")
	enter(server,"chmod 700 dzial")
	enter(server,"setfacl -m u:ola:rwx,g:users:r-x dzial")
	enter(server,"setfacl -d -m u:ola:rwx,g:users:r-x dzial")
	enter(server,"echo Raport > dzial/plan.txt")
	var item = Files.named(dir,"plan.txt")
	var info = Files.local_info(server,item)
	check(item.get("posix_acl",{}).has("users"),"Inherit file ACL")
	check(Files.Rights.calculate(info,disk.users.ola)==6 and Files.Rights.calculate(info,disk.users.jan)==4,"Group union and file creation mask")
	enter(server,"setfacl -m m::r-- dzial/plan.txt")
	check(Files.Rights.calculate(info,disk.users.ola)==4,"Explicit mask")
	enter(server,"getfacl dzial/plan.txt")
	check("#effective:r--" in "\n".join(admin.history.slice(-10)),"Render effective rights")
	enter(server,"chmod 660 dzial/plan.txt")
	check(Files.Rights.calculate(info,disk.users.ola)==6,"chmod adjusts ACL mask")
	enter(server,"setfacl -m u:ola:--- dzial/plan.txt")
	check(Files.Rights.calculate(info,disk.users.ola)==0,"Explicit user precedes groups")
	enter(server,"setfacl -x u:ola dzial/plan.txt")
	check(Files.Rights.calculate(info,disk.users.ola)==5,"Removing a named user recalculates the mask from the remaining group grants")
	enter(server,"mkdir dzial/pod")
	check(Files.named(dir,"pod").has("default_acl"),"Directory default ACL")
	enter(server,"setfacl -k dzial")
	check(not dir.has("default_acl") and dir.has("posix_acl"),"Remove defaults only")
	check(not Shares.publish(server,dir,"Dzial",{disk.users.ola.identity:2},false),"Publish ACL protected share")
	var session = Shares.new(b)
	check(not session.authenticate(server,"ola","ola-123") and session.enter(disk.shares[0]),"SMB through secondary address")
	check(Files.readable(session.locate(item)) and not Files.writable(session.locate(item)),"SMB respects POSIX mask")
	enter(server,"setfacl -m u:ola:rw- dzial/plan.txt")
	check(Files.writable(session.locate(item)),"Live ACL refresh on SMB")
	enter(server,"setfacl -R -b dzial")
	check(not item.has("posix_acl") and not dir.has("posix_acl"),"Recursive ACL reset")
	Media.boot(server)
	check(Media.device_ip(server,"eth1")=="10.3.0.8","Persist addresses on reboot")
	for machine_node in [a,b,server]: machine_node.queue_free()
	await process_frame
	print("Netplan and ACL failures = ",failures)
	quit(failures)
