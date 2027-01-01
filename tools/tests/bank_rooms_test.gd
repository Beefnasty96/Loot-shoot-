extends SceneTree
## Bank variety over many banks: spare rooms become a security office, a coin room,
## safe-deposit viewing booths, a wealth-management office or the mail room, each with its
## pieces; the open office upstairs is cubicles, a trading floor or a call centre; the vault
## keeps gold, cash, art or coin; modern halls get self-service kiosks.
## Run: godot --headless --fixed-fps 60 -s tools/tests/bank_rooms_test.gd

const SCENE := "res://scenes/bank.tscn"
const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const SIGNATURE := {
	security_office = ["security_desk", "cctv_wall"], coin_room = ["coin_sorter", "coin_bags"], viewing_room = ["viewing_booth"],
	wealth_office = ["executive_desk", "chesterfield"], mail_room = ["mail_sorter"],
}
const OPEN := {cubicles = "cubicle", trading = "trading_desk", call_center = "headset_desk"}
const VAULT := {gold = "gold_pallet", cash = "cash_pallet", art = "art_crate", coins = "coin_bags"}

var fails := 0
var rs
var idx := -1
var wait := 0
var kinds := {}
var good := 0
var bad := 0
var opens := {}
var ogood := 0
var obad := 0
var vaults := {}
var vgood := 0
var vbad := 0
var kiosks := 0


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	_next()


func _next() -> void:
	idx += 1
	if rs:
		rs.free()
		rs = null
	if idx >= SEEDS.size():
		_report()
		return
	rs = load(SCENE).instantiate()
	rs.layout_seed = SEEDS[idx]
	rs.want_plan = "block"          # (the other plans: layouts_test)
	rs.spawn_enemies = false
	root.add_child(rs)
	wait = 0


func _process(_d: float) -> bool:
	if rs == null:
		return true
	wait += 1
	if wait != 30:
		return false
	var by_room := {}
	for e: Dictionary in rs.furniture_log:
		var nm: String = e.room.name
		if not by_room.has(nm):
			by_room[nm] = {}
		by_room[nm][e.fn] = true
		kiosks += int(e.fn == "self_kiosk")
	for r: Dictionary in rs.plan:
		var have: Dictionary = by_room.get(r.name, {})
		if SIGNATURE.has(r.kind):
			kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
			var ok := true
			for fn: String in SIGNATURE[r.kind]:
				ok = ok and have.has(fn)
			if ok:
				good += 1
			else:
				bad += 1
				print("      %s (%s) lacks its pieces: has %s" % [r.name, r.kind, have.keys()])
		if r.kind == "open_office":
			var v: String = r.get("variant", "")
			opens[v] = int(opens.get(v, 0)) + 1
			if have.has(OPEN.get(v, "?")):
				ogood += 1
			else:
				obad += 1
				print("      %s (%s) lacks its desks: has %s" % [r.name, v, have.keys()])
		if r.kind == "vault":
			var v: String = r.get("variant", "")
			vaults[v] = int(vaults.get(v, 0)) + 1
			if have.has(VAULT.get(v, "?")):
				vgood += 1
			else:
				vbad += 1
				print("      vault (%s) lacks it: has %s" % [v, have.keys()])
	_next()
	return false


func _report() -> void:
	print("      rooms: ", kinds, "   open offices: ", opens, "   vaults: ", vaults, "   kiosks: ", kiosks)
	for k: String in SIGNATURE:
		check(kinds.has(k), "%s comes up (%d)" % [k, int(kinds.get(k, 0))])
	check(good + bad > 0 and float(good) / (good + bad) >= 0.85, "they get their pieces (%d of %d)" % [good, good + bad])
	for v: String in OPEN:
		check(opens.has(v), "open offices as %s (%d)" % [v, int(opens.get(v, 0))])
	check(obad == 0 or float(ogood) / (ogood + obad) >= 0.85, "with the right desks (%d of %d)" % [ogood, ogood + obad])
	for v: String in VAULT:
		check(vaults.has(v), "vaults with %s (%d)" % [v, int(vaults.get(v, 0))])
	check(vbad == 0, "and it's in there (%d of %d)" % [vgood, vgood + vbad])
	check(kiosks > 0, "self-service kiosks in modern halls (%d)" % kiosks)
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
