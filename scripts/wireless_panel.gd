extends RefCounted
const Wifi := preload("res://scripts/wireless.gd")
const FIELDS := {
	"name":["Nazwa sieci (SSID)","Do 32 bajtów. Nazwa Office jest zarezerwowana."],
	"vid":["VLAN sieci Wi-Fi","Wpisz numer 2–4094 lub 1 dla ramek bez znacznika (Native)."],
	"password":["Hasło Wi-Fi do gry","Wpisz 8–63 znaki. Nie używaj prawdziwego hasła."]
}
const Bands := Wifi.Bands
var band := "5"
var client_page := 0
var draft := {}
var index := 0
var removing := -1
var field := ""

func draw(w: RefCounted) -> void:
	var ap: Node = w.unit
	var rows := Wifi.profiles(ap)
	var maximum := Wifi.limit(ap)
	var home := ap.is_in_group("wireless_routers")
	if draft:
		w.view.draw_rect(Rect2(30,143,980,415),w.CARD)
		w.label(55,185,"Nowa sieć Wi-Fi" if index==rows.size() else "Edycja sieci Wi-Fi",23,w.accent)
		w.label(55,228,"Nazwa sieci (SSID)",16,w.DIM)
		w.button(55,243,595,draft.ssid if draft.ssid else "Wpisz nazwę","w:name")
		w.label(685,228,"VLAN na porcie Ethernet",16,w.DIM)
		if maximum>1: w.button(685,243,295,Wifi.vlan_name(draft.vid),"w:vid")
		else: w.label(685,267,"Bez tagowania 802.1Q",17)
		w.label(55,322,"Zabezpieczenia",16,w.DIM)
		var x := 55
		for mode in Wifi.modes(ap):
			w.button(x,335,155,Wifi.LABEL[mode],"w:mode"+mode,mode==draft.mode)
			x += 166
		if draft.mode=="open":
			w.label(55,426,"Sieć otwarta. Każdy klient w zasięgu może się połączyć.",17,w.WARN)
		else:
			w.label(55,424,"Hasło sieci",17)
			var message := "Zachowaj obecne hasło" if draft.get("key","") else "Ustaw hasło"
			w.button(210,400,440,"••••••••    /    Zmień hasło" if draft.password else message,"w:password")
		w.label(55,476,"Native wysyła ruch bez znacznika. Dla pozostałych VLAN-ów ustaw trunk na switchu." if maximum>1 else ("Sieć Wi-Fi korzysta z lokalnej sieci LAN routera." if home else "Ten model korzysta z VLAN-u portu access na switchu."),16,w.DIM,919)
		w.button(651,503,153,"Anuluj","w:cancel")
		w.button(819,503,161,"Zapisz","w:save",true)
		return
	w.label(33,167,"Sieci Wi-Fi    %d / %d" % [rows.size(),maximum],22,w.accent)
	w.button(358,139,228,"Ruch lokalny    "+("WŁ." if w.cfg("lan") else "WYŁ."),"lan",w.cfg("lan"))
	w.button(597,139,186,"Radio    "+("WŁ." if w.cfg("radio") else "WYŁ."),"radio",w.cfg("radio"))
	if rows.size()<maximum: w.button(794,139,216,"+   Dodaj sieć","w:add")
	else: w.label(805,163,"Osiągnięto limit SSID",16,w.DIM)
	for j in 4: w.label([45,99,493,688][j],210,["Nr","Nazwa sieci (SSID)","Zabezpieczenia","VLAN"][j],16,w.DIM)
	for i in rows.size():
		var p: Dictionary = rows[i]
		var y := 219+i*43
		w.view.draw_rect(Rect2(30,y,980,40),w.CARD)
		w.label(45,y+26,str(i+1),16,w.DIM)
		w.label(99,y+26,p.ssid,17,w.WHITE,380)
		w.label(493,y+26,Wifi.LABEL[p.mode],16,w.WARN if p.mode=="open" else w.ON)
		w.label(688,y+26,Wifi.vlan_name(p.vid),17,w.accent)
		w.button(796,y+2,91,"Edytuj","w:edit"+str(i))
		if rows.size()>1: w.button(897,y+2,101,"Potwierdź" if removing==i else "Usuń","w:remove"+str(i))
	if rows.size()<7:
		w.label(44,531,("Kanał, szerokość i moc ustawisz w zakładce Radio." if home else "Ten model korzysta z VLAN-u portu access.") if maximum==1 else "Port switcha do AP   •   trunk z dozwolonymi VLAN-ami sieci Wi-Fi i natywnym VLAN-em zarządzania.",16,w.DIM)

func action(w: RefCounted,key: String) -> void:
	var rows := Wifi.profiles(w.unit)
	if not key.begins_with("remove"): removing = -1
	if key in ["prev","next"]: client_page = maxi(0,client_page+(1 if key=="next" else -1))
	elif key.begins_with("band"):
		var selected := key.trim_prefix("band")
		if selected in Bands.supported(w.unit): band = selected
	elif key in ["toggle","auto"] or key.begins_with("channel") or key.begins_with("power") or key.begins_with("width"):
		var cfg := Bands.settings(w.unit,band)
		var enabled: bool = not cfg.enabled if key=="toggle" else cfg.enabled
		var channel: int = key.to_int() if key.begins_with("channel") else cfg.channel
		var power: int = key.to_int() if key.begins_with("power") else cfg.power
		var width: int = key.to_int() if key.begins_with("width") else cfg.width
		var automatic: bool = key=="auto" or (cfg.auto and not key.begins_with("channel"))
		w.note = Bands.configure(w.unit,band,enabled,channel,power,width,automatic)
		if not w.note: w.changed("Zapisano ustawienia pasma "+Bands.label(band))
	elif key=="add" and rows.size()<Wifi.limit(w.unit):
		index = rows.size()
		draft = {"ssid":"","vid":1,"password":"","mode":"wpa2"}
	elif key.begins_with("edit"):
		index = key.to_int()
		if index>=rows.size(): return
		draft = rows[index].duplicate()
		draft.password = ""
	elif key.begins_with("remove"):
		var i := key.to_int()
		if removing!=i:
			removing = i
			return
		removing = -1
		w.note = Wifi.remove(w.unit,i)
		if not w.note: w.changed("Usunięto sieć Wi-Fi")
	elif key=="cancel": draft = {}
	elif key=="save":
		w.note = Wifi.save(w.unit,index,draft.ssid,draft.vid,draft.mode,draft.password)
		if not w.note:
			w.changed("Zapisano sieć Wi-Fi • "+draft.ssid)
			draft = {}
	elif key.begins_with("mode"): draft.mode = key.trim_prefix("mode")
	elif key in FIELDS:
		field = key
		w.buffer = draft.ssid if key=="name" else (str(draft.vid) if key=="vid" else "")
		w.edit = "wifi"

func dialog(w: RefCounted) -> void:
	w.label(229,247,FIELDS[field][0],22)
	w.view.draw_rect(Rect2(229,270,580,46),w.INK)
	var text: String = "•".repeat(w.buffer.length()) if field=="password" else w.buffer
	w.label(244,301,text.right(40)+"│",19,w.accent,550)
	w.label(229,353,FIELDS[field][1],15,w.DIM,593)
	w.label(229,386,"Enter   zatwierdź     •     Esc   anuluj     •     Delete   wyczyść",15,w.DIM)

func submit(w: RefCounted) -> void:
	match field:
		"vid": draft.vid = w.buffer.to_int() if w.buffer.is_valid_int() and w.buffer.length()<=4 else 0
		"name": draft.ssid = w.buffer.strip_edges()
		"password": draft.password = w.buffer
	w.buffer = ""
	w.edit = ""

func draw_bands(w: RefCounted) -> void:
	var ap: Node = w.unit
	var cfg := Bands.settings(ap,band)
	var x := 30
	for b in Bands.supported(ap):
		var state := "WŁ." if Bands.settings(ap,b).enabled else "WYŁ."
		w.button(x,145,176,Bands.label(b)+"    "+state,"w:band"+b,b==band)
		x += 186
	w.button(810,145,200,"Wyłącz pasmo" if cfg.enabled else "Włącz pasmo","w:toggle")
	w.view.draw_rect(Rect2(30,198,980,240),w.CARD)
	w.label(52,234,"Kanał   %d" % cfg.channel,21,w.accent)
	w.button(235,209,127,"Auto","w:auto",cfg.auto)
	var interference := Bands.contention(ap,band,cfg.channel)
	var loss := roundi(100.0*interference/(1.0+interference))
	w.label(422,233,"Szacowany spadek prędkości przy AP",17,w.DIM)
	w.label(903,235,"%d%%" % loss,22,w.WARN if loss else w.ON)
	var channels := Bands.channels(band,cfg.width)
	for i in channels.size():
		var channel: int = channels[i]
		var left := 52+(i%12)*78
		var top := 253+floori(i/12.0)*51
		w.button(left,top,70,str(channel),"w:channel"+str(channel),channel==cfg.channel)
		var busy := Bands.contention(ap,band,channel)
		w.view.draw_rect(Rect2(left,top+38,70,4),w.INK)
		w.view.draw_rect(Rect2(left,top+38,70*busy/(1.0+busy),4),w.WARN)
	w.label(52,391,"Szerokość kanału",18,w.WHITE)
	var left := 265
	for width in Bands.widths(ap,band):
		w.button(left,367,131,"%d MHz" % width,"w:width"+str(width),cfg.width==width)
		left += 145
	var hint := "Auto wybiera najmniej zakłócony kanał. Kliknij numer kanału, aby ustawić go ręcznie."
	if not w.cfg("radio"): hint = "Radio wyłączone. Włącz je w zakładce Sieć Wi-Fi, aby rozpocząć nadawanie."
	elif band=="6" and not Bands.broadcasts(ap,band): hint = "W paśmie 6 GHz wymagane są sieć WPA3 oraz karta Wi-Fi 6E lub 7."
	elif cfg.auto: hint = "Auto sprawdza zakłócenia co 5 sekund. Kliknij numer kanału, aby wrócić do ustawień ręcznych."
	w.label(52,426,hint,15,w.DIM,942)
	w.label(33,482,"Moc nadajnika    %d dBm" % cfg.power,20,w.accent)
	w.label(493,481,"Niższa moc ogranicza zasięg i zakłócenia u sąsiadów.",16,w.DIM)
	for i in 20:
		w.button(30+i*49,502,44,str(i+1),"w:power"+str(i+1),cfg.power==i+1)

func draw_clients(w: RefCounted) -> void:
	var rows := preload("res://scripts/wifi_clients.gd").list(w.unit)
	var pages := maxi(1,ceili(rows.size()/6.0))
	client_page = clampi(client_page,0,pages-1)
	w.label(32,165,"Klienci Wi-Fi    %d" % rows.size(),22,w.accent)
	if pages>1:
		w.button(654,139,112,"Wstecz","w:prev")
		w.label(795,162,"%d / %d" % [client_page+1,pages],16)
		w.button(882,139,127,"Dalej","w:next")
	if not rows:
		w.label(33,233,"Brak podłączonych urządzeń." if w.cfg("radio") else "Radio Wi-Fi jest wyłączone.",18,w.DIM)
		return
	var headers := ["Urządzenie / SSID","IPv4 / MAC","Pasmo","Sygnał","Łącze","Transfer"]
	var columns := [44,280,522,635,754,884]
	for i in headers.size(): w.label(columns[i],203,headers[i],16,w.DIM)
	for i in mini(6,rows.size()-client_page*6):
		var r: Dictionary = rows[client_page*6+i]
		var y := 213+i*58
		w.view.draw_rect(Rect2(30,y,980,54),w.CARD)
		w.label(44,y+22,r.name,17,w.WHITE,222)
		w.label(44,y+44,r.ssid,15,w.DIM,222)
		w.label(280,y+22,r.ip,17,w.WHITE,229)
		w.label(280,y+44,r.mac,15,w.DIM,229)
		w.label(522,y+33,r.band,16)
		w.label(635,y+33,"%d dBm" % r.dbm,16,w.ON if r.dbm>=-65 else w.WARN)
		w.label(754,y+33,"%d Mb/s" % r.speed,16)
		w.label(884,y+33,("%.2f Mb/s" % r.traffic).replace(".",","),16,w.accent if r.traffic else w.DIM)
