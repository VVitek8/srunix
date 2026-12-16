-- Srunix.Net - small networking helpers on top of CC:Tweaked's http API.
-- v0.5: blocking helpers with timeout, readable errors and URL encoding.
-- (async requests, websockets and the rednet gateway arrive in v0.8)
local Net = {}

function Net.urlEncode(s)
    s = tostring(s or "")
    return (s:gsub("[^%w%-_%.~]", function(c)
        return string.format("%%%02X", c:byte())
    end))
end

function Net.available()
    return http ~= nil
end

-- Returns true, or false + reason
function Net.check(url)
    if not http then return false, "HTTP API is disabled on this server" end
    local ok, a, b = pcall(http.checkURL, url)
    if not ok then return false, tostring(a) end
    if a then return true end
    return false, tostring(b or "URL is blocked by the server's http rules")
end

-- opts: headers = {}, timeout = seconds (default 15), binary = bool,
--       method = "GET"|"POST"..., body = string
-- Returns body, status  on success
--      or nil, status|nil, errorMessage [, errorPageBody]
function Net.request(url, opts)
    opts = opts or {}
    local ok, why = Net.check(url)
    if not ok then return nil, nil, why end

    local headers = { ["User-Agent"] = "Srunix/" .. tostring((_G.Srunix or {}).version or "?") .. " (CC:Tweaked)" }
    for k, v in pairs(opts.headers or {}) do headers[k] = v end

    local started, err = http.request({
        url = url,
        headers = headers,
        binary = opts.binary and true or false,
        method = opts.method,
        body = opts.body,
    })
    if started == false then return nil, nil, tostring(err) end

    local timer = os.startTimer(opts.timeout or 15)
    while true do
        local ev, a, b, c = os.pullEventRaw()
        if ev == "http_success" and a == url then
            os.cancelTimer(timer)
            local body = b.readAll()
            local status = b.getResponseCode and b.getResponseCode() or 200
            b.close()
            return body, status
        elseif ev == "http_failure" and a == url then
            os.cancelTimer(timer)
            local status, body
            if c then
                status = c.getResponseCode and c.getResponseCode() or nil
                body = c.readAll()
                c.close()
            end
            -- the error page (if any) is returned as 4th value, never as the body
            return nil, status, tostring(b or "request failed"), body
        elseif ev == "timer" and a == timer then
            return nil, nil, "timeout"
        elseif ev == "terminate" then
            os.cancelTimer(timer)
            error("Terminated", 0)
        end
    end
end

function Net.get(url, opts)
    return Net.request(url, opts)
end

function Net.json(text)
    if not text then return nil end
    if textutils and textutils.unserialiseJSON then
        return textutils.unserialiseJSON(text)
    end
    return nil
end

return Net
