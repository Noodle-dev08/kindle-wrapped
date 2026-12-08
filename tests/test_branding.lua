-- branding.lua feeds every footer and story card, so a typo here ships everywhere.
return function(t)
    local b = dofile(t.root .. "/wrapped.koplugin/branding.lua")

    t.test("instagram handle is bare (no @, no spaces)", function()
        t.ok(type(b.instagram) == "string" and #b.instagram > 0, "instagram missing")
        t.ok(not b.instagram:find("[@%s]"), "instagram must not contain @ or spaces")
    end)

    t.test("github user name is set", function()
        t.ok(type(b.github) == "string" and b.github:match("^[%w%-]+$"), "bad github name")
    end)

    t.test("display_name is a string, possibly empty", function()
        t.eq(type(b.display_name), "string")
    end)

    t.test("project_url is https", function()
        t.ok(b.project_url:match("^https://"), "project_url must be https")
    end)
end
