extends RefCounted
## Simulated local users on one OS disk. Never contacts the player's OS.
const Groups := preload("res://scripts/local_groups.gd")
const Files := preload("res://scripts/virtual_files.gd")
const PERSONAL := ["shortcuts","pins","dark","wallpaper","download_folder","small_icons","show_files","seconds","date","single_click","pointer_size","mouse_speed","scroll_rows","invert_scroll","editor_size","double_ms"]

static func _prefs(config: Dictionary) -> Dictionary:
	var prefs := {}
	for key in PERSONAL:
		if config.has(key):
			prefs[key] = config[key]
	return prefs

static func initialize(disk: Dictionary) -> void:
	disk.users = {}
	disk.shares = []
	disk.next_uid = 1000
	disk.realm = Crypto.new().generate_random_bytes(8).hex_encode()
	disk.defaults = _prefs(disk.config)
	disk.shared = Files.folder("Wspólne")
	disk.others = 1
	add(disk,disk.config.admin,"",true)
	disk.root = current(disk).home
	Files.Rights.owner(disk.shared,current(disk))
	mount(disk)

static func current(disk: Dictionary) -> Dictionary:
	return disk.users[disk.config.admin]

static func is_unix(disk: Dictionary) -> bool:
	return disk.edition.begins_with("luna")

static func role(disk: Dictionary,user: Dictionary) -> String:
	if is_unix(disk):
		return "sudo" if user.admin else "Użytkownik"
	return "Administrator" if user.admin else "Standardowy"

static func valid_login(login: String,unix: bool) -> bool:
	if login.length()<1 or login.length()>20 or login.begins_with("-") or login.to_lower() in ["root","system","nobody"]:
		return false
	if unix and (login in Groups.POSIX or login.to_lower()!=login or login.left(1).is_valid_int()):
		return false
	for c in login.to_lower():
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789-_":
			return false
	return true

static func password_problem(disk: Dictionary,login: String,password: String) -> String:
	var minimum: int = disk.config.get("password_min",4)
	if password.length()<minimum:
		return "Minimalna długość hasła to %d znaków." % minimum
	if disk.config.get("complex",false):
		if login.length()>=3 and password.to_lower().contains(login.to_lower()):
			return "Hasło nie może zawierać nazwy konta."
		var kinds := {}
		for c in password:
			if c.to_upper()!=c.to_lower():
				kinds["upper" if c==c.to_upper() else "lower"] = true
			else:
				kinds["digit" if c.is_valid_int() else "other"] = true
		if kinds.size()<3:
			return "Użyj trzech grup: małe i wielkie litery, cyfry, symbole."
	return ""

static func set_password(user: Dictionary,password: String) -> void:
	user.tickets = {}
	user.salt = Crypto.new().generate_random_bytes(16).hex_encode()
	user.digest = (user.salt+password).sha256_text()

static func verify(user: Dictionary,password: String) -> bool:
	return user.has("digest") and (user.salt+password).sha256_text()==user.digest

static func add(disk: Dictionary,login: String,password: String,admin: bool) -> String:
	if not valid_login(login,is_unix(disk)):
		return "Login do 20 znaków. Użyj liter, cyfr, - lub _." if not is_unix(disk) else "Użyj małych liter, cyfr, - i _. Zacznij od litery lub _."
	for key in disk.users:
		if key.to_lower()==login.to_lower():
			return "Taki login już istnieje."
	if login in disk.get("custom_groups",[]):
		return "Nazwa jest już zajęta przez grupę."
	if disk.users:
		var problem := password_problem(disk,login,password)
		if problem!="":
			return problem
	var profile := {}
	Files.initialize(profile)
	var user := {"login":login,"uid":disk.next_uid,"admin":admin,"team":admin,
		"access":2 if admin else 1,"home":profile.root,"prefs":disk.defaults.duplicate(true)}
	user.groups = ["users"] if is_unix(disk) else ["Użytkownicy"]
	user.identity = disk.realm+"-"+str(user.uid)
	Files.Rights.owner(user.home,user)
	if password!="":
		set_password(user,password)
	disk.next_uid += 1
	disk.users[login] = user
	return ""

static func set_role(disk: Dictionary,user: Dictionary,admin: bool) -> String:
	if not admin and user.admin and disk.users.values().filter(func(u):return u.admin).size()<=1:
		return "Wymagany jest co najmniej jeden administrator."
	user.admin = admin
	return ""

static func remove(disk: Dictionary,user: Dictionary) -> String:
	if is_same(user,current(disk)):
		return "Nie można usunąć bieżącego konta."
	if user.admin and disk.users.values().filter(func(u):return u.admin).size()<=1:
		return "Nie można usunąć ostatniego administratora."
	for share in disk.shares:
		share.grants.erase(user.identity)
	if is_unix(disk):
		for share in disk.shares:
			share.grants.erase("@"+user.login)
		for other in disk.users.values():
			other.groups.erase(user.login)
	disk.users.erase(user.login)
	return ""

static func access(disk: Dictionary,user: Dictionary) -> int:
	if is_unix(disk):
		return 2 if user.team else disk.others
	return user.access

static func mount(disk: Dictionary) -> void:
	var home: Dictionary = disk.root
	var rights := access(disk,current(disk))
	disk.shared_access = rights
	if rights and not Files.named(home,"Wspólne"):
		home.items.append(disk.shared)
	elif not rights:
		home.items.erase(disk.shared)

static func switch_profile(disk: Dictionary,login: String) -> void:
	current(disk).prefs = _prefs(disk.config)
	var user: Dictionary = disk.users[login]
	for key in PERSONAL:
		disk.config.erase(key)
	disk.config.merge(user.prefs,true)
	disk.config.admin = login
	disk.root = user.home
	mount(disk)

static func membership(disk: Dictionary,user: Dictionary,group: String,enable: bool) -> String:
	if not user or group not in Groups.names(disk):
		return "Nieznane konto lub grupa."
	var unix := is_unix(disk)
	if group in Groups.AUTO or (unix and group==user.login):
		return "Członkostwo automatyczne."
	if group==("sudo" if unix else "Administratorzy"):
		return set_role(disk,user,enable)
	if unix and group=="zespol":
		user.team = enable
	elif not enable:
		user.groups.erase(group)
	elif group not in user.groups:
		user.groups.append(group)
	return ""
