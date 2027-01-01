extends RefCounted
class_name GameCalendar
## Pure calendar helpers shared by career/UI code.
## Guards invalid month/day inputs by clamping so callers never see out-of-range dates.


static func clamp_month(month: int) -> int:
	return clampi(month, 1, 12)


static func days_in_month(month: int, year: int) -> int:
	var safe_year: int = year if year != 0 else 1
	var safe_month: int = clamp_month(month)
	if safe_month == 2:
		var leap: bool = (safe_year % 4 == 0 and safe_year % 100 != 0) or (safe_year % 400 == 0)
		return 29 if leap else 28
	if safe_month in [4, 6, 9, 11]:
		return 30
	return 31


static func clamp_day(day: int, month: int, year: int) -> int:
	var max_day: int = days_in_month(month, year)
	return clampi(day, 1, max_day)


static func normalize_date(year: int, month: int, day: int) -> Dictionary:
	var safe_year: int = year if year != 0 else 1
	var safe_month: int = clamp_month(month)
	var safe_day: int = clamp_day(day, safe_month, safe_year)
	return {"year": safe_year, "month": safe_month, "day": safe_day}


static func advance_days(year: int, month: int, day: int, n: int) -> Dictionary:
	var date: Dictionary = normalize_date(year, month, day)
	var y: int = int(date["year"])
	var m: int = int(date["month"])
	var d: int = int(date["day"]) + maxi(0, n)
	while d > days_in_month(m, y):
		d -= days_in_month(m, y)
		m += 1
		if m > 12:
			m = 1
			y += 1
	return {"year": y, "month": m, "day": d}
