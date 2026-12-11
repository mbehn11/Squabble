# Guessing game rules. No networking.
# AI use: Claude (Sonnet 5.5) generated and revised this entire file at my direction. I tested and reviewed it.
# To rewrite this yourself: compare the guess to the secret, then use match to turn the result into words.
class_name GuessRules
extends RefCounted

const MAX_NUMBER := 100

enum Hint { LOW, HIGH, CORRECT }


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
