
-- 12500 is 12,500G
return function(amount)
    local digits = tostring(math.floor(amount)):reverse():gsub("(%d%d%d)", "%1,"):reverse()

    return (digits:gsub("^,", "")) .. "G"
end
