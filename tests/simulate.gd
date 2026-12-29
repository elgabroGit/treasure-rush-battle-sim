## Statistiche IA contro IA sui mazzi salvati.
## godot --headless --path . --script res://tests/simulate.gd -- [partite] [traguardo] [token]
extends SceneTree

const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var games := int(args[0]) if args.size() > 0 else 200
	var rules := {}
	if args.size() > 1: rules.goal = int(args[1])
	if args.size() > 2: rules.tokens = int(args[2])
	var decks := DB.all_decks()
	for a in decks:
		for b in decks:
			var w := {0: 0, 1: 0, -1: 0}
			var turns := 0
			for g in games:
				var d := Duel.new(decks[a], decks[b], rules, g)
				d.agents = [AI.new(), AI.new()]
				w[await d.run()] += 1
				turns += d.turn
			print("%-28s vs %-28s  %3d%% / %3d%%  patte %2d%%  turni medi %.1f" % [a, b,
				100 * w[0] / games, 100 * w[1] / games, 100 * w[-1] / games, float(turns) / games])
	quit()
