extends RefCounted
## Physical wire numbers are the T568B colour indices. -1 means an open contact.
const STRAIGHT := [0,1,2,3,4,5,6,7]
const CROSS := [2,5,0,3,4,1,6,7]
const PAIRS := [[0,1],[2,5],[3,4],[6,7]]
const FACTORY := [STRAIGHT,STRAIGHT]

static func trace(ends: Array,side := 0) -> Array:
	var result := []
	for i in 8:
		var wire: int = ends[side][i] if i<ends[side].size() else -1
		result.append(ends[1-side].find(wire) if wire>=0 else -1)
	return result

static func twisted(pins: Array,pair: Array) -> bool:
	if pins.size()!=8: return false
	for actual in PAIRS:
		if pins[pair[0]] in actual and pins[pair[1]] in actual and pins[pair[0]]!=pins[pair[1]]: return true
	return false

# Propagate continuity and pair integrity independently. Matching pin numbers alone
# do not catch a split pair introduced by the same mistake on both ends.
static func through(current: Array,ends: Array,side: int) -> Array:
	var wiring := trace(ends,side)
	var result := []
	for pin in current:
		result.append(wiring[pin] if pin>=0 else -1)
	for pair in PAIRS:
		if not twisted(ends[side],pair):
			for i in 8:
				if current[i] in pair: result[i] = -1
	return result

static func limit(mapping: Array) -> int:
	# Modern simulated ports support the common T568A/B crossover via auto MDI-X.
	var expected := CROSS if mapping[0]==2 else STRAIGHT
	for i in [0,1,2,5]:
		if mapping[i]!=expected[i]: return 0
	return 40000 if mapping==expected else 100

static func test(ends: Array,side := 0) -> Dictionary:
	var pins := trace(ends,side)
	var effective := through(STRAIGHT,ends,side)
	var speed := limit(effective)
	var faults := PackedStringArray()
	for i in 8:
		if pins[i]<0: faults.append("Przerwa %d" % (i+1))
		elif pins[i]!=i: faults.append("%d → %d" % [i+1,pins[i]+1])
	for pair in PAIRS:
		if pins[pair[0]]>=0 and pins[pair[1]]>=0 and not twisted(ends[side],pair):
			faults.append("Rozdzielona para %d–%d" % [pair[0]+1,pair[1]+1])
	var note := "Wszystkie pary sprawne"
	if pins==CROSS and speed>100: note = "Kabel krosowany • Auto MDI-X"
	elif faults: note = "   •   ".join(faults)
	return {"pins":pins,"speed":speed,"note":note}
