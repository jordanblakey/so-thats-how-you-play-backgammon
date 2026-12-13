class_name BackgammonRules
extends RefCounted

## Player encoding: 1 = Player (Coral), -1 = AI (Navy)
const PLAYER_HUMAN: int = 1
const PLAYER_AI: int = -1

const PLAYER_BAR: int = 25
const PLAYER_OFF: int = 0
const AI_BAR: int = 0
const AI_OFF: int = 26


static func create_empty_board() -> Dictionary:
	var pts: Array[int] = []
	pts.resize(25)
	pts.fill(0)
	return {
		"points": pts,
		"bar_player": 0,
		"bar_ai": 0,
		"off_player": 0,
		"off_ai": 0,
	}


static func create_standard_board() -> Dictionary:
	var b := create_empty_board()
	var pts: Array = b["points"]
	# Player (+1, Coral) moves 24 -> 1 -> 0 (Home: 1..6)
	pts[24] = 2
	pts[13] = 5
	pts[8] = 3
	pts[6] = 5
	# AI (-1, Navy) moves 1 -> 24 -> 26 (Home: 19..24)
	pts[1] = -2
	pts[12] = -5
	pts[17] = -3
	pts[19] = -5
	return b


static func clone_board(b: Dictionary) -> Dictionary:
	var pts: Array[int] = []
	for v in b["points"]:
		pts.append(int(v))
	return {
		"points": pts,
		"bar_player": int(b["bar_player"]),
		"bar_ai": int(b["bar_ai"]),
		"off_player": int(b["off_player"]),
		"off_ai": int(b["off_ai"]),
	}


static func get_pip_count(b: Dictionary, player: int) -> int:
	var pips := 0
	var pts: Array = b["points"]
	if player == PLAYER_HUMAN:
		pips += int(b["bar_player"]) * 25
		for i in range(1, 25):
			if int(pts[i]) > 0:
				pips += int(pts[i]) * i
	else:
		pips += int(b["bar_ai"]) * 25
		for i in range(1, 25):
			if int(pts[i]) < 0:
				pips += abs(int(pts[i])) * (25 - i)
	return pips


static func get_bar_count(b: Dictionary, player: int) -> int:
	return int(b["bar_player"]) if player == PLAYER_HUMAN else int(b["bar_ai"])


static func get_borne_off_count(b: Dictionary, player: int) -> int:
	return int(b["off_player"]) if player == PLAYER_HUMAN else int(b["off_ai"])


static func get_total_checkers_on_board(b: Dictionary, player: int) -> int:
	var total := get_bar_count(b, player)
	var pts: Array = b["points"]
	for i in range(1, 25):
		var v := int(pts[i])
		if player == PLAYER_HUMAN and v > 0:
			total += v
		elif player == PLAYER_AI and v < 0:
			total += -v
	return total


static func can_bear_off(b: Dictionary, player: int) -> bool:
	if get_bar_count(b, player) > 0:
		return false
	var pts: Array = b["points"]
	if player == PLAYER_HUMAN:
		for i in range(7, 25):
			if int(pts[i]) > 0:
				return false
		return true
	else:
		for i in range(1, 19):
			if int(pts[i]) < 0:
				return false
		return true


static func is_point_blocked(b: Dictionary, point: int, player: int) -> bool:
	if point < 1 or point > 24:
		return false
	var v := int(b["points"][point])
	return v <= -2 if player == PLAYER_HUMAN else v >= 2


static func is_opponent_blot(b: Dictionary, point: int, player: int) -> bool:
	if point < 1 or point > 24:
		return false
	var v := int(b["points"][point])
	return v == -1 if player == PLAYER_HUMAN else v == 1


static func make_move(from_pt: int, to_pt: int, die: int, is_hit: bool, is_bear_off: bool, is_bar_entry: bool) -> Dictionary:
	return {
		"from": from_pt,
		"to": to_pt,
		"die": die,
		"is_hit": is_hit,
		"is_bear_off": is_bear_off,
		"is_bar_entry": is_bar_entry,
	}


static func get_single_die_moves(b: Dictionary, player: int, die: int) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	var on_bar := get_bar_count(b, player)

	# Rule 1: Mandatory re-entry from bar
	if on_bar > 0:
		var dest := 25 - die if player == PLAYER_HUMAN else die
		if not is_point_blocked(b, dest, player):
			moves.append(make_move(
				PLAYER_BAR if player == PLAYER_HUMAN else AI_BAR,
				dest,
				die,
				is_opponent_blot(b, dest, player),
				false,
				true
			))
		return moves

	var bearing_off := can_bear_off(b, player)
	var pts: Array = b["points"]

	if player == PLAYER_HUMAN:
		var highest_home := 0
		if bearing_off:
			for i in range(6, 0, -1):
				if int(pts[i]) > 0:
					highest_home = i
					break

		for from_pt in range(24, 0, -1):
			if int(pts[from_pt]) <= 0:
				continue
			var to_pt := from_pt - die
			if to_pt >= 1:
				if not is_point_blocked(b, to_pt, player):
					moves.append(make_move(
						from_pt,
						to_pt,
						die,
						is_opponent_blot(b, to_pt, player),
						false,
						false
					))
			elif bearing_off:
				if to_pt == 0 or (to_pt < 0 and from_pt == highest_home):
					moves.append(make_move(from_pt, PLAYER_OFF, die, false, true, false))
	else:
		var furthest_home := 25
		if bearing_off:
			for i in range(19, 25):
				if int(pts[i]) < 0:
					furthest_home = i
					break

		for from_pt in range(1, 25):
			if int(pts[from_pt]) >= 0:
				continue
			var to_pt := from_pt + die
			if to_pt <= 24:
				if not is_point_blocked(b, to_pt, player):
					moves.append(make_move(
						from_pt,
						to_pt,
						die,
						is_opponent_blot(b, to_pt, player),
						false,
						false
					))
			elif bearing_off:
				if to_pt == 25 or (to_pt > 25 and from_pt == furthest_home):
					moves.append(make_move(from_pt, AI_OFF, die, false, true, false))

	return moves


static func apply_move(b: Dictionary, player: int, move: Dictionary) -> Dictionary:
	var next := clone_board(b)
	var pts: Array = next["points"]

	if bool(move["is_bar_entry"]):
		if player == PLAYER_HUMAN:
			next["bar_player"] = int(next["bar_player"]) - 1
		else:
			next["bar_ai"] = int(next["bar_ai"]) - 1
	else:
		var from_pt := int(move["from"])
		pts[from_pt] = int(pts[from_pt]) - player

	if bool(move["is_bear_off"]):
		if player == PLAYER_HUMAN:
			next["off_player"] = int(next["off_player"]) + 1
		else:
			next["off_ai"] = int(next["off_ai"]) + 1
	else:
		var to_pt := int(move["to"])
		if bool(move["is_hit"]):
			pts[to_pt] = player
			if player == PLAYER_HUMAN:
				next["bar_ai"] = int(next["bar_ai"]) + 1
			else:
				next["bar_player"] = int(next["bar_player"]) + 1
		else:
			pts[to_pt] = int(pts[to_pt]) + player

	return next


static func get_winner(b: Dictionary) -> int:
	if int(b["off_player"]) >= 15 or (get_total_checkers_on_board(b, PLAYER_HUMAN) == 0 and int(b["off_player"]) > 0):
		return PLAYER_HUMAN
	if int(b["off_ai"]) >= 15 or (get_total_checkers_on_board(b, PLAYER_AI) == 0 and int(b["off_ai"]) > 0):
		return PLAYER_AI
	return 0


static func board_signature(b: Dictionary) -> String:
	var pts_str := PackedStringArray()
	for v in b["points"]:
		pts_str.append(str(v))
	return "%d,%d,%d,%d|%s" % [
		int(b["bar_player"]),
		int(b["bar_ai"]),
		int(b["off_player"]),
		int(b["off_ai"]),
		",".join(pts_str),
	]


static func _unique_ints(arr: Array) -> Array[int]:
	var out: Array[int] = []
	for v in arr:
		var iv := int(v)
		if not out.has(iv):
			out.append(iv)
	return out


static func _sorted_dice_key(dice: Array) -> String:
	var copy: Array[int] = []
	for v in dice:
		copy.append(int(v))
	copy.sort()
	var parts := PackedStringArray()
	for v in copy:
		parts.append(str(v))
	return ",".join(parts)


static func get_all_legal_turn_sequences(b: Dictionary, player: int, remaining_dice: Array) -> Array[Dictionary]:
	if remaining_dice.is_empty():
		return [{"moves": [], "final_board": b}]

	var all_terminal: Array[Dictionary] = []
	var visited_states: Dictionary = {}

	_dfs_sequences(b, player, remaining_dice, [], all_terminal, visited_states)

	if all_terminal.is_empty():
		return []

	var max_len := 0
	for seq in all_terminal:
		var l: int = (seq["moves"] as Array).size()
		if l > max_len:
			max_len = l

	var best: Array[Dictionary] = []
	for seq in all_terminal:
		if (seq["moves"] as Array).size() == max_len:
			best.append(seq)

	if max_len == 1 and remaining_dice.size() == 2 and int(remaining_dice[0]) != int(remaining_dice[1]):
		var max_die := -1
		for seq in best:
			var d := int(seq["moves"][0]["die"])
			if d > max_die:
				max_die = d
		var filtered: Array[Dictionary] = []
		for seq in best:
			if int(seq["moves"][0]["die"]) == max_die:
				filtered.append(seq)
		best = filtered

	return best


static func _dfs_sequences(
	cur_board: Dictionary,
	player: int,
	dice_left: Array,
	path: Array,
	all_terminal: Array[Dictionary],
	visited_states: Dictionary
) -> void:
	var unique_dice := _unique_ints(dice_left)
	var any_move := false

	for die in unique_dice:
		var next_dice := dice_left.duplicate()
		var idx := next_dice.find(die)
		if idx >= 0:
			next_dice.remove_at(idx)

		var steps := get_single_die_moves(cur_board, player, die)
		for step in steps:
			any_move = true
			var next_board := apply_move(cur_board, player, step)
			var key := "%s#%s" % [board_signature(next_board), _sorted_dice_key(next_dice)]
			if visited_states.has(key):
				continue
			visited_states[key] = true

			var next_path := path.duplicate()
			next_path.append(step)

			if next_dice.is_empty():
				all_terminal.append({"moves": next_path, "final_board": next_board})
			else:
				_dfs_sequences(next_board, player, next_dice, next_path, all_terminal, visited_states)

	if not any_move and not path.is_empty():
		all_terminal.append({"moves": path, "final_board": cur_board})


static func _get_max_playable_dice(
	b: Dictionary,
	player: int,
	dice_left: Array,
	memo: Dictionary
) -> int:
	if dice_left.is_empty():
		return 0

	var key := "%s#%s" % [board_signature(b), _sorted_dice_key(dice_left)]
	if memo.has(key):
		return int(memo[key])

	var unique_dice := _unique_ints(dice_left)
	var best := 0

	for die in unique_dice:
		var next_dice := dice_left.duplicate()
		var idx := next_dice.find(die)
		if idx >= 0:
			next_dice.remove_at(idx)

		var steps := get_single_die_moves(b, player, die)
		for step in steps:
			var next_board := apply_move(b, player, step)
			var total := 1 + _get_max_playable_dice(next_board, player, next_dice, memo)
			if total > best:
				best = total
				if best == dice_left.size():
					memo[key] = best
					return best

	memo[key] = best
	return best


static func get_legal_first_moves(b: Dictionary, player: int, remaining_dice: Array) -> Array[Dictionary]:
	if remaining_dice.is_empty():
		return []

	var memo: Dictionary = {}
	var unique_dice := _unique_ints(remaining_dice)
	var candidates: Array[Dictionary] = []
	var global_max_len := 0

	for die in unique_dice:
		var next_dice := remaining_dice.duplicate()
		var idx := next_dice.find(die)
		if idx >= 0:
			next_dice.remove_at(idx)

		var steps := get_single_die_moves(b, player, die)
		for step in steps:
			var next_board := apply_move(b, player, step)
			var max_len := 1 + _get_max_playable_dice(next_board, player, next_dice, memo)
			if max_len > global_max_len:
				global_max_len = max_len
			candidates.append({"step": step, "max_len": max_len})

	if global_max_len == 0:
		return []

	var legal: Array[Dictionary] = []
	for c in candidates:
		if int(c["max_len"]) == global_max_len:
			legal.append(c["step"])

	if global_max_len == 1 and remaining_dice.size() == 2 and int(remaining_dice[0]) != int(remaining_dice[1]):
		var max_die := -1
		for m in legal:
			if int(m["die"]) > max_die:
				max_die = int(m["die"])
		var filtered: Array[Dictionary] = []
		for m in legal:
			if int(m["die"]) == max_die:
				filtered.append(m)
		legal = filtered

	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for step in legal:
		var key := "%d->%d:%d" % [int(step["from"]), int(step["to"]), int(step["die"])]
		if not seen.has(key):
			seen[key] = true
			out.append(step)
	return out


static func roll_two_dice() -> Array[int]:
	return [randi_range(1, 6), randi_range(1, 6)]


static func expand_dice(d1: int, d2: int) -> Array[int]:
	if d1 == d2:
		return [d1, d1, d1, d1]
	return [d1, d2]
