## Who may attack the player right now (Phase 10). One melee token: a second
## enemy waits (strafes) while the first swings, so adding enemies is a data
## change. Static, so plain unit tests and any scene can use it.
class_name AttackTokens
extends RefCounted

static var melee_max := 1
static var _holders: Array[Object] = []


## Takes a token (or keeps the one `who` holds); false if none is free.
static func take(who: Object) -> bool:
	_prune()
	if who in _holders:
		return true
	if _holders.size() >= melee_max:
		return false
	_holders.append(who)
	return true


static func give(who: Object) -> void:
	_holders.erase(who)


static func holds(who: Object) -> bool:
	return who in _holders


static func reset() -> void:
	_holders.clear()


static func _prune() -> void:
	_holders = _holders.filter(func(o: Object) -> bool: return is_instance_valid(o))
