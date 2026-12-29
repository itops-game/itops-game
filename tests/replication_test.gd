extends "res://tests/domain_test.gd"
const Rep := AD.Replica

func run():
	var a = machine("fen_srv","DC01")
	var b = machine("fen_srv","DC02")
	var pc = machine("fen","PC01")
	var first = a.startup.disk
	var second = b.startup.disk
	var client = pc.desktop
	var local = pc.startup.disk
	for key in ["directory","dns_service"]:
		check(Server.configure(a,key,Server.option(first,key),"install")=="","Install controller")
	check(AD.set_ou(first,"Staff","")=="","Parent unit")
	check(AD.create_user(first,"anna","Demo-01","Staff")=="","Initial account")
	check(AD.create_group(first,"Finanse","Staff")=="","Group")
	check(Accounts.membership(first,first.users.anna,"Finanse",true)=="","Membership")
	check(AD.policy(first,"Pulpit","Staff","@Finanse")=="","Policy")
	check(Rep.promote(b,"dc01","anna","Demo-01")!="" and not second.has("replica"),"Reject standard user")
	b.desktop.shell.open_msc("dssite.msc")
	var w = b.desktop.shell.windows[b.desktop.shell.current]
	pick(b.desktop,w,"+")
	form(b.desktop,w,["dc01","technik","test-34"])
	check(second.has("replica") and first.partners.size()==2,"Promotion through wizard")
	if not second.has("replica"):
		quit(1)
		return
	var backup = second.replica
	check(backup.users.anna.identity==first.users.anna.identity and not is_same(backup.users.anna,first.users.anna),"Detached identities")
	check(backup.ad.ous.has("Staff") and "Finanse" in backup.users.anna.groups and backup.ad.policies.size()==1,"Copy directory")
	client.shell.open_connection()
	var link = client.shell.client()
	link.mode = 4
	link.fields = ["dc02","technik","test-34"]
	link.submit()
	approve(client)
	check(local.config.get("domain_id")==first.realm and local.realm in first.ad.computers,"Join via replica")
	first.config.wifi = false
	check(AD.controller(pc)==b,"Failover to second DC")
	logout(client)
	send_password(client,"anna@biuro.example")
	send_password(client,"Demo-01")
	check(client.shell and Accounts.current(local).identity==first.users.anna.identity,"First logon while DC01 disconnected")
	if not client.shell:
		quit(1)
		return
	check(AD.change_password(pc,"Demo-01","Demo-02")=="","Change password on secondary")
	check(Accounts.verify(first.users.anna,"Demo-01"),"No changes across partition")
	AD.set_ou(first,"Other","")
	AD.create_user(backup,"adam","Demo-03","Staff")
	Rep.sync(a)
	check(not first.users.has("adam"),"Disconnected replication")
	first.config.wifi = true
	check(Rep.sync(b)==1 and first.users.has("adam") and backup.ad.ous.has("Other"),"Two-way catch-up")
	second.config.wifi = false
	check(AD.authenticate(pc,"BIURO\\anna","Demo-02").error=="" and AD.authenticate(pc,"BIURO\\anna","Demo-01").error!="","Password replicated back")
	second.config.wifi = true
	pc.queue_free()
	b.queue_free()
	a.queue_free()
	await process_frame
	print("AD replication and preferences failures = ",failures)
	quit(failures)
