extends "res://tests/domain_test.gd"

func join_pc(pc):
	var client = pc.desktop
	client.shell.open_connection()
	var link = client.shell.client()
	link.mode = 4
	link.fields = ["dc01","technik","test-34"]
	link.submit()
	approve(client)
	check(pc.startup.disk.config.has("domain_id"),"Joined domain")
	logout(client)

func enter_user(pc,name):
	send_password(pc.desktop,"BIURO\\"+name)
	send_password(pc.desktop,"Pass-123")
	check(pc.desktop.shell!=null,"Log in "+name)

func run():
	var dc = machine("fen_srv","DC01")
	var one = machine("fen","PC01")
	var two = machine("fen","PC02")
	var desk = dc.desktop
	var server = dc.startup.disk
	var local = one.startup.disk
	var other = two.startup.disk
	for key in ["directory","dns_service"]:
		check(Server.configure(dc,key,Server.option(server,key),"install")=="","Install controller")
	for name in ["anna","ola"]:
		check(AD.create_user(server,name,"Pass-123","")=="","Create "+name)
	var dist = Files.named(server.root,"Pobrane")
	var data = Files.named(server.root,"Obrazy")
	Files.download(server,"word","exe")
	check(Shares.publish(dc,dist,"Apps",{"@Komputery domeny":1},true)=="","Share installer")
	check(Shares.publish(dc,data,"Dane",{"@Wszyscy":2},true)=="","Share profile root")
	AD.policy(server,"Biuro","","")
	desk.shell.open_msc("gpmc.msc")
	var w = desk.shell.windows[desk.shell.current]
	w.select_tab(5)
	pick(desk,w,"deploy_word")
	form(desk,w,["\\\\DC01\\Apps"])
	for key in ["roaming","redirect_docs","redirect_desktop"]:
		pick(desk,w,key)
		form(desk,w,["\\\\DC01\\Dane"])
	join_pc(one)
	join_pc(two)
	enter_user(one,"anna")
	check(not Accounts.current(local).admin and "Word" in one.desktop.shell.apps,"Install as computer, not interactive admin")
	check(not Files.Software.activated(local.config,"word"),"No automatic activation")
	var docs = Files.named(local.root,"Dokumenty")
	var desktop = Files.desktop_folder(local)
	check(docs.has("redirected") and desktop.has("redirected"),"Both folders redirected")
	var file = Files.text_file("plan.txt")
	file.text = "Raport"
	check(Files.put(one,docs,file)=="","Write through redirection")
	check(Files.put(one,desktop,Files.text_file("start.txt"))=="","Create desktop item")
	var home = Files.named(data,"anna")
	check(is_same(Files.named(Files.named(home,"Dokumenty"),"plan.txt"),file),"Actual server file")
	check(Files.path(one,file).contains("DC01"),"Server path")
	local.config.wallpaper = 2
	local.config.seconds = true
	Files.put(one,Files.named(local.root,"Obrazy"),Files.text_file("logo.txt"))
	logout(one.desktop)
	check(not Files.desktop_folder(local).has("redirected"),"Unmount at logout")
	var profile = Files.named(home,"Profil.V6")
	check(profile.has("preferences") and not Files.named(profile,"Dokumenty") and not Files.named(profile,"Wspólne"),"Profile excludes redirected and shared folders")
	enter_user(two,"anna")
	check(other.config.get("wallpaper")==2 and other.config.seconds,"Personal preferences roam")
	check(Files.named(Files.named(other.root,"Obrazy"),"logo.txt").size()>0,"Profile files roam")
	check(Files.named(Files.named(other.root,"Dokumenty"),"plan.txt").get("text")=="Raport","Documents on second PC")
	check(Files.named(Files.desktop_folder(other),"start.txt").size()>0,"Desktop on second PC")
	server.config.wifi = false
	check(Files.put(two,Files.desktop_folder(other),Files.text_file("lost.txt"))!="","No writes across disconnected SMB")
	server.config.wifi = true
	logout(two.desktop)
	enter_user(one,"ola")
	check(not Files.named(Files.desktop_folder(local),"start.txt") and not local.config.seconds,"Per-user isolation")
	check(local.config.packages.count("word")==1,"Idempotent machine install")
	logout(one.desktop)
	for pc in [one,two,dc]: pc.queue_free()
	await process_frame
	print("Software, folder redirection and roaming failures = ",failures)
	quit(failures)
