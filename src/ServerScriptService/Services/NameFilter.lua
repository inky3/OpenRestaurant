
local TextService = game:GetService("TextService")

-- Validates a player-written name that other players will see.
-- Yields. Returns the trimmed name, or nil and a message for the player.
return function(player, name, minLength, maxLength)
    if type(name) ~= "string" then
        return nil, "Enter a valid name"
    end

    name = name:match("^%s*(.-)%s*$")

    -- utf8.len counts letters; # counts bytes, and Thai uses 3 bytes per letter.
    local length = utf8.len(name)

    if not length or length < minLength or length > maxLength then
        return nil, "Name must be " .. minLength .. "–" .. maxLength .. " characters"
    end

    local success, filtered = pcall(function()
        return TextService:FilterStringAsync(name, player.UserId)
            :GetNonChatStringForBroadcastAsync()
    end)

    if not success then
        warn("[NameFilter]", filtered)
        return nil, "Could not check that name, try again"
    end

    if filtered ~= name then
        return nil, "Roblox does not allow that name"
    end

    return name
end
