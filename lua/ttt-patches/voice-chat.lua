local listeners = {}

setmetatable( listeners, {
    __mode = "k",
    __index = function( self, pl )
        local speakers = {}
        self[ pl ] = speakers
        return speakers
    end
} )

local mono_mode = {}

setmetatable( mono_mode, {
    __mode = "k",
    __index = function( self, pl )
        local speakers = {}
        self[ pl ] = speakers
        return speakers
    end
} )

timer.Create( "TTT--::Voice Chat", 0.25, 0, function()
    local rf = RecipientFilter()

    for _, listener in player.Iterator() do
        if not listener:IsBot() then
            local listener_position = listener:EyePos()

            local speakers = {}

            if listener:Alive() and listener:IsTerror() then
                rf:RemoveAllPlayers()
                rf:AddPAS( listener_position )

                local players = rf:GetPlayers()

                for i = #players, 1, -1 do
                    local speaker = players[ i ]
                    if speaker ~= listener and not speaker:IsBot() and speaker:Alive() and speaker:IsTerror() and speaker:EyePos():Distance( listener_position ) < (speaker:IsLineOfSightClear( listener_position ) and 2048 or 256) then
                        speakers[ speaker ] = true
                    end
                end
            else

                local mono = {}

                for _, speaker in player.Iterator() do
                    if speaker ~= listener and not speaker:IsBot() then
                        if speaker:Alive() and speaker:IsTerror() then
                            speakers[ speaker ] = speaker:EyePos():Distance( listener_position ) < (speaker:IsLineOfSightClear( listener_position ) and 2048 or 256)
                        else
                            speakers[ speaker ] = true
                            mono[ speaker ] = true
                        end
                    end
                end

                mono_mode[ listener ] = mono

            end

            listeners[ listener ] = speakers
        end
    end
end )

-- Mute players when we are about to run map cleanup, because it might cause
-- net buffer overflows on clients.
local mute_all = false

function MuteForRestart( state )
    mute_all = state
end

hook.Add( "PlayerCanHearPlayersVoice", "TTT--", function( arguments, listener, speaker )
    -- Enforced silence
    if mute_all then
        return false, false
    end

    local should_hear = arguments[ 1 ]
    if should_hear ~= nil then
        return should_hear
    end

    ---@diagnostic disable-next-line: undefined-global
    if GetRoundState() ~= ROUND_ACTIVE then return true, false end

    -- Specific mute
    ---@diagnostic disable-next-line: undefined-global
    if listener:IsSpec() and listener.mute_team == speaker:Team() or listener.mute_team == MUTE_ALL then
        return false, false
    end

    -- Specs should not hear each other locationally
    if speaker:IsSpec() and listener:IsSpec() then
        return true, false
    end

    if speaker:IsActiveTraitor() and not speaker.traitor_gvoice then
        if listener:IsActiveTraitor() then
            return true, false
        else
            return false, false
        end
    end

    if listeners[ listener ][ speaker ] then
        return true, not mono_mode[ listener ][ speaker ]
    end

    return false, false
end, POST_HOOK_RETURN )
