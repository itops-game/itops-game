extends RefCounted
## The web editor and serial CLI validate changes through the same firmware model.
const VL := preload("res://scripts/vlan.gd")
const Routes := preload("res://scripts/static_routes.gd")
const Rules := preload("res://scripts/vlan_rules.gd")
const FIELDS := {
	"ospf_routerid":["Router ID","Unikalny identyfikator w formacie IPv4, np. 1.1.1.1."],
	"ospf_area":["Obszar OSPF","Jeden obszar dla wszystkich interfejsów, np. 0 lub 0.0.0.0."],
	"ospf_cost":["Koszt interfejsu OSPF","Wpisz 1–65535 lub 0, aby obliczać koszt z prędkości łącza."],
	"route":["Sieć docelowa i następna brama","Np. 10.20.0.0/24 172.16.0.2   •   Domyślna 0.0.0.0/0 172.16.0.1"],
	"src":["Źródłowy VLAN","Podaj ID sieci, z której rozpoczyna się połączenie."],
	"dst":["Docelowy VLAN","Podaj ID innej sieci na tym urządzeniu."],
	"target":["Adres docelowy","Wpisz IPv4 serwera lub * dla całego docelowego VLAN-u."],
	"ports_edit":["Porty docelowe","Podaj *, numer portu, listę lub zakres, np. 80,443,8000-8090."],
	"add":["Nowy VLAN","Podaj ID 1–4094, opcjonalnie nazwę, np. 20 Biuro."],
	"name":["Nazwa VLAN","Wpisz do 24 znaków."],
	"gateway":["Brama IPv4 i maska","10.20.0.1/26 lub 10.20.0.1 255.255.255.192. Puste pole usuwa adres."],
	"pool":["Pula DHCP i DNS","Pierwszy i ostatni adres oraz opcjonalny DNS, np. 50 150 1.1.1.1"],
	"access":["VLAN portu access","Podaj ID istniejącego VLAN-u."],
	"native":["Natywny VLAN trunku","Ten VLAN przenosi ramki bez znacznika 802.1Q."],
	"allowed":["Dozwolone VLAN-y","Podaj all lub listę, np. 1,10,20-22. Pamiętaj o VLAN 1 dla zarządzania."]
}
var ospf := preload("res://scripts/ospf_panel.gd").new()
var editing_route := ""
var section := 0
var page := 0
var selected := 1
var index := 0
var field := ""
var error := ""
var confirm := false
var draft := {}
var removing := -1

func draw(w: RefCounted) -> void:
	var unit: Node = w.unit
	var l3 := VL.l3(unit)
	var table := VL.networks(unit)
	if not table.has(selected): selected = 1
	var ids := table.keys()
	ids.sort()
	w.button(30,139,85,"Sieci","v:net",section==0)
	w.button(122,139,126,"Porty 802.1Q","v:ports",section==1)
	if l3:
		w.button(255,139,112,"Dzierżawy","v:leases",section==2)
		w.button(374,139,130,"Reguły ruchu","v:rules",section==3)
		w.button(511,139,119,"Trasy IPv4","v:routes",section==4)
		w.button(637,139,116,"OSPF","v:ospf",section==5)
		var enabled: bool = w.cfg("ip_routing",false)
		w.button(760,139,250,"Routing między VLAN  "+("WŁ." if enabled else "WYŁ."),"v:routing",enabled)
	else:
		w.label(476,163,"VLAN 1 obsługuje zarządzanie przez HTTPS.",16,w.DIM)
	if section==5 and l3:
		ospf.draw(w,self)
		return
	if section==4 and l3:
		draw_routes(w)
		return
	if section==3 and l3:
		draw_rules(w)
		return
	if section==1:
		draw_ports(w)
		return
	if section==2:
		var list := []
		for n in ids:
			for entry in unit.get_meta("vlan_leases",{}).get(n,{}).values():
				list.append([str(n),entry.name,entry.ip,table[n].gateway])
		for j in 4: w.label([47,188,501,775][j],211,["VLAN","Komputer","Adres IPv4","Brama"][j],16,w.DIM)
		if not list: w.label(46,275,"Brak przydzielonych adresów DHCP.",19)
		paging(w,list.size(),6)
		for i in 6:
			if page*6+i>=list.size(): break
			var y := 223+i*48
			w.view.draw_rect(Rect2(30,y,980,42),w.CARD)
			for j in 4: w.label([47,188,501,775][j],y+28,list[page*6+i][j],17,w.accent if j==2 else w.WHITE,221)
		return
	var current: Dictionary = table[selected]
	page = ids.find(selected)/7
	w.button(30,193,288,"+   Utwórz VLAN","v:add")
	for i in 7:
		if i+page*7>=ids.size(): break
		var n: int = ids[page*7+i]
		w.button(30,237+i*41,288,"%d    /    %s" % [n,table[n].name],"v:pick"+str(n),n==selected)
	if ids.size()>7:
		w.button(30,526,140,"←","v:prev")
		w.button(178,526,140,"→","v:next")
	w.view.draw_rect(Rect2(335,193,675,365),w.CARD)
	w.label(356,235,"VLAN %d    /    %s" % [selected,current.name],21,w.accent,440)
	w.button(832,209,158,"Zmień nazwę","v:name")
	if l3:
		w.label(357,282,"Interfejs VLAN (SVI)   /   IPv4 i prefiks" if w.kind=="switch" else "Brama IPv4 / prefiks",16,w.DIM)
		w.label(357,310,VL.cidr(current) if current.gateway else "Brak adresu",19)
		if current.gateway: w.label(589,310,VL.Subnet.format_ip(VL.Subnet.mask(current.get("prefix",24))),17,w.DIM)
		w.button(832,270,158,"Ustaw bramę","v:gateway")
		w.label(357,359,"Pula DHCP",16,w.DIM)
		w.label(357,388,VL.pool_text(current),19,w.WHITE,463)
		w.button(832,349,158,"Edytuj pulę" if current.pool else "Dodaj pulę","v:pool")
		if current.pool:
			w.label(357,430,"DNS    "+current.pool.dns,17,w.DIM)
			w.button(832,405,158,"Wyłącz DHCP","v:off")
	if not l3 or w.kind=="switch":
		var access := []
		var trunk := []
		for i in w.ports.size():
			var p := VL.port(unit,w.ports[i].interface_name)
			if p.mode=="access" and p.access==selected: access.append(i+1)
			elif p.mode=="trunk" and VL.permits(p,selected): trunk.append(i+1)
		if l3:
			w.label(357,478,"Porty access    %d        /        Trunk    %d" % [access.size(),trunk.size()],16,w.DIM)
			w.button(832,452,158,"Przypisz porty","v:ports")
		else:
			draw_members(w,access,trunk)
	if selected!=1: w.button(832,500,158,"Potwierdź" if confirm else "Usuń VLAN","v:delete")
	else: w.label(356,538,"VLAN domyślny   •   zarządzanie",15,w.DIM)

func draw_members(w: RefCounted,access: Array,trunk: Array) -> void:
	w.label(356,290,"Access    /    %d" % access.size(),17,w.DIM)
	w.label(356,321,", ".join(access) if access else "—",17,w.WHITE,622)
	w.label(356,381,"Trunk    /    %d" % trunk.size(),17,w.DIM)
	w.label(356,413,", ".join(trunk) if trunk else "—",17,w.WHITE,622)
	w.button(356,464,187,"Przypisz porty","v:ports")

func paging(w: RefCounted,count: int,limit: int) -> void:
	var total := maxi(1,ceili(float(count)/limit))
	page = posmod(page,total)
	if total<2: return
	w.button(30,525,147,"← Wstecz","v:prev")
	w.button(869,525,141,"Dalej →","v:next")
	w.label(470,548,"%d / %d" % [page+1,total],17,w.DIM)

func draw_ports(w: RefCounted) -> void:
	paging(w,w.ports.size(),6)
	for i in 4: w.label([45,198,392,636][i],210,["Port","Tryb","Access / native","Dozwolone VLAN-y"][i],16,w.DIM)
	for row in 6:
		var i := page*6+row
		if i>=w.ports.size(): break
		var p := VL.port(w.unit,w.ports[i].interface_name)
		var trunk: bool = p.mode=="trunk"
		var y := 222+row*49
		w.view.draw_rect(Rect2(30,y,980,45),w.CARD)
		w.label(45,y+29,w.ports[i].label,17)
		w.button(198,y+5,158,p.mode.to_upper(),"v:mode"+str(i),trunk)
		w.button(392,y+5,202,"VLAN "+str(p.native if trunk else p.access),"v:id"+str(i))
		if trunk: w.button(636,y+5,357,p.allowed,"v:list"+str(i))
		else: w.label(644,y+29,"Bez znacznika",16,w.DIM)

func action(w: RefCounted,key: String) -> void:
	if key in ["leases","rules","routes","ospf","routing","gateway","pool","off"] and not VL.l3(w.unit):
		w.note = VL.L2_ONLY
		return
	var table := VL.networks(w.unit)
	if not table.has(selected): selected = 1
	if key!="delete": confirm = false
	error = ""
	if not key.begins_with("remove"): removing = -1
	if key in ["net","ports","leases","rules","routes","ospf"]:
		draft = {}
		section = ["net","ports","leases","rules","routes","ospf"].find(key)
		page = 0
	elif key in ["prev","next"]:
		page += 1 if key=="next" else -1
		if not section:
			var ids := table.keys()
			ids.sort()
			selected = ids[posmod(page,ceili(ids.size()/7.0))*7]
	elif section==5 and key!="routing": ospf.action(w,self,key)
	elif section==4 and key!="routing": route_action(w,key)
	elif section==3 and key!="routing": rule_action(w,key)
	elif key.begins_with("pick"): selected = key.to_int()
	elif key=="routing": w.apply("ip_routing",not w.cfg("ip_routing",false),"Zmieniono routing między VLAN-ami")
	elif key=="delete" and not confirm:
		confirm = true
		w.note = "Potwierdź usunięcie sieci i puli DHCP."
	elif key in ["delete","off"]:
		w.note = VL.save(w.unit,selected,"delete" if key=="delete" else "pool","off")
		confirm = false
		if not w.note: w.changed("Zaktualizowano VLAN "+str(selected))
	elif key.begins_with("mode"):
		var dev: String = w.ports[key.to_int()].interface_name
		var mode := "trunk" if VL.port(w.unit,dev).mode=="access" else "access"
		w.note = VL.save_port(w.unit,dev,"mode",mode)
		if not w.note: w.changed("Tryb portu • "+mode)
	else:
		field = key
		var s: Dictionary = table[selected]
		w.buffer = ""
		if key=="gateway": w.buffer = VL.cidr(s)
		elif key=="name": w.buffer = s.name
		elif key=="pool" and s.pool: w.buffer = "%s %s %s" % [s.pool.first,s.pool.last,s.pool.dns]
		elif key.begins_with("id") or key.begins_with("list"):
			index = key.to_int()
			var p := VL.port(w.unit,w.ports[index].interface_name)
			field = "allowed" if key.begins_with("list") else ("native" if p.mode=="trunk" else "access")
			w.buffer = str(p[field])
		w.edit = "vlan"

func submit(w: RefCounted) -> void:
	var text: String = w.buffer.strip_edges()
	var detail := "VLAN "+str(selected)
	if field in ["src","dst","target","ports_edit"]:
		draft["ports" if field=="ports_edit" else field] = text
		w.edit = ""
		return
	if field.begins_with("ospf_"):
		var key := "id" if field=="ospf_routerid" else field.trim_prefix("ospf_")
		error = ospf.O.configure(w.unit,key,text,index)
		if not error:
			w.edit = ""
			w.changed("Zmieniono ustawienia OSPF.")
		return
	if field=="route":
		error = Routes.save(w.unit,text,editing_route)
		if not error:
			w.edit = ""
			w.changed("Zapisano trasę IPv4 • "+text)
		return
	if field=="add":
		var parts := text.split(" ",false,1)
		var n := VL.vid(parts[0]) if parts else 0
		error = VL.save(w.unit,n,field,parts[1] if parts.size()>1 else "")
		if not error:
			selected = n
			detail = "Utworzono VLAN "+str(n)
	elif field in ["native","access","allowed"]:
		error = VL.save_port(w.unit,w.ports[index].interface_name,field,text)
		detail = w.ports[index].label+" • "+field+" "+text
	else: error = VL.save(w.unit,selected,field,text)
	if not error:
		w.edit = ""
		w.changed(detail)

func dialog(w: RefCounted) -> void:
	w.label(229,247,FIELDS[field][0],22)
	w.view.draw_rect(Rect2(229,270,580,46),w.INK)
	w.label(244,301,w.buffer.right(45)+"│",19,w.accent,550)
	w.label(229,353,error if error else FIELDS[field][1],15,w.WARN if error else w.DIM,593)
	w.label(229,386,"Enter   zapisz     •     Esc   anuluj     •     Delete   wyczyść",15,w.DIM)

func draw_rules(w: RefCounted) -> void:
	if draft:
		w.view.draw_rect(Rect2(30,194,980,365),w.CARD)
		w.label(52,233,"Nowa reguła" if index<0 else "Reguła "+str(index+1),22,w.accent)
		for j in 2:
			w.button(661+j*166,210,157,["Zezwól","Blokuj"][j],["v:allow","v:deny"][j],draft.allow==(j==0))
		for j in 3:
			var x := 52+230*j
			w.label(x,285,["Z VLAN-u","Do VLAN-u","Adres docelowy"][j],16,w.DIM)
			var key: String = ["src","dst","target"][j]
			var value := str(draft[key])
			if j<2: value += "   "+VL.networks(w.unit).get(int(value),{}).get("name","")
			w.button(x,300,211 if j<2 else 474,value,"v:"+key)
		w.label(52,375,"Protokół",16,w.DIM)
		for j in 4:
			var proto: String = ["TCP","UDP","ICMP","ANY"][j]
			w.button(52+110*j,389,102,proto,"v:"+proto,draft.proto==proto)
		w.label(512,375,"Porty docelowe",16,w.DIM)
		if draft.proto in ["TCP","UDP"]: w.button(512,389,474,draft.ports,"v:ports_edit")
		else: w.label(512,414,"Nie dotyczy",17)
		w.label(52,469,"* oznacza wszystkie adresy lub porty. Możesz łączyć porty i zakresy, np. 80,443,8000-8090.",16,w.DIM)
		w.button(653,502,157,"Anuluj","v:cancel")
		w.button(819,502,167,"Zapisz","v:save",true)
		return
	var rules := Rules.entries(w.unit)
	w.button(30,193,192,"+   Dodaj regułę","v:new")
	w.label(249,217,"Decyduje pierwsza pasująca reguła.",16,w.DIM)
	w.button(700,193,310,"Bez dopasowania   /   "+("Zezwól" if Rules.fallback(w.unit) else "Blokuj"),"v:default")
	for j in 6:
		w.label([41,86,203,350,527,607][j],263,["Nr","Akcja","VLAN   z → do","Cel IPv4","Protokół","Porty"][j],15,w.DIM)
	paging(w,rules.size(),5)
	if not rules: w.label(43,320,"Brak reguł. Dla całego ruchu między VLAN-ami obowiązuje akcja domyślna.",18)
	for row in 5:
		var i := page*5+row
		if i>=rules.size(): break
		var r: Dictionary = rules[i]
		var y := 275+row*49
		w.view.draw_rect(Rect2(30,y,980,44),w.CARD)
		w.label(41,y+28,str(i+1),16,w.DIM,42)
		w.label(86,y+28,"Zezwól" if r.allow else "Blokuj",17,w.accent if r.allow else w.WARN)
		w.label(203,y+28,"%d   →   %d" % [r.src,r.dst],17)
		w.label(350,y+28,r.target if r.target!="*" else "Cała sieć",16)
		w.label(527,y+28,r.proto,16)
		w.label(607,y+28,r.ports,16,w.WHITE,145)
		if i>0: w.button(757,y+4,35,"↑","v:up"+str(i))
		if i+1<rules.size(): w.button(796,y+4,35,"↓","v:down"+str(i))
		w.button(838,y+4,67,"Edytuj","v:edit"+str(i))
		w.button(911,y+4,92,"Potwierdź" if removing==i else "Usuń","v:remove"+str(i))

func rule_action(w: RefCounted,key: String) -> void:
	var rules := Rules.entries(w.unit)
	var i := key.to_int()
	if key=="default":
		w.apply("vlan_default",not Rules.fallback(w.unit),"Zmieniono akcję domyślną dla ruchu między VLAN-ami.")
	elif key=="new":
		var ids := VL.networks(w.unit).keys()
		ids.sort()
		if ids.size()<2:
			w.note = "Najpierw utwórz drugą sieć VLAN."
			return
		index = -1
		draft = {"src":ids[1],"dst":selected if selected!=ids[1] else ids[-1 if ids.size()>2 else 0],"allow":true,"target":"*","proto":"TCP","ports":"*"}
	elif key.begins_with("edit") and i<rules.size():
		index = i
		draft = rules[i].duplicate()
	elif key=="cancel": draft = {}
	elif key in ["allow","deny"]: draft.allow = key=="allow"
	elif key in ["TCP","UDP","ICMP","ANY"]:
		draft.proto = key
		if key in ["ICMP","ANY"]: draft.ports = "*"
	elif key in ["src","dst","target","ports_edit"]:
		field = key
		w.buffer = str(draft["ports" if key=="ports_edit" else key])
		w.edit = "vlan"
	elif key=="save":
		w.note = Rules.save(w.unit,Rules.describe(draft),index)
		if not w.note:
			page = (rules.size() if index<0 else index)/5
			draft = {}
			w.changed("Zapisano regułę ruchu między VLAN-ami.")
	elif key.begins_with("remove"):
		if removing!=i:
			removing = i
			return
		removing = -1
		w.note = Rules.change(w.unit,["delete",str(i+1)])
		if not w.note: w.changed("Usunięto regułę "+str(i+1))
	elif key.begins_with("up") or key.begins_with("down"):
		var dest := i+(-1 if key.begins_with("up") else 1)
		w.note = Rules.change(w.unit,["move",str(i+1),str(dest+1)])
		if not w.note:
			page = dest/5
			w.changed("Zmieniono kolejność reguł.")

func draw_routes(w: RefCounted) -> void:
	var table := Routes.entries(w.unit)
	w.button(30,194,182,"+   Dodaj trasę","v:new")
	w.button(222,194,198,"Trasa domyślna","v:default")
	w.label(443,218,"Najdłuższy pasujący prefiks ma pierwszeństwo.",16,w.DIM)
	for j in 4:
		w.label([45,281,510,627][j],266,["Sieć docelowa","Następna brama","Interfejs","Stan bramy"][j],16,w.DIM)
	if not table:
		w.label(44,323,"Brak tras statycznych. Dodaj trasę domyślną do routera lub trasę do wybranej podsieci.",17)
		w.label(44,367,"Najpierw ustaw adresy obu urządzeń w tej samej podsieci tranzytowej.",16,w.DIM)
		w.label(44,398,"Na routerze dodaj trasy powrotne do podsieci klientów.",16,w.DIM)
	paging(w,table.size(),5)
	for row in 5:
		var i := page*5+row
		if i>=table.size(): break
		var dest: String = table.keys()[i]
		var via: String = table[dest]
		var vid := Routes.connected(w.unit,via)
		var up := not Routes.neighbor(w.unit,via).is_empty()
		var y := 275+row*49
		w.view.draw_rect(Rect2(30,y,980,44),w.CARD)
		w.label(45,y+28,dest+("   domyślna" if dest==Routes.DEFAULT else ""),16,w.accent)
		w.label(281,y+28,via,17)
		w.label(510,y+28,"VLAN "+str(vid) if vid else "—",16)
		w.label(627,y+28,"Dostępna" if up else "Niedostępna",16,w.ON if up else w.WARN)
		w.button(804,y+4,88,"Edytuj","v:edit"+str(i))
		w.button(900,y+4,103,"Potwierdź" if removing==i else "Usuń","v:remove"+str(i))

func route_action(w: RefCounted,key: String) -> void:
	var table := Routes.entries(w.unit)
	var i := key.to_int()
	if key.begins_with("remove") and i<table.size():
		if removing!=i:
			removing = i
			return
		removing = -1
		var dest: String = table.keys()[i]
		w.note = Routes.save(w.unit,dest,"",true)
		if not w.note:
			page = mini(page,maxi(0,table.size()-2)/5)
			w.changed("Usunięto trasę "+dest)
		return
	if key=="default": editing_route = Routes.DEFAULT
	elif key=="new": editing_route = ""
	elif key.begins_with("edit") and i<table.size(): editing_route = table.keys()[i]
	else: return
	w.buffer = editing_route+" "+table.get(editing_route,"") if editing_route else ""
	if not table.has(editing_route): editing_route = ""
	field = "route"
	w.edit = "vlan"
