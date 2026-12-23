## Best scores for the arcade games, kept in user://arcade.cfg.
class_name Scores
extends RefCounted

static var path := "user://arcade.cfg"


static func best(game: String) -> int:
	var cfg := ConfigFile.new()
	cfg.load(path)
	return int(cfg.get_value("best", game, 0))


## Saves `score` if it beats the best; returns whether it did.
static func submit(game: String, score: int) -> bool:
	if score <= best(game):
		return false
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("best", game, score)
	cfg.save(path)
	return true
