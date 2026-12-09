-- Every Lua file of the plugin must at least compile. The KOReader-only modules
-- (ui/, share/, main.lua) cannot run here, so this is their first line of defense.
-- Also checks they only use globals KOReader actually provides.
return function(t)
    local p = io.popen('find "' .. t.root .. '/wrapped.koplugin" -name "*.lua" | sort')
    if not p then return end
    local files = {}
    for line in p:lines() do files[#files + 1] = line end
    p:close()

    t.test("syntax: all " .. #files .. " plugin files compile", function()
        t.ok(#files >= 20, "found the plugin files")
        for _, f in ipairs(files) do
            local fn, err = loadfile(f)
            t.ok(fn ~= nil, err)
        end
    end)

    -- A string escape mangled by a tool once turned "\194\160" (no-break space) into a
    -- raw control byte plus "94p", which compiled fine and showed junk on screen.
    t.test("syntax: no raw control bytes in plugin source (write escapes instead)", function()
        local web = io.popen('find "' .. t.root .. '/wrapped.koplugin/web" -type f | sort')
        local all = {}
        for _, f in ipairs(files) do all[#all + 1] = f end
        if web then for line in web:lines() do all[#all + 1] = line end web:close() end
        for _, f in ipairs(all) do
            local h = assert(io.open(f, "rb"))
            local s = h:read("*a")
            h:close()
            local at = s:find("[%z\1-\8\11\12\14-\31]")
            t.ok(at == nil, f .. ": control byte at offset " .. tostring(at))
        end
    end)

    -- Globals a plugin file may read: Lua's own plus KOReader's G_reader_settings.
    local ALLOWED = {
        G_reader_settings = true, G_defaults = true,
    }
    for k in pairs(_G) do ALLOWED[k] = true end

    t.test("syntax: no accidental globals (luac -l listing)", function()
        for _, f in ipairs(files) do
            local listing = io.popen('luajit -bl "' .. f .. '" 2>&1')
            if not listing then return end
            for line in listing:lines() do
                -- LuaJIT bytecode: GGET/GSET name the global in a quoted constant
                local op, name = line:match("%s(G[GS]ET)%s.-;%s*\"([^\"]+)\"")
                if op == "GSET" then
                    error(f .. ": assigns global '" .. name .. "'")
                elseif op == "GGET" and not ALLOWED[name] then
                    error(f .. ": reads undefined global '" .. name .. "'")
                end
            end
            listing:close()
        end
    end)
end
