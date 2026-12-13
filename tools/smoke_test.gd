extends SceneTree


func _init() -> void:
	var b := BackgammonRules.create_standard_board()
	assert(BackgammonRules.get_pip_count(b, 1) == 167, "Player start pip count should be 167")
	assert(BackgammonRules.get_pip_count(b, -1) == 167, "AI start pip count should be 167")
	assert(BackgammonRules.get_total_checkers_on_board(b, 1) == 15, "Player should have 15 checkers")
	assert(BackgammonRules.get_total_checkers_on_board(b, -1) == 15, "AI should have 15 checkers")

	var moves := BackgammonRules.get_legal_first_moves(b, 1, [3, 1])
	assert(moves.size() > 0, "Should have legal moves for 3,1")

	var hint := BackgammonAI.get_best_hint(b, [3, 1])
	assert(not hint.is_empty(), "Hint should return a move")

	var ai_turn := BackgammonAI.choose_ai_turn(b, [6, 5], "master")
	assert(ai_turn.size() == 2, "Master AI should play both dice")

	var lessons := BackgammonTutorial.build_lessons()
	assert(lessons.size() == 5, "Should have 5 tutorial lesson steps")

	print("SMOKE TEST PASSED: pip=167, moves=%d, ai_moves=%d, lessons=%d" % [moves.size(), ai_turn.size(), lessons.size()])
	quit(0)
