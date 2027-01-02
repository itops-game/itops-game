extends RefCounted
const O := preload("res://scripts/ospf.gd")
const VL := O.VL
var section := 0

func draw(w: RefCounted,panel: RefCounted) -> void:
	var unit: Node = w.unit
	var active := O.enabled(unit)
	var peers := O.neighbors(unit)
	var learned := O.Routes.learned(unit)
	var ids := []
	for n in VL.networks(unit):
		if VL.networks(unit)[n].gateway: ids.append(n)
	ids.sort()
	w.view.draw_rect(Rect2(30,189,980,75),w.CARD)
	w.label(46,214,"OSPFv2",17,w.accent)
	w.label(211,214,"Router ID",15,w.DIM)
	w.label(436,214,"Obszar",15,w.DIM)
	w.label(620,214,"Ogłaszaj trasę domyślną",15,w.DIM)
	w.button(44,220,150,"Włączony" if active else "Wyłączony","v:enable",active)
	w.button(205,220,214,O.rid(unit),"v:routerid")
	w.button(430,220,174,str(O.area(unit)),"v:area")
	var advertise: bool = w.cfg("ospf_default",false)
	w.button(616,220,195,"Włączone" if advertise else "Wyłączone","v:originate",advertise)
	var ready: bool = active and w.cfg("ip_routing",false) and w.cfg("lan")
	var status := "Działa" if ready else ("Włącz routing" if not w.cfg("ip_routing",false) else "Sprawdź LAN")
	if ready and advertise and not O.origin(unit): status = "Brak 0/0"
	w.label(834,212,"Stan procesu",15,w.DIM)
	w.label(834,244,status if active else "Zatrzymany",17,w.ON if ready and status=="Działa" else w.WARN)
	var counts := [ids.size(),peers.size(),learned.size()]
	for i in 3:
		w.button(30+i*205,277,197,["Interfejsy","Sąsiedzi","Trasy OSPF"][i]+"   "+str(counts[i]),"v:view"+str(i),section==i)
	if section==0: w.label(671,300,"Kliknij tryb lub koszt, aby go zmienić.",16,w.DIM)
	if section==2: w.label(682,300,"Niższy koszt ma pierwszeństwo.",16,w.DIM)
	if not counts[section]:
		var message: String = ["Ustaw adres IPv4 w zakładce Sieci, aby dodać interfejs VLAN.",
			"Brak sąsiadów. Sprawdź routing, obszar, maski i tryb interfejsów na obu końcach łącza.",
			"Brak tras OSPF. Sprawdź sąsiadów i ogłaszane podsieci."][section]
		w.label(43,385,message,17,w.DIM)
		return
	var headers: Array = [["VLAN","Adres / prefiks","Stan łącza","Tryb","Koszt"],
		["Router ID","Adres sąsiada","VLAN","Stan","Koszt"],
		["Sieć docelowa","Następna brama","VLAN","Typ","Koszt"]][section]
	var xs := [45,264,506,657,876]
	for j in 5: w.label(xs[j],338,headers[j],16,w.DIM)
	panel.paging(w,counts[section],4)
	for row in 4:
		var i: int = panel.page*4+row
		if i>=counts[section]: break
		var y := 345+row*44
		w.view.draw_rect(Rect2(30,y,980,41),w.CARD)
		if section==0:
			var n: int = ids[i]
			var up: bool = unit.get_meta("vlan_active",{}).has(n)
			w.label(xs[0],y+27,"Vlan%d   %s" % [n,VL.networks(unit)[n].name],16,w.WHITE,206)
			w.label(xs[1],y+27,VL.cidr(VL.networks(unit)[n]),17)
			w.label(xs[2],y+27,"UP" if up else "DOWN",16,w.ON if up else w.WARN)
			var mode := O.mode(unit,n)
			w.button(652,y+3,194,O.LABELS[O.MODES.find(mode)],"v:omode"+str(n),mode=="active")
			var fixed: int = O.options(unit,n).get("cost",0)
			w.button(859,y+3,139,str(fixed) if fixed else ("Auto   "+str(O.cost(unit,n)) if up else "Auto"),"v:cost"+str(n))
		else:
			var dest: String = learned.keys()[i] if section==2 else ""
			var entry: Dictionary = peers[i] if section==1 else learned[dest]
			w.label(xs[0],y+27,entry.rid if section==1 else dest,17,w.accent)
			w.label(xs[1],y+27,entry.via,17)
			w.label(xs[2],y+27,str(entry.vid),17)
			var kind := "O*E1   domyślna" if dest==O.Routes.DEFAULT else "O   wewnętrzna"
			w.label(xs[3],y+27,"FULL" if section==1 else kind,16,w.ON if section==1 else w.DIM)
			w.label(xs[4],y+27,str(entry.cost),17)

func action(w: RefCounted,panel: RefCounted,key: String) -> void:
	var unit: Node = w.unit
	var n := key.to_int()
	if key.begins_with("view"):
		section = n
		panel.page = 0
		return
	if key=="enable":
		w.note = O.configure(unit,"process","0" if O.enabled(unit) else "1")
	elif key=="originate":
		w.note = O.configure(unit,"default","off" if w.cfg("ospf_default",false) else "on")
	elif key.begins_with("omode"):
		var current := O.MODES.find(O.mode(unit,n))
		w.note = O.configure(unit,"mode",O.MODES[(current+1)%3],n)
	elif key in ["area","routerid"] or key.begins_with("cost"):
		panel.index = n
		panel.field = "ospf_"+("cost" if key.begins_with("cost") else key)
		w.buffer = ""
		w.edit = "vlan"
		return
	else: return
	if not w.note: w.changed("Zmieniono ustawienia OSPF.")
