
-- 12500 is 12,500G, and -50 is −50G
return function(amount)
    local digits = tostring(math.floor(math.abs(amount))):reverse():gsub("(%d%d%d)", "%1,"):reverse()

    return (amount < 0 and "−" or "") .. (digits:gsub("^,", "")) .. "G"
end
