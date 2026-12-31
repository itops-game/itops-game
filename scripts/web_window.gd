extends "res://scripts/desktop_window.gd"
## In-game browser. Addresses resolve only to pages in this virtual network.
const HOME := "iso.itops.com"
const FORMATS := ["exe","deb","run"]
var package_type := ""
var picker: Control
const DeviceSite := preload("res://scripts/device_site.gd")
var device_site: DeviceSite

func choosing() -> bool:
	return picker!=null and picker.visible

func save_rect() -> Rect2:
	if history[cursor]==OFFICE: return office_button(2)
	return Rect2(518,size.y-128,188,50)

func offer_save() -> bool:
	var url: String = history[cursor]
	return session.net!="" and (url in SITES or url in [PULS,OFFICE]) and Session.Firewall.web(ui.host,false)

func choose_folder() -> void:
	if not offer_save(): return
	if not picker:
		picker = preload("res://scripts/file_window.gd").new()
		add_child(picker)
		picker.setup(shell,id,session)
		picker.saving = true
		picker.position = Vector2.ZERO
		picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker.show()
	var place := Session.Files.named(session.disk.root,session.config.download_folder)
	picker.browse(place if place.get("kind")=="folder" else session.disk.root)
	editing_url = false
	queue_redraw()

func save_to(dest: Dictionary) -> void:
	var url: String = history[cursor]
	if url==PULS: session.download("puls",selected_format(),dest)
	elif url==OFFICE: session.download(product,office_format,dest)
	elif url in SITES: session.download(SITES[url],"",dest)
	if not session.message: picker.hide()
	else: picker.notice = session.message
	changed()

var first_download := 0

func scroll(amount: int) -> void:
	if choosing(): picker.scroll(amount)
	elif session.downloads and not session.browsing:
		first_download = clampi(first_download+amount,0,maxi(0,session.downloads.size()-3))
		queue_redraw()

func transfer_button(i: int,col: int) -> Rect2:
	return Rect2(size.x-247+col*119,151+i*111,110,40)

func back_button() -> Rect2:
	return Rect2(26,60,178,38)

func _download_list() -> void:
	chip(back_button(),"←  Wróć do stron")
	label(225,87,"Pobieranie  •  "+str(session.downloads.size()),23,ink,300,true)
	first_download = clampi(first_download,0,maxi(0,session.downloads.size()-3))
	for i in mini(3,session.downloads.size()):
		var item: Dictionary = session.downloads[first_download+i]
		var y := 115+i*111
		var width := size.x-302
		box(Rect2(18,y,size.x-36,103),panel,8,rule)
		label(33,y+25,item.file.name,17,ink,width-150,true)
		var rate := "Wstrzymano" if item.paused else Session.Operations.rate_text(item.rate)
		label(34+width-156,y+25,rate,17,tint,156,true,HORIZONTAL_ALIGNMENT_RIGHT)
		var progress := Session.progress(item)
		box(Rect2(34,y+35,width,7),rule,3)
		if progress>0: box(Rect2(34,y+35,width*progress,7),muted if item.paused else accent,3)
		var details := "%d%%    %s z %s" % [int(progress*100),Session.Files.size_text(int(item.done)),Session.Files.size_text(item.bytes)]
		if not item.paused: details += "    •    około %d s" % ceili(item.duration-item.elapsed)
		label(34,y+65,details,16,ink,width)
		var dest: String = Session.Files.path(ui.host,item.dest) if item.dest else session.config.download_folder
		label(34,y+89,item.route+"    •    "+dest,15,muted,width)
		chip(transfer_button(i,0),"Wznów" if item.paused else "Wstrzymaj",item.paused)
		chip(transfer_button(i,1),"Anuluj")
	label(26,size.y-72,"Kółko myszy przewija listę    •    Ctrl+J otwiera folder pobierania",16,muted,size.x-50)
	_footer(session.message if session.message else "Możesz wrócić do stron i rozpocząć kolejne pobieranie.")


func format_rect(i: int) -> Rect2:
	var span := minf(158,(size.x-336)/3)
	return Rect2(46+i*span,292,span-6,43)

func selected_format() -> String:
	return package_type if package_type!="" else ("deb" if unix else "exe")

const PULS := "puls.com"
const Software := Session.Software
const OFFICE := Software.SITE
var product := ""
var office_format := ""

func office_rect() -> Rect2:
	return Rect2(size.x-401,126,156,46)

func product_rect(i: int) -> Rect2:
	return Rect2(26,202+i*73,222,63)

func office_type(i: int) -> Rect2:
	return Rect2(298+i*141,311,132,39)

func office_button(i: int) -> Rect2:
	var width := (size.x-326)/3
	return Rect2(293+i*width,size.y-114,width-8,46)

func license_rect() -> Rect2:
	return Rect2(440,311,200,39)

func offers_key() -> bool:
	return not unix and product in Software.LICENSED

func select_product(key: String) -> void:
	product = key
	office_format = Software.default_format(key,unix)
	session.message = ""
	choice = 0
	queue_redraw()

func show_office(key: String) -> void:
	_visit(OFFICE)
	select_product(key)

func _office_page() -> void:
	var info: Dictionary = Software.PRODUCTS[product]
	var installed: bool = product in Software.installed(session.config)
	var compatible := (office_format=="exe")!=unix
	var colors := [Color("2056a4"),Color("126846"),Color("bd4927")]
	box(Rect2(1,107,size.x-2,70),Color("11284b"))
	label(30,151,"ITops",27,Color.WHITE,100,true)
	label(130,150,"/   Programy biurowe",23,Color("a2d7ff"),316)
	label(size.x-291,148,"Centrum pobierania",17,Color.WHITE,252,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Software.OFFICE.size():
		var key: String = Software.OFFICE[i]
		var r := product_rect(i)
		var selected := key==product
		box(r,panel if selected else paper,8,tint if selected else rule)
		icon(Software.PRODUCTS[key].name,r.position+Vector2(30,31),35)
		label(r.position.x+59,r.position.y+26,Software.PRODUCTS[key].name,17,ink,154,true)
		label(r.position.x+59,r.position.y+47,"Fenora i Lunaris" if i==2 else "Fenora",14,muted,154)
	var x := 298
	var index := Software.OFFICE.find(product)
	box(Rect2(270,193,size.x-295,size.y-247),panel,10,rule)
	box(Rect2(270,193,6,size.y-247),colors[index],3)
	label(x,237,info.name,29,ink,size.x-408,true)
	icon(info.name,Vector2(size.x-83,242),62)
	label(x,266,["Dokumenty tekstowe DOCX","Arkusze kalkulacyjne XLSX","Dokumenty DOCX i arkusze XLSX"][index],18,ink,size.x-434)
	var system := "Fenora" if office_format=="exe" else "Lunaris"
	label(x,295,system+"    /    x64    /    "+Software.size_text(product),16,muted,size.x-370)
	for i in info.formats.size():
		chip(office_type(i),"."+info.formats[i],office_format==info.formats[i])
	if offers_key():
		chip(license_rect(),"Kopiuj klucz produktu",choice==2)
	var hint: String = "Zapis do folderu "+session.config.download_folder
	if installed and offers_key():
		hint = "Produkt aktywowany" if Software.activated(session.config,product) else "Wymagana aktywacja kluczem produktu"
	elif not compatible:
		hint = "Pakiet do przeniesienia na komputer z systemem "+system+"."
	elif installed:
		hint = "Program jest zainstalowany na tym komputerze."
	elif office_format=="run":
		hint = "Nadaj pobranemu plikowi prawo wykonania."
	label(x,378,hint,16,tint,size.x-353)
	chip(office_button(0),"↓   Pobierz ."+office_format,choice==0)
	chip(office_button(1),"Uruchom" if installed else "Otwórz "+session.config.download_folder,choice==1)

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
	if normalized in ["office.com","onlyoffice.com"]:
		select_product("onlyoffice" if normalized=="onlyoffice.com" else "word")
		normalized = OFFICE
	if normalized==OFFICE and product=="":
		select_product("onlyoffice" if unix else "word")
	if normalized.is_empty():
		normalized = HOME
	if remember and normalized!=history[cursor]:
		history.resize(cursor+1)
		history.append(normalized)
		cursor += 1
	device_site = null
	if Session.Media.ipv4(normalized)>=0:
		var target := Session.Discovery.management_target(ui.host,normalized)
		if target.has("unit") or not Session.Server.site(ui.host,normalized):
			device_site = DeviceSite.new(self,normalized,target)
	elif session.net!="":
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
	var dest: Dictionary = Session.Files.locate(ui.host,session.recent_download).get("parent",Session.Files.named(session.disk.root,session.config.download_folder))
	files.browse(dest if dest.get("kind")=="folder" else session.disk.root,session.recent_download)

func _banner(r: Rect2, edition: String) -> void:
	var info: Dictionary = Session.Media.IMAGES[edition]
	var variant := int(info.unix)+int(info.server)*2
	draw_texture_rect(Wallpapers.get_texture(variant),r,false)
	box(r,Color("07163b38"))
	box(Rect2(r.position.x,r.end.y-47,r.size.x,47),Color("061332b8"))
	label(r.position.x+20,r.end.y-16,"Lunaris" if info.unix else "Fenora",23,Color.WHITE,r.size.x-40,true)

func _draw() -> void:
	if choosing(): return
	_chrome()
	if session.downloads and not session.browsing:
		_download_list()
		return
	for i in 4:
		chip(nav_rect(i),["←","→","↻","⌂"][i],false,(i!=0 or cursor>0) and (i!=1 or cursor<history.size()-1))
	var bar := url_rect()
	box(bar,panel,17,tint if editing_url else rule)
	icon("Przeglądarka",bar.position+Vector2(22,18),22)
	var prefix := "https://" if device_site or history[cursor] in [HOME,PULS,OFFICE] or history[cursor] in SITES else "http://"
	label(230,83,(address+"▏") if editing_url else prefix+history[cursor],17,ink,bar.size.x-58)
	chip(downloads_rect(),"↓   "+("Pobieranie "+str(session.downloads.size()) if session.downloads else session.config.download_folder),not session.downloads.is_empty())
	var url: String = history[cursor]
	if device_site:
		device_site.draw()
		return
	var site := {} if url in [HOME,PULS,OFFICE] or url in SITES else Session.Server.site(ui.host,url)
	if site:
		box(Rect2(1,107,size.x-2,82),Color("16375f"))
		label(42,158,site.name+"    /    Intranet",24,Color.WHITE,size.x-80,true)
		label(43,271,site.title,31,ink,size.x-86,true)
		label(45,319,"Fenora Server    •    IIS    •    "+site.ip+"    /    HTTP",17,muted,size.x-90)
	elif session.net!="" and not Session.Firewall.web(ui.host,false):
		icon("Ochrona",Vector2(86,198),70)
		label(49,288,"Zapora blokuje połączenie",30,ink,size.x-100,true)
		label(50,337,"Sprawdź reguły wychodzące dla DNS i HTTPS.",20,muted,size.x-100)
		chip(download_rect(),"Otwórz zaporę",true)
	elif session.net=="" or (url not in [HOME,PULS,OFFICE] and url not in SITES):
		icon("Przeglądarka",Vector2(86,198),70)
		label(49,288,"Brak połączenia z Internetem" if session.net=="" else "Nie znaleziono strony",30,ink,size.x-100,true)
		label(50,337,"Sprawdź połączenie w ustawieniach sieci." if session.net=="" else "Wróć do portalu, aby znaleźć witryny producentów.",20,muted,size.x-100)
		chip(download_rect(),"Sieć i Internet" if session.net=="" else "Strona główna",true)
	elif url==HOME:
		box(Rect2(1,107,size.x-2,85),Color("11284b"))
		label(31,157,"ITops",29,Color.WHITE,112,true)
		label(139,156,"/   Centrum pobierania",23,Color("a2d7ff"),400)
		chip(office_rect(),"Biuro   ›",choice==5)
		chip(tools_rect(),"Narzędzia   /   Puls USB   ›",choice==4)
		label(29,231,"Wybierz system operacyjny",24,ink,size.x-58,true)
		var width := (size.x-76)/2
		for i in 2:
			var r := Rect2(28+i*(width+20),251,width,size.y-304)
			box(r,panel,9,rule)
			_banner(Rect2(r.position+Vector2.ONE*9,Vector2(width-18,r.size.y-90)),"fen" if i==0 else "luna")
		for i in 4:
			chip(site_rect(i),"Komputery   ›" if i<2 else "Serwery   ›",i==choice)
	elif url==OFFICE:
		_office_page()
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
	if offer_save(): chip(save_rect(),"Zapisz jako…")
	_footer(session.message if session.message!="" else "Ctrl+L    Adres      •      Ctrl+J    Folder pobierania      •      Alt+←    Wstecz")

func _follow(i: int) -> void:
	var url: String = history[cursor]
	if session.net=="":
		shell.launch(3)
	elif not Session.Firewall.web(ui.host):
		shell.open_msc("wf.msc")
	elif url==HOME:
		_visit(["fenora.com","lunaris.com","fenora.com/server","lunaris.com/server",PULS,OFFICE][i])
	elif url==OFFICE:
		if i==2 and offers_key():
			shell.office_clipboard = Software.product_key(session.config,product)
			session.message = "Skopiowano klucz • "+shell.office_clipboard+"    /    Ctrl+V w programie "+Software.label(product)
		elif i==0:
			session.download(product,office_format)
		elif product in Software.installed(session.config):
			shell.launch(shell.apps.find(Software.PRODUCTS[product].name))
		else:
			_open_downloads()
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
	if choosing():
		picker.activate(p)
		queue_redraw()
		return
	if (not session.downloads or session.browsing) and save_rect().has_point(p) and offer_save():
		choose_folder()
		return
	if session.downloads and not session.browsing:
		if back_button().has_point(p): session.browsing = true
		for i in 3:
			for col in 2:
				if transfer_button(i,col).has_point(p): session.download_action(first_download+i,col==1)
		changed()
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
		if session.downloads: session.browsing = false
		else: _open_downloads()
	elif device_site:
		if p.y>=106: device_site.click(p)
	elif session.net!="" and not Session.Firewall.web(ui.host):
		if download_rect().has_point(p):
			shell.open_msc("wf.msc")
	elif session.net!="" and history[cursor]==HOME:
		if office_rect().has_point(p):
			_follow(5)
		if tools_rect().has_point(p):
			_follow(4)
		for i in 4:
			if site_rect(i).has_point(p):
				_follow(i)
				break
	elif session.net!="" and history[cursor]==OFFICE:
		for i in Software.OFFICE.size():
			if product_rect(i).has_point(p):
				select_product(Software.OFFICE[i])
		if offers_key() and license_rect().has_point(p):
			_follow(2)
		for i in Software.PRODUCTS[product].formats.size():
			if office_type(i).has_point(p):
				office_format = Software.PRODUCTS[product].formats[i]
		for i in 2:
			if office_button(i).has_point(p):
				_follow(i)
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
	if choosing():
		picker.key(event)
		queue_redraw()
		return
	if (not session.downloads or session.browsing) and event.ctrl_pressed and event.keycode==KEY_S:
		choose_folder()
		return
	if session.downloads and not session.browsing:
		if event.ctrl_pressed and event.keycode==KEY_J: _open_downloads()
		elif event.keycode==KEY_SPACE and not event.echo: session.download_action(first_download)
		elif event.keycode in [KEY_LEFT,KEY_BACKSPACE]: session.browsing = true
		elif event.keycode in [KEY_UP,KEY_DOWN]: scroll(-1 if event.keycode==KEY_UP else 1)
		changed()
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
	elif device_site:
		device_site.key(event)
	elif history[cursor]==OFFICE and offers_key() and event.ctrl_pressed and code==KEY_C:
		_follow(2)
	elif history[cursor]==OFFICE and code in [KEY_UP,KEY_DOWN]:
		select_product(Software.OFFICE[posmod(Software.OFFICE.find(product)+(1 if code==KEY_DOWN else -1),Software.OFFICE.size())])
	elif history[cursor]==PULS and code in [KEY_LEFT,KEY_RIGHT]:
		package_type = FORMATS[posmod(FORMATS.find(selected_format())+(1 if code==KEY_RIGHT else -1),FORMATS.size())]
	elif code in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
		var front: bool = history[cursor]==HOME
		var step := 2 if front and code in [KEY_UP,KEY_DOWN] else 1
		var count := 6 if front else (3 if history[cursor]==OFFICE and offers_key() else 2)
		choice = posmod(choice+(-step if code in [KEY_UP,KEY_LEFT] else step),count)
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		_follow(choice)
	changed()
