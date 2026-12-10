# Checks the guessing rules: hints, the secret's range, and the hint words.
# Run: godot --headless --path . --script res://tests/guess_rules_test.gd
# Generated with Claude Code (Claude Haiku 5.5)
extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	check(GuessRules.judge(10, 40) == GuessRules.Hint.LOW, "a guess below the secret is LOW")
	check(GuessRules.judge(70, 40) == GuessRules.Hint.HIGH, "a guess above the secret is HIGH")
	check(GuessRules.judge(40, 40) == GuessRules.Hint.CORRECT, "the secret itself is CORRECT")
	var all_in_range := true
	for seed_value in range(1, 200):
		var secret_number := GuessRules.secret_from_seed(seed_value)
		all_in_range = all_in_range and secret_number >= 1 and secret_number <= GuessRules.MAX_NUMBER
	check(all_in_range, "every secret is between 1 and MAX_NUMBER")
	check(GuessRules.secret_from_seed(42) == GuessRules.secret_from_seed(42), "the same seed gives the same secret")
	check(GuessRules.hint_text(GuessRules.Hint.LOW) == "too low", "LOW reads 'too low'")
	check(GuessRules.hint_text(GuessRules.Hint.HIGH) == "too high", "HIGH reads 'too high'")
	check(GuessRules.hint_text(GuessRules.Hint.CORRECT) == "correct!", "CORRECT reads 'correct!'")
	for message in failures:
		print("FAIL guess_rules: " + message)
	if failures.is_empty():
		print("PASS guess_rules")
	quit(0 if failures.is_empty() else 1)


func check(passed: bool, message: String) -> void:
	if not passed:
		failures.append(message)
