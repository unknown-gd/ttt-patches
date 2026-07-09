AddCSLuaFile()

if CLIENT then
    net.Receive( "TTT:Spectator Extras", function()

        local pl = LocalPlayer()

        local action_id = net.ReadUInt( 4 )
        if action_id == 0 then
            ---@type WEAPON
            local weapon = net.ReadEntity()
            if weapon ~= nil and weapon:IsValid() then
                local owner = weapon:GetOwner()
                weapon:SetOwner( pl )

                if net.ReadBool() then
                    weapon:PrimaryAttack()
                else
                    weapon:SecondaryAttack()
                end

                weapon:SetOwner( owner )
            end
        end
    end )
end

---@param pl Player
---@param data Bullet
hook.Add( "EntityFireBullets", "TTT:Spectator Extras", function( pl, data )
    ---@diagnostic disable-next-line: undefined-field
    local propspec = pl.propspec
    if propspec ~= nil then
        ---@type Entity
        local entity = propspec.ent

        if entity ~= nil and entity:IsValid() and entity:IsWeapon() then
            data.Src = entity:WorldSpaceCenter()
            data.Dir = pl:GetAimVector()
            return true
        end

    end

end )

if SERVER then

    util.AddNetworkString( "TTT:Spectator Extras" )

    ---@type ConVar
    ---@diagnostic disable-next-line: param-type-mismatch
    local allow_attack = CreateConVar( "ttt_spectator_allow_attack", "0", bit.bor( FCVAR_ARCHIVE, FCVAR_NOTIFY ), "Allows spectators to attack using their propspec with weapons.", 0, 1 )

    timer.Simple( 0, function()
        ---@diagnostic disable-next-line: undefined-global
        local PROPSPEC = PROPSPEC
        if PROPSPEC == nil then return end

        local original_fn = PROPSPEC.Key
        if original_fn == nil then return end

        local info = debug.getinfo( original_fn, "nSu" )
        if info == nil then return end

        if info.short_src ~= "gamemodes/terrortown/gamemode/propspec.lua" then
            for i = 1, info.nups, 1 do
                local name, value = debug.getupvalue( original_fn, i )
                if name == "original_fn" then
                    original_fn = value
                end
            end
        end

        ---@param pl Player
        ---@param key integer
        function PROPSPEC.Key( pl, key )
            ---@diagnostic disable-next-line: undefined-field
            local propspec = pl.propspec
            if propspec ~= nil then
                ---@type Entity
                local entity = propspec.ent
                local class_name = entity:GetClass()

                if class_name == "prop_door_rotating" then
                    entity:Use( pl, pl )
                    -- return false
                elseif entity:IsWeapon() and (key == IN_ATTACK or key == IN_ATTACK2) and allow_attack:GetBool() then
                    ---@cast entity WEAPON

                    local owner = entity:GetOwner()

                    entity:SetOwner( pl )

                    if entity:Clip1() == 0 then
                        ---@diagnostic disable-next-line: undefined-field
                        entity:Reload()
                    end

                    local success = false
                    if key == IN_ATTACK and entity:CanPrimaryAttack() then
                        net.Start( "TTT:Spectator Extras" )
                        net.WriteUInt( 0, 4 )
                        net.WriteEntity( entity )
                        net.WriteBool( true )
                        net.Send( pl )

                        entity:PrimaryAttack()
                        success = true
                    elseif key == IN_ATTACK2 and entity:CanSecondaryAttack() then
                        net.Start( "TTT:Spectator Extras" )
                        net.WriteUInt( 0, 4 )
                        net.WriteEntity( entity )
                        net.WriteBool( false )
                        net.Send( pl )

                        entity:SecondaryAttack()
                        success = true
                    end

                    if success then
                        if owner ~= nil and owner:IsValid() then
                            local right_hand = owner:LookupBone( "ValveBiped.Bip01_R_Hand" )
                            if right_hand ~= nil then
                                owner:ManipulateBoneAngles( right_hand, owner:EyeAngles() - pl:EyeAngles(), true )

                                timer.Simple( 1, function()
                                    if owner:IsValid() then
                                        owner:ManipulateBoneAngles( right_hand, angle_zero, true )
                                    end
                                end )
                            end
                        else
                            entity:SetAngles( pl:EyeAngles() )
                        end
                    end

                    entity:SetOwner( owner )
                    return false
                elseif string.find( class_name, "^ttt_" ) ~= nil or class_name == "func_button" then
                    if class_name == "ttt_c4" then
                        pl:SetTeam( TEAM_TERROR )
                        entity:ShowC4Config( pl )

                        timer.Simple( 3, function()
                            pl:SetTeam( TEAM_SPEC )
                        end )
                    else
                        entity:Use( pl )
                    end
                end
            end

            return original_fn( pl, key )
        end

        local propspec_toggle = GetConVar( "ttt_spec_prop_control" )
        if propspec_toggle == nil then return end

        ---@param pl Player
        ---@param entity Entity
        function PROPSPEC.Target( pl, entity )
            if not propspec_toggle:GetBool() then return end

            if not (pl ~= nil and pl:IsValid() and pl:IsSpec()) then return end

            if not (entity ~= nil and entity:IsValid()) then return end

            if not entity:IsWeapon() then
                local class_name = entity:GetClass()
                if string.match( class_name, "^prop_physics*" ) == nil and
                    string.match( class_name, "^func_physbox*" ) == nil and
                    string.match( class_name, "^item_*" ) == nil and
                    string.match( class_name, "^ttt_*" ) == nil and
                    class_name ~= "prop_door_rotating" and
                    class_name ~= "func_button" then
                    return
                end
            end

            local entity_spectator = entity:GetNWEntity( "spec_owner", nil )
            if entity_spectator == nil and entity_spectator:IsValid() then return end

            local phys = entity:GetPhysicsObject()
            if not (phys ~= nil and phys:IsValid() and phys:IsMoveable()) then return end

            PROPSPEC.Start( pl, entity )
        end

    end )

end
