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

-- Limits to prevent the BFS from freezing the game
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

local function factorial(n)
    if n < 0 or n > 10 then return nil end
    local r = 1
    for i = 2, n do r = r * i end
    return r
end

local function fib(n)
    if n < 0 or n > 20 then return nil end
    local a, b = 0, 1
    for i = 2, n do a, b = b, a + b end
    return b
end

local function isPrime(n)
    if n < 2 then return false end
    for i = 2, math.floor(math.sqrt(n)) do
        if n % i == 0 then return false end
    end
    return true
end

local function nextPrime(n)
    if n < 0 then return nil end
    local i = n + 1
    while true do
        if isPrime(i) then return i end
        i = i + 1
    end
end

local function prevPrime(n)
    if n < 2 then return nil end
    local i = n - 1
    while i >= 2 do
        if isPrime(i) then return i end
        i = i - 1
    end
    return nil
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

local function toBinary(n)
    if n < 0 or n > 65535 then return nil end
    local s = ""
    repeat
        s = tostring(n % 2) .. s
        n = math.floor(n / 2)
    until n == 0
    return s
end

local function fromBinary(s)
    if not s then return nil end
    local n = 0
    for i = 1, #s do
        if s:sub(i,i) == "1" then n = n + 2^(#s - i) end
    end
    return n
end

-- ============================================================
-- OPERATIONS LIST (ALL METHODS)
-- ============================================================
local ops = {
    -- Basic Arithmetic
    function(n) return n + 1, "add 1" end,
    function(n) return n - 1, "subtract 1" end,
    function(n) return n * 2, "multiply by 2" end,
    function(n) if n % 2 == 0 then return n / 2, "divide by 2" end end,
    function(n) return n + 2, "add 2" end,
    function(n) return n - 2, "subtract 2" end,
    function(n) return n * 3, "multiply by 3" end,
    function(n) if n % 3 == 0 then return n / 3, "divide by 3" end end,
    function(n) return n + 10, "add 10" end,
    function(n) return n - 10, "subtract 10" end,
    function(n) return n * 10, "multiply by 10" end,
    function(n) if n % 10 == 0 then return n / 10, "divide by 10" end end,

    -- Powers and Roots
    function(n) if math.abs(n) <= 1000 then return n * n, "square" end end,
    function(n) if math.abs(n) <= 100 then return n * n * n, "cube" end end,
    function(n) if n >= 0 then local r = math.floor(math.sqrt(n)+0.5) if r*r == n then return r, "square root" end end end,
    
    -- Digit Manipulation
    function(n) if n >= 0 then return sumDigits(n), "sum of digits" end end,
    function(n) if n >= 0 then return countDigits(n), "count digits" end end,
    function(n) if n >= 0 then return productDigits(n), "product of digits" end end,
    function(n) if n >= 0 then return reverseDigits(n), "reverse digits" end end,
    function(n) if n >= 0 then return sortDigits(n, true), "sort digits ascending" end end,
    function(n) if n >= 0 then return sortDigits(n, false), "sort digits descending" end end,
    function(n) if n >= 10 then return math.floor(n / 10), "drop last digit" end end,
    function(n) if n >= 10 then return n % 10, "last digit" end end,
    function(n) if n >= 0 then return n * 10, "append zero" end end,
    
    -- Mathematical Functions
    function(n) if n >= 0 then return factorial(n), "factorial" end end,
    function(n) if n >= 0 then return fib(n), "Fibonacci number" end end,
    function(n) if n > 0 then return nextPrime(n), "next prime" end end,
    function(n) if n > 2 then return prevPrime(n), "previous prime" end end,
    function(n) if n > 0 then return countDivisors(n), "number of divisors" end end,
    function(n) if n > 0 then return sumDivisors(n), "sum of divisors" end end,
    
    -- Weird and Non-standard
    function(n) if n > 0 then return (n % 2 == 0) and n / 2 or n * 3 + 1, "Collatz step" end end,
    function(n) if n >= 0 then return n + sumDigits(n), "add sum of digits" end end,
    function(n) if n >= 0 then return n - sumDigits(n), "subtract sum of digits" end end,
    function(n) if n >= 0 then return n * countDigits(n), "multiply by digit count" end end,
    
    -- Binary Operations (FIXED)
    function(n) if n >= 0 and n <= 65535 then return fromBinary(toBinary(n):reverse()), "reverse binary" end end,
    function(n) if n >= 0 and n <= 65535 then return fromBinary(toBinary(n):gsub("0","1"):gsub("1","0")), "invert bits" end end,
    function(n) if n >= 0 and n <= 65535 then local b = toBinary(n) local c = 0 for i=1,#b do if b:sub(i,i)=="1" then c=c+1 end end return c, "count 1s in binary" end end,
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