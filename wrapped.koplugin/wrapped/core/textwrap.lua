--[[--
Greedy word wrapping with an injected width function, so it is testable
without fonts. On the device `measure` is RenderText-based (ui/draw.lua).
--]]

local textwrap = {}

--- Splits `text` into lines no wider than `max_width` (a single word wider
--- than the limit gets its own line). At most `max_lines` lines; the last kept
--- line ends in an ellipsis if text was dropped.
function textwrap.wrap(text, max_width, measure, max_lines)
    local lines, current = {}, nil
    for word in text:gmatch("%S+") do
        local candidate = current and (current .. " " .. word) or word
        if current and measure(candidate) > max_width then
            lines[#lines + 1] = current
            current = word
        else
            current = candidate
        end
    end
    if current then lines[#lines + 1] = current end
    if max_lines and #lines > max_lines then
        local last = lines[max_lines]
        while #last > 1 and measure(last .. "…") > max_width do
            last = last:gsub("%s*[^%s]+$", "")
            if last == "" then break end
        end
        lines[max_lines] = (last ~= "" and last or lines[max_lines]) .. "…"
        for i = #lines, max_lines + 1, -1 do lines[i] = nil end
    end
    return lines
end

return textwrap
