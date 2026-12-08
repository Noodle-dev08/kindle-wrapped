-- core/archetype.lua: every archetype wins on a crafted input, plus tie-breaks,
-- the runner-up rule and the not-enough-data case.
return function(t)
    local archetype = require("wrapped/core/archetype")

    local HOUR = 3600

    -- 10 reading days, 20 hours total, 40 sessions of 30 minutes, weekdays only, all at
    -- `hour` (default 9 AM, which is in no time-of-day range). Override fields as needed.
    local function input(over)
        over = over or {}
        local total = over.total_seconds or 20 * HOUR
        local hourly = {}
        for h = 1, 24 do hourly[h] = 0 end
        for h, share in pairs(over.hours or { [9] = 1 }) do hourly[h + 1] = total * share end
        local sessions = {}
        for i = 1, over.sessions or 40 do sessions[i] = (over.session_minutes or 30) * 60 end
        local day_seconds = over.day_seconds
        if not day_seconds then
            day_seconds = {}
            for i = 1, 10 do day_seconds[i] = total / 10 end
        end
        return {
            total_seconds = total,
            days_read = over.days_read or #day_seconds,
            days_in_window = over.days_in_window or 365,
            hourly = hourly,
            weekday = over.weekday or { 0, total, 0, 0, 0, 0, 0 },
            peak_hour = over.peak_hour or 9,
            session_seconds = sessions,
            longest_session = over.longest or 3 * HOUR + 5 * 60,
            day_seconds = day_seconds,
        }
    end

    t.test("baseline input wins nothing strongly", function()
        local s = archetype.strengths(input())
        t.eq(s.night_owl, 0)
        t.eq(s.marathon, 0.5)                  -- 30-minute median / 60
        t.near(s.binge, 0.1 / 0.5, 1e-9)      -- 1 of 10 equal days = 10% of the time
        t.near(s.clockwork, 10 / 365 / 0.8, 1e-9)
        t.eq(s.snack, 0)                       -- only 40 sessions; Snack needs 50
    end)

    t.test("hour_share wraps past midnight, end hour excluded", function()
        local h = {}
        for i = 1, 24 do h[i] = 0 end
        h[23], h[24], h[1], h[2], h[3] = 1, 1, 1, 1, 1   -- 22, 23, 0, 1, 2 o'clock
        t.near(archetype.hour_share(h, 22, 2, 5), 4 / 5, 1e-12)
        t.eq(archetype.hour_share(h, 22, 2, 0), 0)
    end)

    t.test("top_days_share uses ceil(10%) of days", function()
        t.eq({ archetype.top_days_share({ 10, 10, 10, 10, 10, 10, 10, 10, 10, 10 }, 0.1) }, { 0.1, 1 })
        local share, k = archetype.top_days_share({ 50, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10 }, 0.1)
        t.eq(k, 2)                             -- 11 days -> ceil(1.1) = 2
        t.near(share, 60 / 150, 1e-12)
        t.eq({ archetype.top_days_share({}, 0.1) }, { 0, 0 })
    end)

    local cases = {
        { "night_owl", { hours = { [23] = 1 }, peak_hour = 23 },
          "100% of your reading happened between 10 PM and 2 AM. Your peak hour was 11 PM." },
        { "early_bird", { hours = { [5] = 0.8, [9] = 0.2 }, peak_hour = 5 },
          "80% of your reading happened between 4 AM and 8 AM. Your peak hour was 5 AM." },
        { "lunch_break", { hours = { [12] = 1 }, peak_hour = 12 },
          "100% of your reading happened between 11 AM and 2 PM. Your peak hour was 12 PM." },
        { "marathon", { session_minutes = 90, sessions = 13 },
          "Your typical session lasted 90 minutes, and your longest ran 3h 05m." },
        { "snack", { session_minutes = 5, sessions = 240 },
          "You read in 240 short sessions, typically 5 minutes each." },
        { "clockwork", { days_read = 300, day_seconds = nil },
          "You read on 300 of 365 days. Your peak hour was 9 AM." },
        { "weekend_warrior", { weekday = { 20 * HOUR * 0.5, 0, 0, 0, 0, 0, 20 * HOUR * 0.5 } },
          "100% of your reading happened on Saturdays and Sundays." },
        { "binge", { day_seconds = { 70000, 200, 200, 200, 200, 200, 200, 200, 200, 200 },
                     total_seconds = 71800 },
          "97% of your reading happened on your busiest 1 day." },
    }
    for _, c in ipairs(cases) do
        t.test("archetype wins: " .. c[1], function()
            local r = archetype.evaluate(input(c[2]))
            t.eq(r.key, c[1])
            t.eq(r.name, archetype.NAMES[c[1]])
            t.eq(r.detail, c[3])
            t.ok(r.strength > 0 and r.strength <= 1, "strength in (0, 1]")
        end)
    end

    t.test("all strengths clamp to [0, 1]", function()
        local s = archetype.strengths(input({ hours = { [23] = 1 }, session_minutes = 600, days_read = 400 }))
        for key, v in pairs(s) do t.ok(v >= 0 and v <= 1, key .. " = " .. v) end
    end)

    t.test("snack needs at least 50 sessions", function()
        t.eq(archetype.strengths(input({ session_minutes = 5, sessions = 49 })).snack, 0)
        t.eq(archetype.strengths(input({ session_minutes = 5, sessions = 50 })).snack, 1)
    end)

    t.test("tie goes to the earlier archetype in PRIORITY, runner-up reported", function()
        -- night 50% / 0.5 = 1.0 and early 40% / 0.4 = 1.0
        local r = archetype.evaluate(input({ hours = { [23] = 0.5, [5] = 0.4, [9] = 0.1 } }))
        t.eq(r.key, "night_owl")
        t.eq(r.runner_up, "Early Bird")
        t.eq(r.runner_up_strength, 1)
    end)

    t.test("runner-up hidden at or below 0.6", function()
        -- night 100%; weekend share 0.3 / 0.6 = 0.5
        local r = archetype.evaluate(input({ hours = { [23] = 1 },
            weekday = { 20 * HOUR * 0.3, 20 * HOUR * 0.7, 0, 0, 0, 0, 0 } }))
        t.eq(r.key, "night_owl")
        t.eq(r.runner_up, nil)
        -- weekend share 0.45 / 0.6 = 0.75 -> shown
        r = archetype.evaluate(input({ hours = { [23] = 1 },
            weekday = { 20 * HOUR * 0.45, 20 * HOUR * 0.55, 0, 0, 0, 0, 0 } }))
        t.eq(r.runner_up, "Weekend Warrior")
        t.near(r.runner_up_strength, 0.75, 1e-9)
    end)

    t.test("not enough data: under 5 hours or under 10 days", function()
        local r = archetype.evaluate(input({ total_seconds = 5 * HOUR - 1 }))
        t.eq(r.key, "getting_started")
        t.eq(r.name, "Just Getting Started")
        t.eq(r.strength, 0)
        t.eq(archetype.evaluate(input({ days_read = 9, day_seconds = { 1, 1, 1, 1, 1, 1, 1, 1, 1 } })).key,
            "getting_started")
        t.eq(archetype.evaluate(input({ total_seconds = 5 * HOUR })).key ~= "getting_started", true)
    end)
end
