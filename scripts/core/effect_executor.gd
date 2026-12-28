extends Node

const GameState := preload("res://scripts/core/game_state.gd")
const GoodDef := preload("res://scripts/data/good_def.gd")

func execute(effects: Array[Dictionary], state: GameState) -> Dictionary:
	var result := {"applied": [], "lore_unlocked": [], "result_texts": [], "refusals": []}
	if state == null:
		return result
	for effect in effects:
		_apply(effect, state, result)
	return result

func _rng(state: GameState) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d" % [state.seed, state.rng_counter])
	state.rng_counter += 1
	return rng

func _apply(effect: Dictionary, state: GameState, result: Dictionary) -> void:
	match str(effect.get("type", "")):
		"money":
			state.set_money(state.money + int(effect.get("delta", 0)))
			result["applied"].append("money")
		"inventory_add":
			var add_id := str(effect.get("goodId", ""))
			var add_qty := int(effect.get("qty", 1))
			if _can_add(state, add_id, add_qty):
				state.inventory_add(add_id, add_qty)
			elif state.inventory_count(add_id) <= 0 and state.inventory_free_slots() <= 0:
				result["refusals"].append("MSG_NO_SLOTS")
			else:
				result["refusals"].append("MSG_TRADE_WEIGHT")
			result["applied"].append("inventory_add")
		"inventory_remove":
			state.inventory_remove(str(effect.get("goodId", "")), int(effect.get("qty", 1)))
			result["applied"].append("inventory_remove")
		"inventory_loss_random":
			_loss_random(state, int(effect.get("count", 1)))
			result["applied"].append("inventory_loss_random")
		"status_add":
			StatusSystem.add(state, str(effect.get("statusId", "")), int(effect.get("duration", -1)))
			result["applied"].append("status_add")
		"status_remove":
			StatusSystem.remove(state, str(effect.get("statusId", "")))
			result["applied"].append("status_remove")
		"lore_unlock":
			var lid := str(effect.get("loreFragmentId", ""))
			if LoreSystem.unlock(state, lid):
				result["lore_unlocked"].append(lid)
			result["applied"].append("lore_unlock")
		"reputation":
			EconomySystem.add_reputation(state, str(effect.get("factionId", "")), int(effect.get("delta", 0)))
			result["applied"].append("reputation")
		"price_mod":
			EconomySystem.add_price_mod(state, str(effect.get("cityId", "")), str(effect.get("goodId", "")),
				float(effect.get("value", 1.0)), int(effect.get("duration", 2)))
			result["applied"].append("price_mod")
		"guard_search":
			_guard_search(effect, state, result)
			result["applied"].append("guard_search")
		"random":
			var branch := _pick_branch(effect.get("branches", []), state)
			if not branch.is_empty():
				var nested := execute(_as_effect_array(branch.get("effects", [])), state)
				result["applied"].append_array(nested["applied"])
				result["lore_unlocked"].append_array(nested["lore_unlocked"])
				var text: String = DataLoader.loc(str(branch.get("resultText_key", "")), str(branch.get("resultText", "")))
				if text != "":
					result["result_texts"].append(text)
			result["applied"].append("random")
		"choice":
			for choice in effect.get("choices", []):
				if typeof(choice) != TYPE_DICTIONARY:
					continue
				if ConditionParser.evaluate(str(choice.get("condition", "true")), state):
					var nested2 := execute(_as_effect_array(choice.get("effects", [])), state)
					result["applied"].append_array(nested2["applied"])
					var t: String = DataLoader.loc(str(choice.get("resultText_key", "")), str(choice.get("resultText", "")))
					if t != "":
						result["result_texts"].append(t)
					break
			result["applied"].append("choice")

func _as_effect_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for e in raw:
		if typeof(e) == TYPE_DICTIONARY:
			out.append(e)
	return out

func _loss_random(state: GameState, count: int) -> void:
	if state.inventory.is_empty():
		return
	var rng := _rng(state)
	for _i in count:
		if state.inventory.is_empty():
			return
		var idx := rng.randi_range(0, state.inventory.size() - 1)
		var slot: Dictionary = state.inventory[idx]
		slot["qty"] = int(slot.get("qty", 0)) - 1
		if int(slot["qty"]) <= 0:
			state.inventory.remove_at(idx)
	EventBus.inventory_changed.emit()

func _pick_branch(branches: Variant, state: GameState) -> Dictionary:
	if typeof(branches) != TYPE_ARRAY or (branches as Array).is_empty():
		return {}
	var risk := StatusSystem.modifier(state, "poi_risk")
	var total := 0.0
	var weights: Array = []
	for b in branches:
		var w := float((b as Dictionary).get("weight", 1))
		if _is_risky(b):
			w *= risk
		weights.append(maxf(0.0, w))
		total += maxf(0.0, w)
	if total <= 0.0:
		return branches[0]
	var rng := _rng(state)
	var roll := rng.randf() * total
	var acc := 0.0
	for i in branches.size():
		acc += float(weights[i])
		if roll <= acc:
			return branches[i]
	return branches[branches.size() - 1]

func _is_risky(branch: Variant) -> bool:
	if typeof(branch) != TYPE_DICTIONARY:
		return false
	for e in (branch as Dictionary).get("effects", []):
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var t := str((e as Dictionary).get("type", ""))
		if t == "inventory_loss_random":
			return true
		if t == "money" and int((e as Dictionary).get("delta", 0)) < 0:
			return true
	return false

func _can_add(state: GameState, good_id: String, qty: int) -> bool:
	var good: GoodDef = DataLoader.goods.get(good_id)
	if good == null or qty <= 0:
		return false
	if state.inventory_count(good_id) <= 0 and state.inventory_free_slots() <= 0:
		return false
	var max_weight := int(DataLoader.map_weights.get("balance", {}).get("max_weight", 0))
	if max_weight > 0 and state.inventory_total_weight() + good.weight * qty > max_weight:
		return false
	return true

func _has_illegal(state: GameState) -> bool:
	for slot in state.inventory:
		if int(slot.get("qty", 0)) <= 0:
			continue
		var good: GoodDef = DataLoader.goods.get(str(slot.get("goodId", "")))
		if good != null and good.illegal:
			return true
	return false

func _guard_search(effect: Dictionary, state: GameState, result: Dictionary) -> void:
	if _has_illegal(state):
		var fine := maxi(1, roundi(float(effect.get("baseFine", 25)) * StatusSystem.modifier(state, "guard_fine")))
		state.set_money(state.money - fine)
		StatusSystem.add(state, str(effect.get("fineStatusId", "smuggler_mark")), int(effect.get("fineDuration", 3)))
		var fine_text: String = DataLoader.loc(str(effect.get("fineText_key", "")), str(effect.get("fineText", "")))
		result["result_texts"].append(fine_text.replace("{fine}", str(fine)))
	else:
		StatusSystem.add(state, str(effect.get("cleanStatusId", "patrol")), int(effect.get("cleanDuration", 1)))
		result["result_texts"].append(DataLoader.loc(str(effect.get("cleanText_key", "")), str(effect.get("cleanText", ""))))
