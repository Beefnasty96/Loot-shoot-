class_name Stamina
extends RefCounted
## The player's stamina meter. Sprinting drains it (about 11 s from full for a fresh
## character, 14 s with top Stamina), and so do a jump, a vault and a knife swing. It
## starts coming back 1.2 s after the last drain: fastest standing still, slower on the
## move. Run it dry and you're winded: no sprinting, jumping or vaulting until it's back
## over WINDED_UNTIL, and while it's low your aim wanders (extra spread).

const BASE_MAX := 100.0
const SPRINT_DRAIN := 9.0      ## Per second.
const JUMP_COST := 12.0
const VAULT_COST := 15.0
const SWING_COST := 6.0
const REGEN := 14.0            ## Per second standing still (x0.6 walking).
const REGEN_DELAY := 1.2
const WINDED_UNTIL := 0.3      ## Of max.

var value := BASE_MAX
var max_value := BASE_MAX
var winded := false
var winded_until := WINDED_UNTIL   ## Fraction of max that gets your breath back (Catch Your Breath: half that).
var drain_k := 1.0                 ## Sprinting costs this much more (the Sprinter quirk).
var _since := 99.0


## Use some up (true if there was enough to do it).
func spend(amount: float) -> bool:
	if winded or value <= 0.0:
		return false
	value = maxf(0.0, value - amount)
	_since = 0.0
	if value <= 0.0:
		winded = true
	return true


## Give some back (Follow Through: a knife hit costs nothing). If that swing is what
## winded you, you aren't.
func refund(amount: float) -> void:
	value = minf(max_value, value + amount)
	if winded and value <= amount + 0.01:
		winded = false


func can_exert() -> bool:
	return not winded and value > 0.0


func update(delta: float, sprinting: bool, moving: bool, regen_mult := 1.0) -> void:
	if sprinting:
		spend(SPRINT_DRAIN * drain_k * delta)
	else:
		_since += delta
		if _since >= REGEN_DELAY:
			value = minf(max_value, value + REGEN * (0.6 if moving else 1.0) * regen_mult * delta)
	if winded and value >= max_value * winded_until:
		winded = false


## 0 fresh .. 1 empty: how hard you're breathing (for aim).
func breathless() -> float:
	return clampf(1.0 - value / (max_value * 0.4), 0.0, 1.0)


func fraction() -> float:
	return value / max_value
