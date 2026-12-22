extends "window_script.gd"
func go() -> void:
	var how := OS.get_cmdline_user_args()
	var demo := fresh_demo()
	await wait(0.6)
	if "thumb" in how:
		demo.module.make_screen()._take_thumb()
	if "turn" in how:
		demo.module.make_screen().turn(1)
		await wait(0.6)
	if "tablet" in how:
		demo.show_full(false)
		await wait(0.6)
	print("free")
	demo.queue_free()
	await process_frame
	await process_frame
	print("freed")
