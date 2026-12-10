# Rules for the guessing game: pick the secret number and judge each guess.
# No networking here, so the rules can be tested on their own.
class_name GuessRules
extends RefCounted

const MAX_NUMBER := 100
const MAX_GUESSES := 8

enum Hint { LOW, HIGH, CORRECT }

# Generated with Claude Code (Claude Haiku 5.5)
static func secret_from_seed(seed_value: int) -> int:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	return random.randi_range(1, MAX_NUMBER)


static func judge(guess: int, secret_number: int) -> Hint:
	if guess < secret_number:
		return Hint.LOW
	if guess > secret_number:
		return Hint.HIGH
	return Hint.CORRECT


static func hint_text(hint: Hint) -> String:
	match hint:
		Hint.LOW:
			return "too low"
		Hint.HIGH:
			return "too high"
		_:
			return "correct!"
