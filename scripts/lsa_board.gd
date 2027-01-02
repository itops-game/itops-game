extends RefCounted
## Close-up of a cable clamp and eight insulation-displacement contacts.
var busy := false
var seated := 0.0
var stripped := 0.0
var punched := 0.0
var placed := 1.0
var movement: Tween

func animate(board: Control,property: String,goal: float,duration: float) -> void:
	busy = true
	var tw := board.create_tween()
	tw.tween_method(func(t): set(property,t); board.queue_redraw(),get(property),goal,duration)
	await tw.finished
	busy = false

func advance(b: Control) -> void:
	if busy: return
	if seated<1.0:
		await animate(b,"seated",1.0,0.5)
	elif stripped<1.0:
		await animate(b,"stripped",1.0,0.45)
		b.stage = 1
	elif b.pins.size()!=8:
		b.warning = "Ułóż osiem żył. Klawisz 0 pozostawia wybrany styk pusty."
	else:
		placed = 1.0
		await animate(b,"punched",8.0,2.4)
		b.secure()
	b.queue_redraw()

func place(b: Control) -> void:
	if movement: movement.kill()
	placed = 0.0
	movement = b.create_tween()
	movement.tween_method(func(t): placed = t; b.queue_redraw(),0.0,1.0,0.23)

func conductor(b: Control,start: Vector2,tip: Vector2,id: int) -> void:
	var color := Color(b.PAIR[id])
	var points := PackedVector2Array()
	for i in 25:
		var t := i/24.0
		var point := start.bezier_interpolate(start+Vector2(0,-48),tip+Vector2(0,59),tip,t)
		points.append(point)
	b.draw_polyline(points,b.WHITE if id%2==0 else color,6,true)
	if id%2==0:
		for i in range(0,24,4):
			b.draw_line(points[i],points[i+1],color,6,true)

func draw(b: Control) -> void:
	for i in 2: b.tile(36+i*144,78,132,["T568A","T568B"][i],b.standard==i)
	var step := 1 if seated<1 else (2 if stripped<1 else (3 if punched==0 else 4))
	b.caption(365,105,"%d / 4    %s" % [step,["Ułożenie kabla","Zdjęcie płaszcza","Układanie żył","Wbijanie i odcinanie żył"][step-1]],18,b.MINT)
	b.draw_rect(Rect2(55,139,830,102),Color("415061"))
	for i in 8:
		var x := 126+i*98
		var ref: int = b.ORDER[b.standard][i]
		b.draw_rect(Rect2(x-39,148,78,86),Color("152436"))
		b.caption(x-30,169,str(i+1)+"   "+b.NAMES[ref],14)
		b.stripe(x,175,ref,16)
		for side in [-1,1]:
			b.draw_rect(Rect2(x+side*10-5,196,10,31),Color("d9b469"))
			b.draw_rect(Rect2(x+side*10-5,196,10,4),Color("fff0b0"))
		if b.pins.size()==i and b.stage==1: b.draw_rect(Rect2(x-39,148,78,86),b.MINT,false,2)
		if i< b.pins.size() and b.pins[i]<0: b.caption(x-6,218,"–",16,b.MUTED)
	var origin := Vector2(470,284+59*(1-seated)+40*stripped)
	if stripped>0:
		for j in 8:
			var id: int = b.DRAW_ORDER[j]
			var pin: int = b.pins.find(id)
			var start := origin+Vector2((j-3.5)*5,6)
			var tip := start+Vector2((j-3.5)*24,-61)*stripped
			if pin>=0:
				var trimmed := punched>pin+0.52
				var target := Vector2(126+98*pin,199 if trimmed else 180)
				tip = tip.lerp(target,placed if pin==b.pins.size()-1 else 1.0)
			conductor(b,start,tip,id)
	var blue := Color("2185c0")
	b.draw_rect(Rect2(origin.x-27,origin.y,54,352-origin.y),blue)
	b.draw_rect(Rect2(origin.x-19,origin.y,8,352-origin.y),Color("50b3e4"))
	if seated>=1:
		b.draw_rect(Rect2(427,332,86,13),Color("b3c4d2"))
		for side in [-1,1]: b.draw_circle(Vector2(470+side*36,338),4,Color("374451"))
	if stripped>0 and stripped<1:
		b.draw_rect(Rect2(443,284-80*stripped,54,40),Color(blue,1-stripped))
	for j in 8:
		var id: int = b.DRAW_ORDER[j]
		var x := 126+98*j
		var available: bool = b.stage==1 and id not in b.pins
		b.draw_rect(Rect2(x-40,356,80,74),Color("30506c") if available else Color("1a3045"))
		if available: b.stripe(x,362,id,36)
		b.caption(x-29,420,str(j+1)+"  "+b.NAMES[id],14,b.WHITE if available else b.MUTED)
	if punched>0 and punched<8:
		var i := floori(punched)
		var t := fmod(punched,1)
		var x := 126+i*98
		var y := 171+sin(t*PI)*48
		if b.pins[i]>=0:
			b.draw_rect(Rect2(x-7,y-50,14,50),Color("c4d2df"))
			b.draw_rect(Rect2(x-14,y-53,28,13),b.MUTED)
			b.draw_rect(Rect2(x-20,y-103,40,50),Color("ef9139"))
			b.draw_rect(Rect2(x-18,y-94,36,29),Color("243448"))
			if t>0.52: b.draw_line(Vector2(x,193),Vector2(x+45,140),Color(b.PAIR[b.pins[i]]),4)
	var hint := "Osadź przewód w uchwycie gniazda lub panelu."
	if seated>=1: hint = "Zdejmij płaszcz. Nie zdejmuj izolacji z pojedynczych żył."
	if b.stage==1: hint = "Wybierz żyłę myszą lub klawiszami 1–8. B/ oznacza żyłę biało-kolorową."
	if b.pins.size()==8: hint = "Porównaj żyły z oznaczeniami styków. Po wbiciu sprawdź tor testerem."
	b.caption(36,465,b.warning if b.warning else hint,17,b.MUTED)
	if b.stage==1:
		b.tile(36,493,177,"Cofnij żyłę")
		b.tile(229,493,203,"0   •   Pomiń styk")
	var label := "Ułóż kabel" if seated<1 else ("Zdejmij płaszcz" if stripped<1 else "Wbij i odetnij • LSA")
	b.tile(580,493,324,"Enter   •   "+label if not busy else "Praca w toku…",true)
