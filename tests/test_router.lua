-- Share-server routing: token checks, whitelist, parsing, headers.
return function(t)
    local router = require("wrapped/core/router")

    local TOKEN = "0123456789abcdef01234567"
    local env = {
        token = TOKEN,
        page = function() return "/p/web/index.html" end,
        static = function(name) return "/p/web/" .. name end,
        font = function(name) return "/p/assets/fonts/" .. name end,
        json = function() return '{"year":2026}' end,
        cover = function(key)
            if key == "3170584677ef020bedc48d0abda74be3" then return "/c/" .. key .. ".jpg", "image/jpeg" end
        end,
    }
    local function get(target, method)
        local req = assert(router.parse_request((method or "GET") .. " " .. target .. " HTTP/1.1\r\nHost: x\r\n\r\n"))
        return router.route(req, env)
    end

    t.test("router: parse request line, query and headers", function()
        local req = router.parse_request("GET /cover/ab.jpg?k=t%20x&k=other&flag HTTP/1.1\r\nHost: 192.168.1.5:8080\r\nUser-Agent: Phone\r\n\r\n")
        t.eq(req.method, "GET")
        t.eq(req.path, "/cover/ab.jpg")
        t.eq(req.query, { k = "t x", flag = "" })
        t.eq(req.headers.host, "192.168.1.5:8080")
        t.eq(req.headers["user-agent"], "Phone")
        t.eq({ router.parse_request("nonsense") }, { nil, "bad request line" })
        t.eq({ router.parse_request("GET http://evil/ HTTP/1.1\r\n\r\n") }, { nil, "bad target" })
        t.eq({ router.parse_request(string.rep("x", 20000)) }, { nil, "bad size" })
    end)

    t.test("router: the page and data need the token", function()
        t.eq(get("/?k=" .. TOKEN), { status = 200, mime = router.MIME.html, file = "/p/web/index.html" })
        t.eq(get("/").status, 403)
        t.eq(get("/?k=wrong").status, 403)
        t.eq(get("/?k=" .. TOKEN:sub(1, 23)).status, 403, "prefix of the token")
        t.eq(get("/wrapped.json?k=" .. TOKEN), { status = 200, mime = router.MIME.json, body = '{"year":2026}' })
        t.eq(get("/wrapped.json").status, 403)
    end)

    t.test("router: covers by 32-hex key only, with token", function()
        local key = "3170584677ef020bedc48d0abda74be3"
        t.eq(get("/cover/" .. key .. ".jpg?k=" .. TOKEN), { status = 200, mime = "image/jpeg", file = "/c/" .. key .. ".jpg" })
        t.eq(get("/cover/" .. key:upper() .. ".jpg?k=" .. TOKEN).status, 200, "case-insensitive key")
        t.eq(get("/cover/" .. key .. ".jpg").status, 403)
        t.eq(get("/cover/ffffffffffffffffffffffffffffffff.jpg?k=" .. TOKEN).status, 404, "unknown book")
        t.eq(get("/cover/abc.jpg?k=" .. TOKEN).status, 404, "short key")
        t.eq(get("/cover/../../etc/passwd?k=" .. TOKEN).status, 404, "traversal")
    end)

    t.test("router: static files and fonts are whitelisted", function()
        t.eq(get("/app.js"), { status = 200, mime = router.MIME.js, file = "/p/web/app.js" })
        t.eq(get("/style.css").file, "/p/web/style.css")
        t.eq(get("/fonts/Inter-Bold.ttf"), { status = 200, mime = "font/ttf", file = "/p/assets/fonts/Inter-Bold.ttf" })
        t.eq(get("/fonts/secret.ttf").status, 404)
        t.eq(get("/fonts/../main.lua").status, 404)
        t.eq(get("/web/index.html").status, 404)
        t.eq(get("/main.lua").status, 404)
        t.eq(get("/").status, 403)
    end)

    t.test("router: only GET and HEAD", function()
        t.eq(get("/app.js", "POST").status, 405)
        t.eq(get("/app.js", "HEAD").status, 200)
        t.eq(get("/app.js", "DELETE").status, 405)
    end)

    t.test("router: token compare and generation", function()
        t.ok(router.same("abc", "abc"))
        t.ok(not router.same("abc", "abd"))
        t.ok(not router.same("abc", "abcd"))
        t.ok(not router.same("", ""), "empty token never matches")
        t.ok(not router.same(nil, "abc"))
        t.eq(router.token("\0\1\171\255"), "0001abff")
    end)

    t.test("router: response head", function()
        t.eq(router.head(200, "text/plain", 5),
            "HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\nCache-Control: no-store\r\n" ..
            "X-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nConnection: close\r\n\r\n")
    end)
end
