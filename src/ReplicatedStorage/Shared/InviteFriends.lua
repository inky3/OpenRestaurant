-- Opens Roblox's own window to invite friends. Only on clients. Returns false if this account
-- may not invite anybody.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

return function()
    local player = Players.LocalPlayer
    local success, canInvite = pcall(function()
        return SocialService:CanSendGameInviteAsync(player)
    end)

    return success and canInvite and pcall(function()
        SocialService:PromptGameInvite(player)
    end)
end
