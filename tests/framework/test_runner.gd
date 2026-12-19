## Headless smoke-test runner. Run through tools/run_tests.sh.
##
## Finds every [code]res://tests/test_*.gd[/code], runs each [code]test_*[/code]
## method on a fresh instance, prints PASS/FAIL lines and quits with exit code
## 0 (all passed) or 1. Runs as a scene so the autoloads exist exactly as in
## the game. The player's real save is never touched: saves are redirected to
## a scratch file that is deleted afterwards.
##
## Optional filter: [code]tools/run_tests.sh economy[/code] runs only files
## whose name contains "economy".
extends Node

## Folder scanned for test files.
const TESTS_DIR: String = "res://tests/"

## Scratch save file used while tests run.
const TEST_SAVE_PATH: String = "user://test_save.json"

## Prefix marking test files and test methods.
const TEST_PREFIX: String = "test_"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE_PATH
	SaveManager.autosave_enabled = false
	_run_all.call_deferred()


func _run_all() -> void:
	var filter: String = _filter_from_command_line()
	for file_name: String in _test_files():
		if filter.is_empty() or file_name.contains(filter):
			await _run_file(TESTS_DIR + file_name)
	SaveManager.delete_save()
	print("\n%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_files() -> PackedStringArray:
	var files: PackedStringArray = []
	for file_name: String in DirAccess.get_files_at(TESTS_DIR):
		if file_name.begins_with(TEST_PREFIX) and file_name.ends_with(".gd"):
			files.append(file_name)
	files.sort()
	return files


func _run_file(path: String) -> void:
	var script: GDScript = load(path)
	if script == null or not script.can_instantiate():
		_record(path, "(load)", ["script failed to load - see errors above"])
		return
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with(TEST_PREFIX):
			await _run_test(script, path, method_name)


func _run_test(script: GDScript, path: String, method_name: String) -> void:
	GameState.reset_to_new_game()
	var test: TestCase = script.new()
	test.before_each()
	await test.call(method_name)
	test.after_each()
	_record(path, method_name, test.failures)


func _record(path: String, method_name: String, failures: PackedStringArray) -> void:
	var label: String = "%s::%s" % [path.get_file(), method_name]
	if failures.is_empty():
		_passed += 1
		print("PASS  ", label)
	else:
		_failed += 1
		print("FAIL  ", label)
		for failure: String in failures:
			print("        - ", failure)


func _filter_from_command_line() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return args[0] if args.size() > 0 else ""
