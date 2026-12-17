class_name WordProgress
extends RefCounted
## Remembers every word across runs (how often it was seen, answered right
## or wrong, and in which run it last showed up) so each new run starts with
## words you have not seen lately, and words you keep missing come back.

const PATH := "user://progress.cfg"

var _file := ConfigFile.new()


func _init() -> void:
	_file.load(PATH)


func run_count() -> int:
	return _file.get_value("meta", "runs", 0)


func best_wave() -> int:
	return _file.get_value("meta", "best_wave", 0)


func start_run() -> void:
	_file.set_value("meta", "runs", run_count() + 1)
	save()


func finish_run(wave: int) -> bool:
	var is_best := wave > best_wave()
	if is_best:
		_file.set_value("meta", "best_wave", wave)
	save()
	return is_best


func record(word: String, correct: bool) -> void:
	_file.set_value(word, "seen", stat(word, "seen") + 1)
	_file.set_value(word, "right" if correct else "wrong", stat(word, "right" if correct else "wrong") + 1)
	_file.set_value(word, "last_run", run_count())


func stat(word: String, key: String) -> int:
	return _file.get_value(word, key, 0)


## Lower is more worth showing: unseen words first, then words that were
## missed, and anything from the last two runs is pushed back.
func freshness(word: String) -> float:
	var score := float(stat(word, "seen")) * 0.6
	score -= float(stat(word, "wrong")) * 1.2
	if stat(word, "seen") > 0 and run_count() - stat(word, "last_run") <= 2:
		score += 6.0
	return score + randf() * 2.5


## Picks `count` cards from `pool`, freshest first. Removes them from the pool.
func take_fresh(pool: Array[Dictionary], count: int) -> Array[Dictionary]:
	var scored := pool.map(func(card: Dictionary) -> Array: return [freshness(card.word), card])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var picked: Array[Dictionary] = []
	for entry in scored.slice(0, count):
		picked.append(entry[1])
		pool.erase(entry[1])
	return picked


## A word counts as learned after 3 right answers, with more right than wrong.
func is_learned(word: String) -> bool:
	var right := stat(word, "right")
	return right >= 3 and right > stat(word, "wrong")


## Every learned word across all decks, including decks since removed.
func learned_count() -> int:
	var count := 0
	for section in _file.get_sections():
		if section != "meta" and section != "perks" and is_learned(section):
			count += 1
	return count


func perk_level(id: String) -> int:
	return _file.get_value("perks", id, 0)


func add_perk(id: String) -> void:
	_file.set_value("perks", id, perk_level(id) + 1)
	save()


func save() -> void:
	_file.save(PATH)
