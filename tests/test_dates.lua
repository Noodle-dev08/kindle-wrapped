return function(t)
    local dates = require("wrapped/core/dates")
    local format = require("wrapped/core/format")

    t.test("days_from_civil known anchors", function()
        t.eq(dates.days_from_civil(1970, 1, 1), 0)
        t.eq(dates.days_from_civil(2000, 3, 1), 11017)      -- 30 years incl. 7 leap days + Jan/Feb
        t.eq(dates.days_from_civil(2026, 1, 1), 20454)      -- 56 years * 365 + 14 leap days
        t.eq(dates.days_from_civil(1969, 12, 31), -1)
    end)

    t.test("civil_from_days round-trips across leap years and centuries", function()
        for n = dates.days_from_civil(1899, 12, 1), dates.days_from_civil(2101, 3, 1), 37 do
            local y, m, d = dates.civil_from_days(n)
            t.eq(dates.days_from_civil(y, m, d), n, "day " .. n)
        end
        t.eq({ dates.civil_from_days(dates.days_from_civil(2024, 2, 29)) }, { 2024, 2, 29 })
    end)

    t.test("string conversions", function()
        t.eq(dates.from_day(dates.to_day("2026-03-02")), "2026-03-02")
        t.eq(dates.to_day("2026-03-02") - dates.to_day("2026-02-27"), 3)  -- Feb 2026 has 28 days
        t.eq(dates.to_day("bad"), nil)
        t.eq(dates.to_day("2026-3-2"), nil)
    end)

    t.test("weekday: 0 = Sunday", function()
        t.eq(dates.weekday(0), 4)                            -- 1970-01-01 Thursday
        t.eq(dates.weekday(dates.to_day("2026-01-01")), 4)   -- Thursday
        t.eq(dates.weekday(dates.to_day("2026-12-06")), 0)   -- Sunday
        t.eq(dates.weekday(dates.to_day("2025-01-01")), 3)   -- Wednesday
    end)

    t.test("leap years and lengths", function()
        t.ok(dates.is_leap(2024) and dates.is_leap(2000))
        t.ok(not dates.is_leap(1900) and not dates.is_leap(2026))
        t.eq(dates.days_in_year(2028), 366)
        t.eq(dates.days_in_month(2028, 2), 29)
        t.eq(dates.days_in_month(2026, 2), 28)
        t.eq(dates.day_of_year("2026-12-31"), 365)
        t.eq(dates.day_of_year("2028-12-31"), 366)
    end)

    t.test("format.hm", function()
        t.eq(format.hm(0), "0m")
        t.eq(format.hm(59), "0m")
        t.eq(format.hm(42 * 60 + 30), "42m")
        t.eq(format.hm(18 * 3600 + 24 * 60), "18h 24m")
        t.eq(format.hm(14 * 3600 + 5 * 60 + 59), "14h 05m")
    end)

    t.test("whole hours and days/hours split", function()
        t.eq(format.whole_hours(142 * 3600 + 1799), 142)
        t.eq(format.whole_hours(142 * 3600 + 1800), 143)
        t.eq({ format.days_hours(142) }, { 5, 22 })
        t.eq({ format.days_hours(23) }, { 0, 23 })
    end)

    t.test("hour labels", function()
        t.eq(format.hour_label(0), "12 AM")
        t.eq(format.hour_label(6), "6 AM")
        t.eq(format.hour_label(12), "12 PM")
        t.eq(format.hour_label(23), "11 PM")
    end)

    t.test("dates, months, plurals, percent", function()
        t.eq(format.date_long("2026-03-02"), "March 2")
        t.eq(format.date_short("2026-10-27"), "Oct 27")
        t.eq(format.month_letter(6), "J")
        t.eq(format.plural(1, "book"), "1 book")
        t.eq(format.plural(3, "book"), "3 books")
        t.eq(format.percent(0.6249), "62%")
        t.eq(format.percent(0.625), "63%")
    end)
end
