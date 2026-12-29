extends "res://tests/post_test.gd"
## godot --headless --script res://tests/accounts_test.gd
const Media := preload("res://scripts/os_media.gd")
const Accounts := Media.Accounts
const Files := Media.Files

func tap(desk,rect: Rect2):
	desk.pointer.position = rect.get_center()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	desk.send(click,true,true,false)
	click.pressed = false
	desk.send(click,true,true,false)

func button(desk,window,rect: Rect2):
	tap(desk,Rect2(rect.position+window.position,rect.size))

func settings(desk):
	desk.shell.launch(4)
	var w = desk.shell.windows[4]
	button(desk,w,w.settings_tab(6))
	check(w.accounts.visible,"Accounts tab")
	return w

func logout(desk):
	tap(desk,desk.shell.start_button())
	tap(desk,desk.shell.account_button(true))
	check(not desk.shell and desk.auth.visible,"Sign-out closes session")

func exercise(edition: String):
	var pc = preload("res://scripts/device_factory.gd").make("pc_dt5")
	root.add_child(pc)
	var disk = pc.medium("nvme")
	Media.format_disk(disk,edition,"test-01","technik")
	pc.startup = Media.boot(pc)
	pc.video_texture()
	var desk = pc.desktop
	desk.focus(true)
	var linux: bool = desk.unix
	check(not desk.shell and desk.auth.visible,"No desktop before login")
	if desk.text_mode: send_password(desk,"technik")
	send_password(desk,"aaaa")
	send_password(desk,"bbbb")
	check(not desk.shell and not disk.users.technik.has("digest"),"First password must match")
	if desk.text_mode: desk.auth.login()
	sign_in(desk)
	if linux:
		pc.install_into("usb3","wifi_usb")
		graphical_server(desk)
		for cmd in ["sudo apt install ufw","sudo ufw enable"]:
			desk.system._execute(cmd)
			approve(desk)
	var admin_home: Dictionary = disk.root
	check(Accounts.verify(disk.users.technik,"test-34"),"First password set")
	var private_file := Files.text_file("private.txt")
	var shared := Files.text_file("team.txt")
	check(Files.put(pc,disk.root,private_file)=="" and Files.put(pc,disk.shared,shared)=="","Admin writes files")
	var w = settings(desk)
	var a = w.accounts
	button(desk,w,a.control(3))
	approve(desk)
	check(disk.users.technik.admin and not a.message.is_empty(),"Cannot remove final administrator")
	button(desk,w,a.control(2))
	send_password(desk,"ola")
	send_password(desk,"pass-123")
	send_password(desk,"pass-123")
	check(not disk.users.has("ola"),"Creating account requires elevation")
	approve(desk)
	check(disk.users.has("ola") and not disk.users.ola.admin,"Create standard user via UI")
	var terminal_id = desk.shell.apps.find("Terminal" if linux else "Konsola")
	desk.shell.launch(terminal_id)
	var terminal = desk.system
	terminal._execute("sudo usermod -aG sudo ola" if linux else "net localgroup Administratorzy ola /add")
	approve(desk)
	check(disk.users.ola.admin,"Grant administrator rights in console")
	terminal._execute("sudo gpasswd -d ola sudo" if linux else "net localgroup Administratorzy ola /delete")
	approve(desk)
	check(not disk.users.ola.admin,"Revoke rights in console")
	terminal._execute("sudo adduser nowy" if linux else "net user nowy /add")
	check(desk.shell.current==4 and a.form=="add" and a.fields[0]=="nowy","Terminal opens local account form")
	a.reset()
	if linux:
		terminal._execute("sudo chmod 2770 /srv/zespol")
		approve(desk)
		check(Accounts.access(disk,disk.users.ola)==0,"No access for others")
		terminal._execute("sudo chmod 2775 /srv/zespol")
		approve(desk)
	check(Accounts.add(disk,"ola","different",true)!="","Reject duplicate")
	check(Accounts.remove(disk,disk.users.technik)!="","Protect active user")
	disk.config.seconds = true
	desk.shell.clipboard = private_file
	logout(desk)
	desk.send(key_event(KEY_RIGHT),true,true,false)
	send_password(desk,"wrong")
	check(not desk.shell and desk.auth.visible,"Deny wrong password")
	sign_in(desk,"pass-123")
	check(disk.config.admin=="ola" and not disk.config.seconds and not desk.shell.clipboard,"Isolated preferences and file clipboard")
	check(not is_same(disk.root,admin_home) and not Files.locate(pc,private_file),"Private profile inaccessible")
	check(Files.locate(pc,shared).size()>0 and not Files.writable(Files.locate(pc,shared)),"Read-only shared file")
	check(Files.put(pc,disk.shared,Files.text_file("x"))!="" and Files.rename_item(pc,shared,"new")!="","Deny create and rename")
	check(Files.remove(pc,shared)!="" and Files.paste(pc,disk.root,shared,true)!="","Deny delete and cut")
	check(Files.paste(pc,disk.root,shared,false)=="","Read-only permits copying out")
	desk.shell.open_note(shared)
	check(not desk.editor.editable and desk.read_only,"Read-only in editor")
	var old_shell = desk.shell
	tap(desk,desk.shell.start_button())
	tap(desk,desk.shell.account_button(false))
	desk.send(key_event(KEY_RIGHT),true,true,false)
	check(desk.auth.mode=="lock" and desk.auth.selected().login=="ola","Lock keeps active identity")
	send_password(desk,"pass-123")
	check(desk.shell==old_shell and not desk.auth.visible,"Unlock restores open window")
	w = settings(desk)
	a = w.accounts
	button(desk,w,w.settings_tab(0))
	button(desk,w,w.row_rect(2))
	check(disk.config.firewall and desk.auth.visible,"Do not change firewall before approval")
	if linux:
		check(desk.auth.mode=="denied","Non-sudoer cannot authorize")
		send_password(desk,"test-34")
		check(disk.config.firewall,"Cannot supply another user's password to sudo")
	else:
		check(desk.auth.mode=="uac" and desk.auth.selected().login=="technik","UAC asks for admin account")
		send_password(desk,"pass-123")
		check(desk.auth.visible and disk.config.firewall,"Own password is insufficient")
		approve(desk)
		check(not disk.config.firewall and not disk.users.ola.admin,"Elevate single operation only")
	button(desk,w,w.settings_tab(6))
	button(desk,w,a.control(6))
	send_password(desk,"pass-123")
	send_password(desk,"changed")
	send_password(desk,"changed")
	check(Accounts.verify(disk.users.ola,"changed"),"Own password changed")
	logout(desk)
	desk.send(key_event(KEY_LEFT),true,true,false)
	sign_in(desk)
	check(disk.config.seconds and is_same(disk.root,admin_home),"Restore original profile")
	w = settings(desk)
	a = w.accounts
	button(desk,w,a.control(1))
	button(desk,w,a.control(4))
	approve(desk)
	check(Accounts.access(disk,disk.users.ola)==2,"Grant shared write via group or ACL")
	button(desk,w,a.control(3))
	approve(desk)
	check(disk.users.ola.admin,"Promote account")
	logout(desk)
	desk.send(key_event(KEY_RIGHT),true,true,false)
	sign_in(desk,"changed")
	check(Files.writable(Files.locate(pc,shared)),"Effective share rights after re-login")
	w = settings(desk)
	a = w.accounts
	button(desk,w,a.control(0))
	button(desk,w,a.control(7))
	button(desk,w,a.action(true))
	send_password(desk,"changed" if linux else "")
	check(not disk.users.has("technik") and Files.locate(pc,shared).size()>0,"Delete other account and retain shared data")
	desk.focus(false)
	pc.queue_free()
	await process_frame

func run():
	for os in Media.IMAGES:
		await exercise(os)
	print("Login, users and access failures = ",failures)
	quit(failures)
