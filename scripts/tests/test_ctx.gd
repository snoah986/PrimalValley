class_name TestCtx
extends RefCounted
## Small helper a test uses to record checks. Keeps a list of failures.

var failures: Array[String] = []
var checks := 0
var test_name := ""


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func eq(a: Variant, b: Variant, message: String) -> void:
	checks += 1
	if a != b:
		failures.append("%s (got %s, wanted %s)" % [message, str(a), str(b)])


func near(a: float, b: float, tolerance: float, message: String) -> void:
	checks += 1
	if absf(a - b) > tolerance:
		failures.append("%s (got %f, wanted %f +/- %f)" % [message, a, b, tolerance])


func ok(message: String) -> void:
	check(true, message)
