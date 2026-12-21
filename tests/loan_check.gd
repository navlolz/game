extends Node
## Headless check: being broke and locked out is recoverable with the emergency loan.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(3):
		await get_tree().process_frame
	Game.money = 5.0
	Game.locked_out = true
	var got := Game.take_loan()
	var twice := Game.take_loan()          # only one loan at a time
	var money_after := Game.money
	var owed := Game.loan
	# a day with $300 takings repays 20% of it
	Game.today.revenue = 300.0
	var fin: Dictionary = Game.end_day_finances()
	var repaid: float = fin.loan
	# loan survives save/load
	main.save_now()
	Game.loan = 0.0
	Game.load_game()
	var kept := is_equal_approx(Game.loan, owed - repaid)
	# pay off the rest
	Game.money = 10000.0
	var paid := Game.repay_loan()
	print("LOAN got %s twice %s money %.2f owed %.2f repaid %.2f kept %s paid-off %s left %.2f" % [
		got, twice, money_after, owed, repaid, kept, paid, Game.loan])
	var ok := got and not twice and is_equal_approx(money_after, 5.0 + Game.loan_amount()) \
		and is_equal_approx(owed, Game.loan_amount() * 1.15) and repaid >= 60.0 - 0.01 and kept and paid and Game.loan == 0.0
	# a mid-day (auto)save keeps the time of day and today's takings
	Game.minutes = 900.0
	Game.today.revenue = 123.0
	main.save_now(true)
	Game.minutes = 0.0
	Game.today.revenue = 0.0
	Game.load_game()
	var midday := is_equal_approx(Game.minutes, 900.0) and is_equal_approx(float(Game.today.revenue), 123.0) and not Game.store_open
	print("MIDDAY minutes %.0f revenue %.2f open %s" % [Game.minutes, float(Game.today.revenue), Game.store_open])
	ok = ok and midday
	print("LOAN OK" if ok else "LOAN FAIL")
	get_tree().quit(0 if ok else 1)
