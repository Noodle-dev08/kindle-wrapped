--[[--
"Save to Kindle": writes the nine e-ink screens as grayscale PNGs to
<koreader>/wrapped/exports/<year>/ (SCREENS.md "9 Share"). UNTESTED ON DEVICE.
The share screen is exported in its "export" form (no QR code, no buttons).
--]]

local Blitbuffer = require("ffi/blitbuffer")
local DataStorage = require("datastorage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local draw = require("wrapped/ui/draw")

local export = {}

local NAMES = { "intro", "hours", "top-book", "streak", "rhythm", "top-5", "authors", "library", "thanks" }

local function mkdirs(path)
    local acc = ""
    for part in path:gmatch("[^/]+") do
        acc = acc .. "/" .. part
        if lfs.attributes(acc, "mode") ~= "directory" then lfs.mkdir(acc) end
    end
end

--- Returns the folder and the number of files written.
function export.run(viewer)
    local year = viewer.data.year or os.date("*t").year
    local dir = DataStorage:getDataDir() .. "/wrapped/exports/" .. year .. (viewer.data.demo and "-demo" or "")
    mkdirs(dir)
    local W, H = viewer.dimen.w, viewer.dimen.h
    local n = 0
    for i, screen in ipairs(viewer.screens) do
        local bb = Blitbuffer.new(W, H, Blitbuffer.TYPE_BB8)
        bb:fill(draw.PAPER)
        local ctx = viewer:context(bb)
        ctx.index, ctx.export = i, true
        local ok, err = pcall(screen.paint, ctx)
        if ok then
            local path = string.format("%s/%02d-%s.png", dir, i, NAMES[i] or ("screen-" .. i))
            local wok, werr = pcall(bb.writePNG, bb, path)
            if wok then n = n + 1 else logger.warn("Wrapped: export write failed", path, werr) end
        else
            logger.warn("Wrapped: export paint failed for screen", i, err)
        end
        bb:free()
    end
    return dir, n
end

return export
