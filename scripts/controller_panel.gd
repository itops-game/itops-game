extends RefCounted
const Controller := preload("res://scripts/wifi_controller.gd")
const Config := Controller.Config
const Clients := preload("res://scripts/wifi_clients.gd")
var target := ""
var page := 0
var pending := ""

func draw(w: RefCounted) -> void:
	var ap: Node = w.unit
	if Config.wifi_managed(ap):
		var online := Controller.discover(ap).has(w.cfg("wifi_owner",""))
		w.label(35,181,"AP zarządzany przez kontroler",24,w.accent)
		w.label(35,240,"Kontroler    "+w.cfg("controller_ip","")+"      •      "+("Połączono" if online else "Brak łączności"),20,w.ON if online else w.WARN)
		w.label(35,294,"Sieci, VLAN-y, pasma, limity i reguły MAC zmienisz na kontrolerze.",17)
		w.label(35,336,"Gdy kontroler jest niedostępny, AP korzysta z ostatnich ustawień.",17,w.DIM)
		w.button(35,396,285,"Potwierdź odłączenie" if pending=="leave" else "Odłącz od kontrolera","c:leave")
		return
	if not Controller.capable(ap):
		w.label(35,182,"Tryb zarządzanego punktu dostępowego",23,w.accent)
		w.label(35,239,"Dołącz ten AP z zakładki Kontroler na urządzeniu Lunera Arc lub Straton AX7.",17)
		w.label(35,281,"Oba urządzenia muszą znajdować się w tej samej podsieci i sieci VLAN zarządzania.",16,w.DIM)
		return
	var online := Controller.discover(ap)
	var group := Controller.members(ap)
	var ids := group.keys()
	for id in online:
		if id not in group: ids.append(id)
	var count := Controller.connected(ap).size()
	w.label(32,168,"Kontroler Wi-Fi",23,w.accent)
	w.label(248,166,"Online   %d / %d" % [count,1+group.size()],17,w.ON)
	w.button(504,140,151,"Sieci Wi-Fi","tab2")
	w.button(666,140,158,"Pasma","tab5")
	w.button(835,140,175,"Klienci i limity","tab6")
	w.label(34,203,"Ten AP   •   "+Config.hostname(ap)+"   •   "+Config.ip(ap)+"   •   Wspólna konfiguracja grupy",16,w.DIM)
	var titles := ["Punkt dostępowy","Adres IP","Stan","Klienci"]
	for i in titles.size(): w.label([44,328,522,729][i],246,titles[i],16,w.DIM)
	var pages := maxi(1,ceili(ids.size()/4.0))
	page = clampi(page,0,pages-1)
	if not ids:
		w.label(45,305,"Nie wykryto innych AP. Sprawdź zasilanie PoE, podsieć i VLAN zarządzania.",17,w.DIM)
	for i in mini(4,ids.size()-page*4):
		var id: String = ids[page*4+i]
		var peer: Node = online.get(id)
		var known := group.has(id)
		var paired: bool = known and peer!=null and Config.value(peer,"wifi_owner","")==Controller.identity(ap)
		var busy: bool = peer!=null and not paired and (Config.wifi_managed(peer) or not Controller.members(peer).is_empty())
		var name: String = Config.hostname(peer) if peer else group[id].name
		var ip: String = Config.ip(peer) if peer else group[id].ip
		var model: String = Config.model(peer) if peer else Config.Hardware.ACCESS_POINTS[group[id].model].model
		var y := 257+i*60
		w.view.draw_rect(Rect2(30,y,980,56),w.CARD)
		w.label(44,y+22,name,17,w.WHITE,272)
		w.label(44,y+44,model,15,w.DIM,272)
		w.label(328,y+34,ip,16)
		var state := "Zsynchronizowany" if paired else ("Offline" if not peer else ("W innej grupie" if busy else "Dostępny"))
		w.label(522,y+34,state,16,w.ON if paired else (w.WARN if known or busy else w.DIM))
		w.label(746,y+34,str(Clients.list(peer).size()) if paired else "–",16)
		if known:
			w.button(818,y+10,176,"Potwierdź" if pending==id else "Odłącz","c:forget/"+id)
		elif not busy: w.button(818,y+10,176,"Dołącz AP","c:add/"+id)
	w.label(34,534,"Zmiany na tym AP trafiają do całej grupy. AP offline pobierze je po powrocie.",16,w.DIM,740)
	if pages>1:
		w.button(784,510,96,"Wstecz","c:prev")
		w.button(896,510,110,"Dalej","c:next")

func action(w: RefCounted,key: String) -> void:
	if key=="prev" or key=="next":
		page += 1 if key=="next" else -1
		return
	if key.begins_with("add/"):
		target = key.trim_prefix("add/")
		var peer: Node = Controller.discover(w.unit).get(target)
		if not peer: return
		w.note = Controller.compatible(w.unit,peer)
		if w.note: return
		w.buffer = ""
		w.edit = "controller"
		return
	var id := key.trim_prefix("forget/")
	if pending!=id:
		pending = id
		w.note = "Potwierdź odłączenie. AP zachowa ostatnią konfigurację."
		return
	pending = ""
	if key=="leave": Controller.leave(w.unit)
	else: Controller.forget(w.unit,id)
	w.changed("Odłączono AP od kontrolera")

func dialog(w: RefCounted) -> void:
	var peer: Node = Controller.discover(w.unit).get(target)
	w.label(229,247,"Dołącz AP   •   "+(Config.ip(peer) if peer else "Offline"),21)
	w.view.draw_rect(Rect2(229,270,580,46),w.INK)
	w.label(244,301,"•".repeat(w.buffer.length())+"│",19,w.accent,550)
	w.label(229,345,"Hasło admin dołączanego AP w grze. Enter zastąpi jego ustawienia",16,w.DIM)
	w.label(229,370,"Wi-Fi, VLAN-y sieci, limity i blokady. Esc anuluje operację.",16,w.WARN)

func submit(w: RefCounted) -> void:
	w.note = Controller.adopt(w.unit,target,w.buffer)
	w.buffer = ""
	w.edit = ""
	if not w.note: w.changed("Dołączono AP • "+Controller.members(w.unit)[target].name)
	target = ""
