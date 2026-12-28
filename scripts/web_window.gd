extends "res://scripts/desktop_window.gd"
## In-game browser. Addresses resolve only to pages in this virtual network.
const HOME := "iso.itops.com"
const FORMATS := ["exe","deb","run"]
var package_type := ""

func format_rect(i: int) -> Rect2:
	var span := minf(158,(size.x-336)/3)
	return Rect2(46+i*span,292,span-6,43)

func selected_format() -> String:
	return package_type if package_type!="" else ("deb" if unix else "exe")

const PULS := "puls.com"
const SITES := {"fenora.com":"fen","fenora.com/server":"fen_srv","lunaris.com":"luna","lunaris.com/server":"luna_srv"}
var history := [HOME]
var cursor := 0
var address := HOME
var editing_url := false
var replace_url := false

func nav_rect(i: int) -> Rect2:
	return Rect2(13+i*43,58,39,37)

func url_rect() -> Rect2:
	return Rect2(190,58,size.x-343,37)

func downloads_rect() -> Rect2:
	return Rect2(size.x-144,58,130,37)

func tools_rect() -> Rect2:
	return Rect2(size.x-234,126,205,46)

func site_rect(i: int) -> Rect2:
	var card := (size.x-76)/2
	var x := 28+(i%2)*(card+20)
	return Rect2(x+16+floori(i/2.0)*(card-24)/2,size.y-112,(card-40)/2,42)

func download_rect() -> Rect2:
	return Rect2(46,size.y-128,234,50)

func puls_link() -> Rect2:
	return Rect2(46,340,minf(461,size.x-365),36)

func alternate_rect() -> Rect2:
	return Rect2(293,size.y-128,211,50)

func _visit(url: String,remember := true) -> void:
	var normalized := url.strip_edges().to_lower().trim_prefix("https://").trim_prefix("http://").trim_prefix("www.").trim_suffix("/")
	if normalized.is_empty():
		normalized = HOME
	if remember and normalized!=history[cursor]:
		history.resize(cursor+1)
		history.append(normalized)
		cursor += 1
	if session.net!="":
		Session.Firewall.web(ui.host)
	address = normalized
	editing_url = false
	choice = 0
	session.message = ""
	session.refresh()
	queue_redraw()

func _history(step: int) -> void:
	cursor = clampi(cursor+step,0,history.size()-1)
	_visit(history[cursor],false)

func _open_downloads() -> void:
	shell.launch(shell.apps.find("Pliki"))
	var files: Control = shell.windows[shell.current]
	var dest := Session.Files.named(session.disk.root,session.config.download_folder)
	files.browse(dest if dest.get("kind")=="folder" else session.disk.root,session.recent_download)

func _banner(r: Rect2, edition: String) -> void:
	var info: Dictionary = Session.Media.IMAGES[edition]
	var variant := int(info.unix)+int(info.server)*2
	draw_texture_rect(Wallpapers.get_texture(variant),r,false)
	box(r,Color("07163b38"))
	box(Rect2(r.position.x,r.end.y-47,r.size.x,47),Color("061332b8"))
	label(r.position.x+20,r.end.y-16,"Lunaris" if info.unix else "Fenora",23,Color.WHITE,r.size.x-40,true)

func _draw() -> void:
	_chrome()
	if session.job:
		_transfer()
		return
	for i in 4:
		chip(nav_rect(i),["←","→","↻","⌂"][i],false,(i!=0 or cursor>0) and (i!=1 or cursor<history.size()-1))
	var bar := url_rect()
	box(bar,panel,17,tint if editing_url else rule)
	icon("Przeglądarka",bar.position+Vector2(22,18),22)
	label(230,83,(address+"▏") if editing_url else "https://"+history[cursor],17,ink,bar.size.x-58)
	chip(downloads_rect(),"↓   "+session.config.download_folder)
	var url: String = history[cursor]
	if session.net!="" and not Session.Firewall.web(ui.host,false):
		icon("Ochrona",Vector2(86,198),70)
		label(49,288,"Zapora blokuje połączenie",30,ink,size.x-100,true)
		label(50,337,"Sprawdź reguły wychodzące dla DNS i HTTPS.",20,muted,size.x-100)
		chip(download_rect(),"Otwórz zaporę",true)
	elif session.net=="" or (url not in [HOME,PULS] and url not in SITES):
		icon("Przeglądarka",Vector2(86,198),70)
		label(49,288,"Brak połączenia z Internetem" if session.net=="" else "Nie znaleziono strony",30,ink,size.x-100,true)
		label(50,337,"Sprawdź połączenie w ustawieniach sieci." if session.net=="" else "Wróć do portalu, aby znaleźć witryny producentów.",20,muted,size.x-100)
		chip(download_rect(),"Sieć i Internet" if session.net=="" else "Strona główna",true)
	elif url==HOME:
		box(Rect2(1,107,size.x-2,85),Color("11284b"))
		label(31,157,"ITops",29,Color.WHITE,112,true)
		label(139,156,"/   Centrum pobierania",23,Color("a2d7ff"),400)
		chip(tools_rect(),"Narzędzia   /   Puls USB   ›",choice==4)
		label(29,231,"Wybierz system operacyjny",24,ink,size.x-58,true)
		var width := (size.x-76)/2
		for i in 2:
			var r := Rect2(28+i*(width+20),251,width,size.y-304)
			box(r,panel,9,rule)
			_banner(Rect2(r.position+Vector2.ONE*9,Vector2(width-18,r.size.y-90)),"fen" if i==0 else "luna")
		for i in 4:
			chip(site_rect(i),"Komputery   ›" if i<2 else "Serwery   ›",i==choice)
	elif url==PULS:
		box(Rect2(1,107,size.x-2,80),Color("0a473e"))
		label(38,157,"Puls",28,Color.WHITE,190,true)
		label(size.x-405,155,"NARZĘDZIA    /    NOŚNIKI USB",16,Color("9ee8d7"),360,true,HORIZONTAL_ALIGNMENT_RIGHT)
		var art := Rect2(size.x-278,211,235,152)
		box(art,Color("0b3738"),12)
		for i in 3:
			draw_arc(art.get_center(),52+i*9,0,TAU,64,Color("1a6760"),1.8,true)
		icon("Puls USB",art.get_center(),83)
		label(46,235,"Puls USB 2.0",33,ink,size.x-338,true)
		label(47,271,"Wybierz wersję instalatora    /    x64    /    9,4 MB",17,muted,size.x-338)
		for i in FORMATS.size():
			chip(format_rect(i),["Fenora  .exe","Lunaris  .deb","Lunaris  .run"][i],selected_format()==FORMATS[i])
		var hint: String = "Zapis do folderu "+session.config.download_folder+"."
		if (selected_format()=="exe")==unix:
			hint = "Ta wersja jest przeznaczona dla innego systemu."
		elif selected_format()=="run":
			hint = "Po pobraniu nadaj plikowi prawo wykonania."
		label(47,362,hint,16,tint,size.x-338)
		chip(download_rect(),"↓   Pobierz ."+selected_format(),choice==0)
		chip(alternate_rect(),"Otwórz Puls USB" if session.config.puls else "Otwórz "+session.config.download_folder,choice==1)
	else:
		var edition: String = SITES[url]
		var info: Dictionary = Session.Media.IMAGES[edition]
		var brand := "Lunaris" if info.unix else "Fenora"
		box(Rect2(1,107,size.x-2,66),Color("44203e") if info.unix else Color("123974"))
		label(38,150,brand,25,Color.WHITE,250,true)
		label(size.x-385,148,"Pomoc techniczna   /   Pobieranie",17,Color("e1ebff"),345,false,HORIZONTAL_ALIGNMENT_RIGHT)
		var art := Rect2(size.x-306,203,270,163)
		_banner(art,edition)
		label(47,232,"OBRAZ INSTALACYJNY",16,tint,360,true)
		label(45,282,info.name,33,ink,size.x-370,true)
		label(47,328,"ISO    /    64-bit    /    "+info.size,20,muted,380)
		if session.config.puls:
			label(47,360,"Pobrany plik otwórz w programie Puls USB.",17,muted,size.x-370)
		else:
			chip(puls_link(),"Potrzebujesz programu do USB?    Pobierz Puls USB   ›")
		chip(download_rect(),"↓   Pobierz ISO",choice==0)
		chip(alternate_rect(),"Wersja na PC" if info.server else "Wersja serwerowa",choice==1)
	_footer(session.message if session.message!="" else "Ctrl+L    Adres      •      Ctrl+J    Folder pobierania      •      Alt+←    Wstecz")

func _follow(i: int) -> void:
	var url: String = history[cursor]
	if session.net=="":
		shell.launch(3)
	elif not Session.Firewall.web(ui.host):
		shell.open_msc("wf.msc")
	elif url==HOME:
		_visit(["fenora.com","lunaris.com","fenora.com/server","lunaris.com/server",PULS][i])
	elif url==PULS:
		if i==0:
			session.download("puls",selected_format())
		elif session.config.puls:
			shell.launch(shell.apps.find("Puls USB"))
		else:
			_open_downloads()
	elif url not in SITES:
		_visit(HOME)
	elif i==0:
		session.download(SITES[url])
	else:
		_visit(url.trim_suffix("/server") if url.ends_with("/server") else url+"/server")

func activate(p: Vector2) -> void:
	if session.job:
		super.activate(p)
		return
	editing_url = url_rect().has_point(p)
	replace_url = editing_url
	address = history[cursor]
	if nav_rect(0).has_point(p):
		_history(-1)
	elif nav_rect(1).has_point(p):
		_history(1)
	elif nav_rect(2).has_point(p):
		_visit(history[cursor],false)
	elif nav_rect(3).has_point(p):
		_visit(HOME)
	elif downloads_rect().has_point(p):
		_open_downloads()
	elif session.net!="" and not Session.Firewall.web(ui.host):
		if download_rect().has_point(p):
			shell.open_msc("wf.msc")
	elif session.net!="" and history[cursor]==HOME:
		if tools_rect().has_point(p):
			_follow(4)
		for i in 4:
			if site_rect(i).has_point(p):
				_follow(i)
				break
	elif not session.config.puls and history[cursor] in SITES and session.net!="" and puls_link().has_point(p):
		_visit(PULS)
	elif history[cursor]==PULS and session.net!="" and p.y>=292 and p.y<335:
		for i in FORMATS.size():
			if format_rect(i).has_point(p):
				package_type = FORMATS[i]
	elif download_rect().has_point(p):
		_follow(0)
	elif alternate_rect().has_point(p) and (history[cursor] in SITES or history[cursor]==PULS) and session.net!="":
		_follow(1)
	changed()

func key(event: InputEventKey) -> void:
	if session.job:
		super.key(event)
		return
	var code := event.keycode
	if event.ctrl_pressed and code==KEY_L:
		editing_url = true
		replace_url = true
	elif event.ctrl_pressed and code==KEY_J:
		_open_downloads()
	elif event.alt_pressed and code in [KEY_LEFT,KEY_RIGHT]:
		_history(-1 if code==KEY_LEFT else 1)
	elif editing_url:
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			_visit(address)
		elif code==KEY_BACKSPACE:
			address = "" if replace_url else address.left(-1)
			replace_url = false
		elif event.unicode>32 and event.unicode<127:
			address = (("" if replace_url else address)+String.chr(event.unicode)).left(72)
			replace_url = false
	elif history[cursor]==PULS and code in [KEY_LEFT,KEY_RIGHT]:
		package_type = FORMATS[posmod(FORMATS.find(selected_format())+(1 if code==KEY_RIGHT else -1),FORMATS.size())]
	elif code in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		var front: bool = history[cursor]==HOME
		var step := 2 if front and code in [KEY_UP,KEY_DOWN] else 1
		choice = posmod(choice+(-step if code in [KEY_UP,KEY_LEFT] else step),5 if front else 2)
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		_follow(choice)
	changed()
