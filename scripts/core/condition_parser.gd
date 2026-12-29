extends Node

func is_valid(expr: String) -> bool:
	var tokens := _tokenize(expr)
	if tokens.is_empty():
		return expr.strip_edges() == ""
	var ctx := {"tokens": tokens, "pos": 0, "state": null, "ok": true}
	_parse_or(ctx)
	return ctx["ok"] and int(ctx["pos"]) == tokens.size()

func evaluate(expr: String, state) -> bool:
	var clean := expr.strip_edges()
	if clean == "":
		return true
	var tokens := _tokenize(clean)
	if tokens.is_empty():
		return true
	var ctx := {"tokens": tokens, "pos": 0, "state": state, "ok": true}
	var value: Variant = _parse_or(ctx)
	if not ctx["ok"] or int(ctx["pos"]) < tokens.size():
		push_warning("ConditionParser: невалидное условие '%s'" % expr)
		return false
	return _truthy(value)

func _tokenize(expr: String) -> Array:
	var tokens: Array = []
	var i := 0
	var n := expr.length()
	while i < n:
		var c := expr[i]
		if c == " " or c == "\t" or c == "\n":
			i += 1
			continue
		if c == "(":
			tokens.append({"t": "lp"})
			i += 1
			continue
		if c == ")":
			tokens.append({"t": "rp"})
			i += 1
			continue
		if c == "\"":
			var j := i + 1
			var buf := ""
			while j < n and expr[j] != "\"":
				buf += expr[j]
				j += 1
			tokens.append({"t": "str", "v": buf})
			i = j + 1
			continue
		if c.is_valid_int() or c == "-":
			var k := i
			var num := ""
			if expr[k] == "-":
				num = "-"
				k += 1
			if k >= n or not expr[k].is_valid_int():
				tokens.append({"t": "bad", "v": c})
				i += 1
				continue
			while k < n and expr[k].is_valid_int():
				num += expr[k]
				k += 1
			tokens.append({"t": "num", "v": int(num)})
			i = k
			continue
		if c == ">" or c == "<" or c == "=" or c == "!":
			var op := c
			if i + 1 < n and expr[i + 1] == "=":
				op += "="
				i += 1
			tokens.append({"t": "op", "v": op})
			i += 1
			continue
		if c.is_valid_identifier() or c == "_":
			var m := i
			var ident := ""
			while m < n and (expr[m].is_valid_identifier() or expr[m] == "_"):
				ident += expr[m]
				m += 1
			tokens.append({"t": "id", "v": ident})
			i = m
			continue
		tokens.append({"t": "bad", "v": c})
		i += 1
	return tokens

func _peek(ctx: Dictionary) -> Dictionary:
	var pos := int(ctx["pos"])
	var tokens: Array = ctx["tokens"]
	if pos >= tokens.size():
		return {}
	return tokens[pos]

func _advance(ctx: Dictionary) -> Dictionary:
	var tok := _peek(ctx)
	ctx["pos"] = int(ctx["pos"]) + 1
	return tok

func _parse_or(ctx: Dictionary) -> Variant:
	var left: Variant = _parse_and(ctx)
	while true:
		var tok := _peek(ctx)
		if tok.is_empty() or tok.get("t") != "id" or tok.get("v") != "or":
			break
		_advance(ctx)
		var right: Variant = _parse_and(ctx)
		left = _truthy(left) or _truthy(right)
	return left

func _parse_and(ctx: Dictionary) -> Variant:
	var left: Variant = _parse_not(ctx)
	while true:
		var tok := _peek(ctx)
		if tok.is_empty() or tok.get("t") != "id" or tok.get("v") != "and":
			break
		_advance(ctx)
		var right: Variant = _parse_not(ctx)
		left = _truthy(left) and _truthy(right)
	return left

func _parse_not(ctx: Dictionary) -> Variant:
	var tok := _peek(ctx)
	if not tok.is_empty() and tok.get("t") == "id" and tok.get("v") == "not":
		_advance(ctx)
		return not _truthy(_parse_not(ctx))
	return _parse_cmp(ctx)

func _parse_cmp(ctx: Dictionary) -> Variant:
	var left: Variant = _parse_primary(ctx)
	var tok := _peek(ctx)
	if tok.is_empty() or tok.get("t") != "op":
		return left
	_advance(ctx)
	var op := str(tok.get("v", "=="))
	var right: Variant = _parse_primary(ctx)
	if typeof(left) == TYPE_BOOL or typeof(right) == TYPE_BOOL:
		left = _truthy(left)
		right = _truthy(right)
	match op:
		">=": return float(left) >= float(right)
		"<=": return float(left) <= float(right)
		">": return float(left) > float(right)
		"<": return float(left) < float(right)
		"!=": return left != right
		_: return left == right

func _parse_primary(ctx: Dictionary) -> Variant:
	var tok := _advance(ctx)
	if tok.is_empty():
		ctx["ok"] = false
		return false
	match str(tok.get("t", "")):
		"num":
			return int(tok.get("v", 0))
		"str":
			return str(tok.get("v", ""))
		"lp":
			var inner: Variant = _parse_or(ctx)
			var close := _advance(ctx)
			if close.is_empty() or close.get("t") != "rp":
				ctx["ok"] = false
			return inner
		"id":
			return _resolve_ident(ctx, str(tok.get("v", "")))
		_:
			ctx["ok"] = false
			return false

func _resolve_ident(ctx: Dictionary, ident: String) -> Variant:
	var state = ctx["state"]
	match ident:
		"true":
			return true
		"false":
			return false
		"money":
			return 0 if state == null else state.money
		"has_good":
			var gid := _string_arg(ctx)
			return false if state == null else state.inventory_count(gid) > 0
		"status":
			var sid := _string_arg(ctx)
			if state == null:
				return false
			for entry in state.statuses:
				if str(entry.get("statusId", "")) == sid:
					return true
			return false
		"reputation":
			var fid := _string_arg(ctx)
			return 0 if state == null else int(state.reputation.get(fid, 0))
		_:
			ctx["ok"] = false
			return false

func _string_arg(ctx: Dictionary) -> String:
	var open := _advance(ctx)
	if open.is_empty() or open.get("t") != "lp":
		ctx["ok"] = false
		return ""
	var value := _advance(ctx)
	if value.is_empty() or value.get("t") != "str":
		ctx["ok"] = false
		return ""
	var close := _advance(ctx)
	if close.is_empty() or close.get("t") != "rp":
		ctx["ok"] = false
	return str(value.get("v", ""))

func _truthy(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT:
			return int(value) != 0
		TYPE_FLOAT:
			return float(value) != 0.0
		TYPE_STRING:
			return not (value as String).is_empty()
	return value != null
