## Base class for smoke tests - a deliberately tiny framework.
##
## Write a file [code]tests/test_<topic>.gd[/code] that [code]extends TestCase[/code]
## and add methods named [code]test_<something>()[/code]. The runner
## (tools/run_tests.sh) calls each one with a fresh new-game GameState and
## autosave disabled. Use the assert_* helpers; a test passes if none fail.
## Tests may [code]await[/code] (e.g. a frame) - the runner waits for them.
class_name TestCase
extends RefCounted

## Failure messages recorded during the current test (cleared by the runner).
var failures: PackedStringArray = []


## Override for per-test setup (runs after GameState is reset).
func before_each() -> void:
	pass


## Override for per-test cleanup.
func after_each() -> void:
	pass


## Fails the test with [param message] unless [param condition] is true.
func assert_true(condition: bool, message: String = "expected true") -> void:
	if not condition:
		failures.append(message)


## Fails the test unless [param condition] is false.
func assert_false(condition: bool, message: String = "expected false") -> void:
	assert_true(not condition, message)


## Fails the test unless [param actual] == [param expected].
func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%sexpected %s but got %s" % [message + ": " if message else "", var_to_str(expected), var_to_str(actual)])
