extends "res://Tests/test_case.gd"

const Fmt := preload("res://Core/fmt.gd")


func teardown() -> void:
	for k: String in Cfg.keys_under("value."):
		Cfg.erase(k)


func test_precision_places() -> void:
	eq(Fmt.places("whole"), 0, "whole is no decimals")
	eq(Fmt.places("one"), 1, "one decimal")
	eq(Fmt.places("two"), 2, "two decimals")
	eq(Fmt.places("nonsense"), 0, "an unknown precision is whole, not a crash")


func test_nearest() -> void:
	eq(Fmt.with_style(8.2571, "whole", "nearest"), "8", "8.2571 to a whole number")
	eq(Fmt.with_style(8.6571, "whole", "nearest"), "9", "8.6571 rounds up to 9")
	eq(Fmt.with_style(8.2571, "one", "nearest"), "8.3", "one decimal rounds")
	eq(Fmt.with_style(8.2571, "two", "nearest"), "8.26", "two decimals round")


func test_up_always_goes_up() -> void:
	eq(Fmt.with_style(8.2001, "whole", "up"), "9", "anything above 8 becomes 9")
	eq(Fmt.with_style(8.2001, "one", "up"), "8.3", "and at one decimal, 8.3")
	eq(Fmt.with_style(8.0, "whole", "up"), "8", "an exact value does not creep up")


func test_down_always_goes_down() -> void:
	eq(Fmt.with_style(8.9999, "whole", "down"), "8", "anything below 9 stays 8")
	eq(Fmt.with_style(8.9999, "one", "down"), "8.9", "and at one decimal, 8.9")


func test_cut_truncates_toward_zero() -> void:
	eq(Fmt.with_style(8.9999, "two", "cut"), "8.99", "cutting keeps what is there")
	eq(Fmt.with_style(8.9999, "whole", "cut"), "8", "and at whole numbers, 8")
	eq(Fmt.with_style(-8.9999, "one", "cut"), "-8.9", "a negative cuts toward zero")
	eq(Fmt.with_style(-8.9999, "one", "down"), "-9.0", "where rounding down goes away from zero")


func test_the_difference_between_cut_and_down_is_visible() -> void:
	ne(Fmt.with_style(-1.25, "one", "cut"), Fmt.with_style(-1.25, "one", "down"),
		"cut and down are not the same thing on a negative, which is the point of both existing")


func test_app_wide_setting_is_used() -> void:
	Fmt.set_precision("whole")
	Fmt.set_rounding("up")
	eq(Fmt.number(8.01), "9", "the app wide choice is applied")
	Fmt.set_precision("two")
	Fmt.set_rounding("cut")
	eq(Fmt.number(8.9999), "8.99", "and changing it takes effect")


func test_a_place_can_override_the_app() -> void:
	Fmt.set_precision("whole")
	Fmt.set_rounding("nearest")
	eq(Fmt.scoped(8.6, "ratings"), "9", "with no override, a place follows the app")
	Fmt.set_precision("two", "ratings")
	eq(Fmt.scoped(8.6, "ratings"), "8.60", "an override wins for that place")
	eq(Fmt.number(8.6), "9", "and does not leak into the app wide value")


func test_bad_values_are_refused() -> void:
	Fmt.set_precision("two")
	no(Fmt.set_precision("seventeen"), "an unknown precision is refused")
	eq(Fmt.current_precision(), "two", "and the good one stays")
	no(Fmt.set_rounding("sideways"), "an unknown rounding is refused")


func test_a_saved_value_that_is_no_longer_valid_falls_back() -> void:
	Cfg.set_value("value.precision", "a_precision_that_was_removed")
	eq(Fmt.current_precision(), "two", "an answer the app no longer offers falls back")


func test_labels_read_as_the_shapes_they_are() -> void:
	eq(Fmt.precision_label("whole"), "#", "whole reads as a hash")
	eq(Fmt.precision_label("one"), "#.#", "one decimal reads as one place")
	eq(Fmt.precision_label("two"), "#.##", "two decimals read as two places")
	has(Fmt.rounding_label("cut"), "cut", "cut says cut")
