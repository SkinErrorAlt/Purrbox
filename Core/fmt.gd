extends RefCounted

const PRECISIONS := ["whole", "one", "two"]
const ROUNDINGS := ["nearest", "up", "down", "cut"]


static func places(precision: String) -> int:
	var i := PRECISIONS.find(precision)
	return i if i >= 0 else 0


static func apply(v: float, precision: String, rounding: String) -> float:
	var p := places(precision)
	var scale := pow(10.0, p)
	var scaled := v * scale
	var out := 0.0
	match rounding:
		"up":
			out = ceil(scaled)
		"down":
			out = floor(scaled)
		"cut":
			out = floor(scaled) if scaled >= 0.0 else ceil(scaled)
		_:
			out = round(scaled)
	return out / scale


static func with_style(v: float, precision: String, rounding: String) -> String:
	var p := places(precision)
	return ("%." + str(p) + "f") % apply(v, precision, rounding)


static func number(v: float) -> String:
	return with_style(v, current_precision(), current_rounding())


static func scoped(v: float, where: String) -> String:
	return with_style(v, current_precision(where), current_rounding(where))


static func current_precision(where: String = "") -> String:
	if where != "":
		var own := str(Cfg.get_value("value.precision:" + where, ""))
		if PRECISIONS.has(own):
			return own
	var app := str(Cfg.get_value("value.precision", "two"))
	return app if PRECISIONS.has(app) else "two"


static func current_rounding(where: String = "") -> String:
	if where != "":
		var own := str(Cfg.get_value("value.rounding:" + where, ""))
		if ROUNDINGS.has(own):
			return own
	var app := str(Cfg.get_value("value.rounding", "nearest"))
	return app if ROUNDINGS.has(app) else "nearest"


static func set_precision(precision: String, where: String = "") -> bool:
	if not PRECISIONS.has(precision):
		return false
	Cfg.set_value("value.precision" + (":" + where if where != "" else ""), precision)
	return true


static func set_rounding(rounding: String, where: String = "") -> bool:
	if not ROUNDINGS.has(rounding):
		return false
	Cfg.set_value("value.rounding" + (":" + where if where != "" else ""), rounding)
	return true


static func precision_label(precision: String) -> String:
	match precision:
		"whole":
			return "#"
		"one":
			return "#.#"
		"two":
			return "#.##"
	return "#"


static func rounding_label(rounding: String) -> String:
	match rounding:
		"up":
			return "round up"
		"down":
			return "round down"
		"cut":
			return "cut where it is"
	return "nearest"
