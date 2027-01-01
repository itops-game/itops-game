extends RefCounted
## The web editor and serial CLI validate changes through the same firmware model.
const VL := preload("res://scripts/vlan.gd")
const FIELDS := {
	"add":["Nowy VLAN","Podaj ID 1–4094, opcjonalnie nazwę, np. 20 Biuro."],
	"name":["Nazwa VLAN","Wpisz do 24 znaków."],
	"gateway":["Adres bramy /24","Np. 10.20.0.1/24. Puste pole usuwa adres."],
	"pool":["Pula DHCP i DNS","Pierwszy i ostatni adres oraz opcjonalny DNS, np. 50 150 1.1.1.1"],
	"access":["VLAN portu access","Podaj ID istniejącego VLAN-u."],
	"native":["Natywny VLAN trunku","Ten VLAN przenosi ramki bez znacznika 802.1Q."],
	"allowed":["Dozwolone VLAN-y","Podaj all lub listę, np. 1,10,20-22. Pamiętaj o VLAN 1 dla zarządzania."]
}
var section := 0
var page := 0
var selected := 1
var index := 0
var field := ""
var error := ""
var confirm := false

func draw(w: RefCounted) -> void:
	var unit: Node = w.unit
	var l3 := VL.l3(unit)
	var table := VL.networks(unit)
	if not table.has(selected): selected = 1
	var ids := table.keys()
	ids.sort()
	w.button(30,139,145,"Sieci","v:net",section==0)
	w.button(182,139,148,"Porty 802.1Q","v:ports",section==1)
	if l3:
		w.button(337,139,154,"Dzierżawy","v:leases",section==2)
		var enabled: bool = w.cfg("ip_routing",false)
		w.button(760,139,250,"Routing między VLAN  "+("WŁ." if enabled else "WYŁ."),"v:routing",enabled)
	else:
		w.label(476,163,"VLAN 1 obsługuje zarządzanie przez HTTPS.",16,w.DIM)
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
		w.label(357,282,"Brama IPv4",16,w.DIM)
		w.label(357,310,current.gateway+"/24" if current.gateway else "Brak adresu",19)
		w.button(832,270,158,"Ustaw bramę","v:gateway")
		w.label(357,359,"Pula DHCP",16,w.DIM)
		w.label(357,388,VL.pool_text(current),19,w.WHITE,463)
		w.button(832,349,158,"Edytuj pulę" if current.pool else "Dodaj pulę","v:pool")
		if current.pool:
			w.label(357,430,"DNS    "+current.pool.dns,17,w.DIM)
			w.button(832,405,158,"Wyłącz DHCP","v:off")
	else:
		var access := []
		var trunk := []
		for i in w.ports.size():
			var p := VL.port(unit,w.ports[i].interface_name)
			if p.mode=="access" and p.access==selected: access.append(i+1)
			elif p.mode=="trunk" and VL.permits(p,selected): trunk.append(i+1)
		w.label(356,290,"Access    /    %d" % access.size(),17,w.DIM)
		w.label(356,321,", ".join(access) if access else "—",17,w.WHITE,622)
		w.label(356,381,"Trunk    /    %d" % trunk.size(),17,w.DIM)
		w.label(356,413,", ".join(trunk) if trunk else "—",17,w.WHITE,622)
		w.button(356,464,187,"Przypisz porty","v:ports")
	if selected!=1: w.button(832,500,158,"Potwierdź" if confirm else "Usuń VLAN","v:delete")
	else: w.label(356,538,"VLAN domyślny   •   zarządzanie",15,w.DIM)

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
	var table := VL.networks(w.unit)
	if not table.has(selected): selected = 1
	if key!="delete": confirm = false
	error = ""
	if key in ["net","ports","leases"]:
		section = ["net","ports","leases"].find(key)
		page = 0
	elif key in ["prev","next"]:
		page += 1 if key=="next" else -1
		if not section:
			var ids := table.keys()
			ids.sort()
			selected = ids[posmod(page,ceili(ids.size()/7.0))*7]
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
		if key in ["name","gateway"]: w.buffer = s[key]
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
