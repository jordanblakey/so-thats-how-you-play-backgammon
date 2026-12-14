class_name BackgammonAI
extends RefCounted


static func evaluate_board(b: Dictionary, player: int, difficulty: String) -> float:
	var opp := -1 if player == BackgammonRules.PLAYER_HUMAN else 1
	var score := 0.0
	var is_master := difficulty == "master"

	var my_off := BackgammonRules.get_borne_off_count(b, player)
	var opp_off := BackgammonRules.get_borne_off_count(b, opp)
	score += float(my_off) * 28.0 - float(opp_off) * 24.0

	var my_bar := BackgammonRules.get_bar_count(b, player)
	var opp_bar := BackgammonRules.get_bar_count(b, opp)
	score += float(opp_bar) * (24.0 if is_master else 18.0) - float(my_bar) * 26.0

	var my_pips := BackgammonRules.get_pip_count(b, player)
	var opp_pips := BackgammonRules.get_pip_count(b, opp)
	score += float(opp_pips - my_pips) * (0.45 if is_master else 0.2)

	var consecutive_made := 0
	var max_prime := 0
	var home_points_made := 0
	var total_blots := 0
	var pts: Array = b["points"]

	for i in range(1, 25):
		var count := int(pts[i]) * player
		var dist_to_off := i if player == BackgammonRules.PLAYER_HUMAN else 25 - i

		if count >= 2:
			consecutive_made += 1
			if consecutive_made > max_prime:
				max_prime = consecutive_made
			score += 5.5 if is_master else 4.0

			if dist_to_off <= 6:
				home_points_made += 1
				score += 3.5 if is_master else 2.0

			if is_master and dist_to_off >= 19 and dist_to_off <= 22:
				score += 3.0

			if is_master and count > 4 and not BackgammonRules.can_bear_off(b, player):
				score -= float(count - 4) * 1.4
		else:
			consecutive_made = 0

		if count == 1:
			total_blots += 1
			if _has_opponent_ahead(b, i, player):
				var risk := (6.5 + float(dist_to_off) * 0.42) if is_master else 5.5
				score -= risk
			else:
				score -= 0.4

	if is_master and max_prime >= 3:
		score += float(max_prime - 2) * 7.5

	if opp_bar > 0 and home_points_made >= 3:
		score += float(home_points_made) * 3.0

	if BackgammonRules.can_bear_off(b, player):
		score += 12.0

	if difficulty == "intermediate":
		score -= float(total_blots) * 1.2

	return score


static func _has_opponent_ahead(b: Dictionary, point: int, player: int) -> bool:
	var opp := -1 if player == BackgammonRules.PLAYER_HUMAN else 1
	if BackgammonRules.get_bar_count(b, opp) > 0:
		return true
	var pts: Array = b["points"]
	if player == BackgammonRules.PLAYER_HUMAN:
		for i in range(1, point):
			if int(pts[i]) < 0:
				return true
	else:
		for i in range(point + 1, 25):
			if int(pts[i]) > 0:
				return true
	return false


static func choose_ai_turn(b: Dictionary, remaining_dice: Array, difficulty: String) -> Array:
	var sequences := BackgammonRules.get_all_legal_turn_sequences(b, BackgammonRules.PLAYER_AI, remaining_dice)
	if sequences.is_empty():
		return []

	if difficulty == "novice":
		var best_seq: Dictionary = sequences[0]
		var best_score := -INF
		for seq in sequences:
			var moves: Array = seq["moves"]
			var has_hit := false
			var off_count := 0
			for m in moves:
				if bool(m["is_hit"]):
					has_hit = true
				if bool(m["is_bear_off"]):
					off_count += 1
			var s := (1.5 if has_hit else 0.0) + float(off_count) * 4.0 + randf() * 14.0
			if s > best_score:
				best_score = s
				best_seq = seq
		return best_seq["moves"]

	var best_seq: Dictionary = sequences[0]
	var best_score := -INF
	var jitter := 2.8 if difficulty == "intermediate" else 0.25

	for seq in sequences:
		var s := evaluate_board(seq["final_board"], BackgammonRules.PLAYER_AI, difficulty) + (randf() - 0.5) * jitter
		if s > best_score:
			best_score = s
			best_seq = seq

	return best_seq["moves"]


static func get_best_hint(b: Dictionary, remaining_dice: Array) -> Dictionary:
	var sequences := BackgammonRules.get_all_legal_turn_sequences(b, BackgammonRules.PLAYER_HUMAN, remaining_dice)
	if sequences.is_empty():
		return {}

	var best_seq: Dictionary = sequences[0]
	var best_score := -INF

	for seq in sequences:
		var s := evaluate_board(seq["final_board"], BackgammonRules.PLAYER_HUMAN, "master")
		if s > best_score:
			best_score = s
			best_seq = seq

	var moves: Array = best_seq["moves"]
	if moves.is_empty():
		return {}

	var move: Dictionary = moves[0]
	var from_pt := int(move["from"])
	var to_pt := int(move["to"])
	var die := int(move["die"])
	var reason := ""

	if bool(move["is_bar_entry"]):
		if bool(move["is_hit"]):
			reason = "**Bar Re-Entry:** Re-enter your **checker** from the **Bar** onto **#%d** (counting **1–6** from the top-right corner) to **hit** Navy's **lone checker**!" % die
		else:
			reason = "**Bar Re-Entry:** Re-enter your **checker** from the **Bar** onto **#%d** (counting **1–6** from the top-right corner) using your **%d**." % [die, die]
	elif bool(move["is_bear_off"]):
		reason = "**Bearing Off:** Bear off a **checker** from **Point %d** into your **right tray**!" % from_pt
	elif bool(move["is_hit"]):
		reason = "**Hitting Lone Checkers:** Move **Point %d to %d** to **hit** Navy's **lone checker** and send it to the **Bar**!" % [from_pt, to_pt]
	elif int(b["points"][to_pt]) == 1:
		reason = "**Making a Point:** Move **Point %d to %d** to stack **2 checkers** and form a **safe point**." % [from_pt, to_pt]
	elif to_pt <= 6 and from_pt > 6:
		reason = "**Home Board:** Move **Point %d to %d** to bring your **checker** into your **Home Board** (Points **1–6**)." % [from_pt, to_pt]
	elif from_pt <= 6:
		reason = "**Home Board:** Move **Point %d to %d** to position your **checkers** inside your **Home Board**." % [from_pt, to_pt]
	else:
		reason = "**Checker Movement:** Advance **Point %d to %d** **counter-clockwise** toward your **Home Board** (Points **1–6**)." % [from_pt, to_pt]

	return {"move": move, "reason": reason}
