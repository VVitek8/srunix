-- /srunix/bin/magic.lua
local Srunix = _G.Srunix
local SB = Srunix.SB
local args = Srunix.args or {}

local function fail(msg) SB.addLine(msg, colors.red) end
local function ok(msg) SB.addLine(msg, colors.lime) end

local startNum = tonumber(args[1])
local targetNum = tonumber(args[2])
local maxDepth = tonumber(args[3]) or 8

if not startNum or not targetNum then
    fail("Usage: magic <start> <target> [max_depth]")
    fail("Example: magic 10 5")
    return
end

-- Limits to prevent the BFS from freezing
local MIN_VAL = -100000
local MAX_VAL = 1000000
local MAX_NODES = 50000

-- ============================================================
-- HELPER FUNCTIONS
-- ============================================================
local function digits(n)
    local t = {}
    n = math.abs(n)
    if n == 0 then return {0} end
    while n > 0 do
        table.insert(t, 1, n % 10)
        n = math.floor(n / 10)
    end
    return t
end

local function fromDigits(t)
    local n = 0
    for _, d in ipairs(t) do n = n * 10 + d end
    return n
end

local function sumDigits(n)
    local s = 0
    for _, d in ipairs(digits(n)) do s = s + d end
    return s
end

local function countDigits(n)
    return #digits(n)
end

local function productDigits(n)
    local p = 1
    for _, d in ipairs(digits(n)) do p = p * d end
    return p
end

local function reverseDigits(n)
    if n < 0 then return nil end
    local t = digits(n)
    local rev = {}
    for i = #t, 1, -1 do table.insert(rev, t[i]) end
    return fromDigits(rev)
end

local function sortDigits(n, ascending)
    if n < 0 then return nil end
    local t = digits(n)
    table.sort(t, function(a,b) 
        if ascending then return a < b else return a > b end
    end)
    return fromDigits(t)
end

local function countDivisors(n)
    if n <= 0 then return nil end
    local count = 0
    for i = 1, math.floor(math.sqrt(n)) do
        if n % i == 0 then
            if n / i == i then count = count + 1
            else count = count + 2 end
        end
    end
    return count
end

local function sumDivisors(n)
    if n <= 0 then return nil end
    local sum = 0
    for i = 1, math.floor(math.sqrt(n)) do
        if n % i == 0 then
            sum = sum + i
            if i ~= n / i then sum = sum + (n / i) end
        end
    end
    return sum
end

-- ============================================================
-- OPERATIONS LIST (ONLY DIGIT-BASED AND INTRINSIC PROPERTIES)
-- ============================================================
local ops = {
    -- 1. Using digits to change the number itself
    function(n) if n >= 0 then return n + sumDigits(n), "add sum of digits" end end,
    function(n) if n >= 0 then return n - sumDigits(n), "subtract sum of digits" end end,
    function(n) if n >= 0 then return n * countDigits(n), "multiply by digit count" end end,
    function(n) 
        if n >= 0 then 
            local c = countDigits(n)
            if c > 0 and n % c == 0 then return n / c, "divide by digit count" end 
        end 
    end,
    function(n) if n >= 0 then return n + productDigits(n), "add product of digits" end end,
    function(n) if n >= 0 then return n - productDigits(n), "subtract product of digits" end end,

    -- 2. Pure digit extraction and transformation
    function(n) if n >= 0 then return sumDigits(n), "sum of digits" end end,
    function(n) if n >= 0 then return countDigits(n), "count digits" end end,
    function(n) if n >= 0 then return productDigits(n), "product of digits" end end,
    function(n) if n >= 0 then return reverseDigits(n), "reverse digits" end end,
    function(n) if n >= 0 then return sortDigits(n, true), "sort digits ascending" end end,
    function(n) if n >= 0 then return sortDigits(n, false), "sort digits descending" end end,

    -- 3. Extracting specific digits
    function(n) if n >= 10 then return math.floor(n / 10), "drop last digit" end end,
    function(n) if n >= 0 then return n % 10, "last digit" end end,
    function(n) if n >= 10 then 
        local s = tostring(n)
        return tonumber(s:sub(1,1)), "first digit" 
    end end,
    
    -- 4. Combining first and last digits
    function(n) if n >= 10 then
        local s = tostring(n)
        local f = tonumber(s:sub(1,1))
        local l = tonumber(s:sub(-1))
        return f + l, "add first and last digit"
    end end,
    function(n) if n >= 10 then
        local s = tostring(n)
        local f = tonumber(s:sub(1,1))
        local l = tonumber(s:sub(-1))
        return math.abs(f - l), "difference of first and last digit"
    end end,

    -- 5. Max and Min digits
    function(n) if n >= 0 then
        local max = 0
        for _, d in ipairs(digits(n)) do if d > max then max = d end end
        return max, "max digit"
    end end,
    function(n) if n >= 0 then
        local min = 9
        for _, d in ipairs(digits(n)) do if d < min then min = d end end
        return min, "min digit"
    end end,
    function(n) if n >= 0 then
        local max, min = 0, 9
        for _, d in ipairs(digits(n)) do 
            if d > max then max = d end
            if d < min then min = d end
        end
        return max - min, "max digit minus min digit"
    end end,

    -- 6. Mathematical properties
    function(n) if n > 0 then return countDivisors(n), "number of divisors" end end,
    function(n) if n > 0 then return sumDivisors(n), "sum of divisors" end end,
}

-- ============================================================
-- PATHFINDING (BFS)
-- ============================================================
local function bfs(start, target, depth)
    local queue = {{val = start, path = {}}}
    local visited = {[start] = true}
    local head = 1
    local nodes = 0

    while head <= #queue do
        local node = queue[head]
        head = head + 1
        nodes = nodes + 1
        if nodes > MAX_NODES then break end

        if node.val == target then return node.path end
        if #node.path >= depth then goto continue end

        for i, op in ipairs(ops) do
            local newVal, desc = op(node.val)
            if newVal and newVal == math.floor(newVal) and newVal >= MIN_VAL and newVal <= MAX_VAL then
                if not visited[newVal] then
                    visited[newVal] = true
                    local newPath = {}
                    for _, step in ipairs(node.path) do table.insert(newPath, step) end
                    table.insert(newPath, {from = node.val, to = newVal, desc = desc})
                    table.insert(queue, {val = newVal, path = newPath})
                end
            end
        end
        ::continue::
    end
    return nil
end

-- ============================================================
-- EXECUTION & OUTPUT
-- ============================================================
ok("Searching path from " .. startNum .. " to " .. targetNum .. "...")
local path = bfs(startNum, targetNum, maxDepth)

if path then
    SB.addLine("")
    ok("Path found in " .. #path .. " steps:")
    SB.addLine("")
    local cur = startNum
    for i, step in ipairs(path) do
        SB.addLine(string.format("%2d) %d -> %d (%s)", i, cur, step.to, step.desc), colors.yellow)
        cur = step.to
    end
    SB.addLine("")
else
    fail("Could not find a path in " .. maxDepth .. " steps.")
    fail("Try increasing depth: magic " .. startNum .. " " .. targetNum .. " " .. (maxDepth + 2))
end