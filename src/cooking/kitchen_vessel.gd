class_name KitchenVessel
extends RefCounted
## What happens inside a pot, pan, oven or bowl. Numbers only, no nodes.

signal ready_to_serve
signal burned

var kind: StringName
var contents: Array[ItemStack] = []
var t := 0.0              ## Cooking progress, 1 = just done.
var settle := 0.0         ## 0 = freshly stirred, 1 = sticking to the bottom.
var stuck := 0.0          ## Progress spent sticking.
var warmth := 0.0         ## Heat times progress, for the average.
var stirs := 0.0          ## Turns of the spoon.
var turned_at := -1.0
var _told := false


func _init(k: StringName) -> void:
	kind = k


func recipe() -> RecipeDef:
	return Recipes.find(kind, contents)


func count() -> int:
	var n := 0
	for s in contents:
		n += s.count
	return n


func capacity() -> int:
	return {pot = 12, pan = 7, grill = 7, oven = 6, bowl = 8}[String(kind)]


func accepts(s: ItemStack) -> bool:
	if count() >= capacity():
		return false
	return s.def().food not in [&"", &"dish", &"drink"] or Recipes.names(kind, s.id)


func add(s: ItemStack) -> void:
	if t > 0.0:   # Late ingredients hold the rest back.
		var share := float(count()) / (count() + s.count)
		t *= share
		warmth *= share
		_told = false
	for c in contents:
		if c.id == s.id and c.prep == s.prep:
			c.absorb(s, s.count)
	if s.count > 0:
		contents.append(s)


func advance(seconds: float, heat: float) -> void:
	if contents.is_empty() or kind == &"bowl" or heat <= 0.03:
		return
	var r := recipe()
	var dur := r.time if r else 32.0
	var dry := kind == &"pot" and not contents.any(func(s: ItemStack) -> bool: return s.def().food in [&"water", &"dairy", &"berry", &"sweetener"])
	var step := seconds * lerpf(0.35, 1.3, heat) / dur * (1.7 if dry else 1.0)
	var before := t
	warmth += step * heat
	t += step
	if kind == &"pot":
		settle = minf(settle + seconds * lerpf(0.4, 1.4, heat) / 15.0, 1.0)
		if settle > 0.7:
			stuck += step
	if t >= 1.0 and not _told:
		_told = true
		ready_to_serve.emit()
	if before < 2.2 and t >= 2.2:
		burned.emit()


func stir(turns: float) -> void:
	stirs += turns
	settle = maxf(settle - turns * 0.55, 0.0)


func turn() -> void:
	if turned_at < 0.0 and t > 0.05:
		turned_at = t


## 0..1, how well the cook looked after it.
func care() -> float:
	if kind == &"bowl":
		return smoothstep(1.0, 6.0, stirs) * (1.0 - smoothstep(9.0, 14.0, stirs))
	var r := recipe()
	if kind in [&"pan", &"grill"]:
		if r and not r.turn:
			return 1.0
		return 0.15 if turned_at < 0.0 else 1.0 - clampf(absf(turned_at - 0.5) - 0.12, 0.0, 0.45) * 1.8
	if kind == &"pot" and r and not r.stir:
		return clampf(1.0 - stirs * 0.08, 0.2, 1.0)
	return 1.0 - clampf(stuck / maxf(t * 0.6, 0.2), 0.0, 1.0) if kind == &"pot" else 1.0


## Average heat so far, or -1.
func heat() -> float:
	return warmth / t if t > 0.05 else -1.0


func empty() -> void:
	contents.clear()
	t = 0.0
	warmth = 0.0
	settle = 0.0
	stuck = 0.0
	stirs = 0.0
	turned_at = -1.0
	_told = false


func state_text() -> String:
	if contents.is_empty():
		return "Empty"
	if kind == &"bowl":
		return "Loose" if stirs < 2.0 else ("Coming together" if stirs < 5.0 else ("Smooth" if stirs < 10.0 else "Overworked"))
	return "Raw" if t < 0.25 else ("Cooking" if t < 0.8 else ("Almost done" if t < 1.0 else ("Done" if t < 1.38 else ("Overdone" if t < 2.0 else "Burning"))))


func to_dict() -> Dictionary:
	return {c = contents.map(func(s: ItemStack) -> Dictionary: return s.to_dict()), t = t, settle = settle, stuck = stuck, stirs = stirs, warmth = warmth, turned = turned_at}


func from_dict(d: Dictionary) -> void:
	contents.clear()
	for e: Dictionary in d.get("c", []):
		var s := ItemStack.from_dict(e)
		if s:
			contents.append(s)
	t = d.get("t", 0.0)
	settle = d.get("settle", 0.0)
	stuck = d.get("stuck", 0.0)
	stirs = d.get("stirs", 0.0)
	warmth = d.get("warmth", t * 0.6)
	turned_at = d.get("turned", -1.0)
	_told = t >= 1.0
