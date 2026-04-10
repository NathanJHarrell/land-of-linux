@tool
extends SceneTree
## Runner script for module validation.
## Usage: godot4 --headless --script res://scripts/tools/validate_modules.gd

const Validator = preload("res://scripts/tools/module_validator.gd")


func _init() -> void:
	_run_validation()
	quit()


func _run_validation() -> void:
	print("=== Land of Linux Module Validator ===")
	print("")

	var results: Dictionary = Validator.validate_all_modules()

	if results.has("_error"):
		print("FATAL: %s" % str(results.get("_error")))
		return

	var total_modules: int = results.size()
	var valid_count: int = 0
	var error_count: int = 0
	var warning_count: int = 0

	var module_names: Array = results.keys()
	module_names.sort()

	for module_name: Variant in module_names:
		var result: Dictionary = results[module_name] as Dictionary
		var is_valid: bool = result.get("valid", false) as bool
		var errors: Array = result.get("errors", []) as Array
		var warnings: Array = result.get("warnings", []) as Array

		if is_valid:
			valid_count += 1

		error_count += errors.size()
		warning_count += warnings.size()

		var status: String = "PASS" if is_valid else "FAIL"
		print("--- %s [%s] ---" % [module_name, status])

		if errors.size() > 0:
			for err: Variant in errors:
				print("  ERROR: %s" % str(err))

		if warnings.size() > 0:
			for warn: Variant in warnings:
				print("  WARN:  %s" % str(warn))

		if errors.size() == 0 and warnings.size() == 0:
			print("  No issues found.")

		print("")

	print("=== Summary ===")
	print("Modules scanned: %d" % total_modules)
	print("Passed: %d" % valid_count)
	print("Failed: %d" % (total_modules - valid_count))
	print("Total errors: %d" % error_count)
	print("Total warnings: %d" % warning_count)
	print("================")
