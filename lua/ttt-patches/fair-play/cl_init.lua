local screen_width, screen_height = ScrW(), ScrH()
local vmin = math.floor( math.min( screen_width, screen_height ) / 100 )

hook.Add( "OnScreenSizeChanged", "TTT--", function( _, _, width, height )
    screen_width, screen_height = width, height
    vmin = math.floor( math.min( screen_width, screen_height ) / 100 )
end )

local text_1 = "Hold %s to block outgoing damage."
local text_2 = "Outgoing damage blocked!"

---@class ttt__.Mark
---@field index integer
---@field end_time number
---@field entity Entity | nil
---@field visible boolean
---@field fade number

---@class Player
---@field IsActiveTraitor fun( self: Player ): boolean

---@type ttt__.Mark[]
local marked_players = { [ 0 ] = 0 }

hook.Add( "ScalePlayerDamage", "TTT--", function( pl, _, damage_info )
    local attacker = damage_info:GetAttacker()

    ---@diagnostic disable-next-line: undefined-field
    if not (attacker == LocalPlayer()) then return end

    ---@cast attacker Player

    if attacker:IsActiveTraitor() then
        if attacker:KeyDown( IN_USE ) then
            return true
        end

        return
    end

    for i = marked_players[ 0 ], 1, -1 do
        local mark = marked_players[ i ]
        if mark ~= nil and mark.entity == attacker then
            return
        end
    end

    return true
end )

local handlers = {
    -- add a mark
    [ 0 ] = function()
        local attacker_index = net.ReadUInt( 8 )
        local end_time = net.ReadDouble()

        local player_count = marked_players[ 0 ]

        for i = 1, player_count, 1 do
            local mark = marked_players[ i ]
            if mark.index == attacker_index then
                mark.end_time = end_time
                return
            end
        end

        player_count = player_count + 1
        marked_players[ 0 ] = player_count

        marked_players[ player_count ] = {
            index = attacker_index,
            end_time = end_time,
            visible = false,
            fade = 1
        }
    end,

    -- remove a mark
    [ 1 ] = function()
        local attacker_index = net.ReadUInt( 8 )
        local player_count = marked_players[ 0 ]

        for i = player_count, 1, -1 do
            local mark = marked_players[ i ]
            if mark.index == attacker_index then
                marked_players[ 0 ] = player_count - 1
                table.remove( marked_players, i )
                break
            end
        end
    end,
    -- clear
    [ 2 ] = function()
        marked_players = { [ 0 ] = 0 }
    end,
    -- all vs all
    [ 3 ] = function( length )
        local end_time = net.ReadDouble()
        length = length - 64

        local player_count = marked_players[ 0 ]

        for i = 0, length, 8 do

        end

        local attacker_index = net.ReadUInt( 8 )
        length = length - 8

        for i = 1, player_count, 1 do
            local mark = marked_players[ i ]
            if mark.index == attacker_index then
                mark.end_time = end_time
                return
            end
        end

        player_count = player_count + 1
        marked_players[ 0 ] = player_count

        marked_players[ player_count ] = {
            index = attacker_index,
            end_time = end_time,
            visible = false,
            fade = 1
        }
    end
}

do

    local CurTime = CurTime
    local Entity = Entity

    hook.Add( "Think", "TTT--", function()
        local player_count = marked_players[ 0 ]
        local view_position = MainEyePos()
        local cur_time = CurTime()

        for i = player_count, 1, -1 do
            local mark = marked_players[ i ]
            if cur_time < mark.end_time then
                local entity = Entity( mark.index )
                if entity ~= nil and entity:IsValid() then
                    if not (entity:IsPlayer() and entity:Alive()) then
                        player_count = player_count - 1
                        table.remove( marked_players, i )
                    else
                        mark.entity = entity
                        mark.fade = math.Clamp( 1 - (mark.end_time - cur_time) / 10, 0, 1 )
                        mark.visible = entity:IsLineOfSightClear( view_position )
                    end
                else
                    player_count = player_count - 1
                    table.remove( marked_players, i )
                end
            else
                player_count = player_count - 1
                table.remove( marked_players, i )
            end
        end

        marked_players[ 0 ] = player_count

        -- fuck you
        timer.Remove( "idlecheck" )
    end )

end

net.Receive( "ttt--", function( length )
    local fn = handlers[ net.ReadUInt( 8 ) ]
    if fn == nil then return end

    length = length - 8
    fn( length )
end )

do

    local attention_icon = Material( "icon16/exclamation.png", "ignorez" )
    local color = Color( 255, 255, 255, 255 )

    hook.Add( "PostDrawTranslucentRenderables", "TTT--", function( bDrawingDepth, bDrawingSkybox, isDraw3DSkybox )
        local clock = os.clock()

        for i = marked_players[ 0 ], 1, -1 do
            local mark = marked_players[ i ]

            local entity = mark.entity
            if entity ~= nil and mark.visible then
                local origin = entity:EyePos()
                origin[ 3 ] = origin[ 3 ] + 16

                local fade = mark.fade
                if fade == 1 then
                    color.a = 255
                else
                    color.a = 255 - 250 * math.abs( math.sin( clock * 4 ) ) * fade
                end

                render.SetMaterial( attention_icon )
                render.DrawSprite( origin, 12, 12, color )
            end
        end
    end )

end

hook.Add( "HUDPaint", "TTT--", function()
    local pl = LocalPlayer()

    ---@diagnostic disable-next-line: undefined-field
    if not (pl ~= nil and pl:IsValid() and pl:IsActiveTraitor()) then return end

    surface.SetFont( "DermaLarge" )

    local key_name, key_code, is_pressed = input.LookupBinding( "use" )
    if key_name == nil then
        is_pressed = false
        key_name = " "
        key_code = 0
    else
        key_code = input.GetKeyCode( key_name )
        is_pressed = input.IsKeyDown( key_code )
    end

    key_name = "[" .. string.upper( key_name ) .. "]"

    local use_text_width, use_text_height = surface.GetTextSize( key_name )

    local text = is_pressed and text_2 or string.format( text_1, key_name )
    local text_width, text_height = surface.GetTextSize( text )

    local height = vmin + text_height + vmin
    local width = height + vmin + text_width + vmin

    local x = (screen_width - width) * 0.5
    local y = screen_height - height - vmin

    surface.SetDrawColor( 0, 0, 0, 150 )
    surface.DrawRect( x, y, width, height )

    if is_pressed then
        surface.SetDrawColor( 0, 255, 0, 150 )
    else
        surface.SetDrawColor( 255, 0, 0, 150 )
    end

    surface.DrawRect( x, y, height, height )

    surface.SetTextPos(
        x + (height - use_text_width) * 0.5,
        y + (height - use_text_height) * 0.5
    )

    surface.SetTextColor( 0, 0, 0, 255 )
    surface.DrawText( key_name )

    surface.SetTextPos(
        x + height + vmin,
        y + (height - text_height) * 0.5
    )

    surface.SetTextColor( 255, 255, 255, 255 )
    surface.DrawText( text )
end )

timer.Simple( 5, function()
    local PLAYER = FindMetaTable( "Player" )

    if PLAYER ~= nil then

        function PLAYER:SetRole( role )
            if not role or self.role == role then return end

            self.role = role
            hook.Run( "TTTRole", self, role )
        end

    end
end )

hook.Add( "TTTRole", "TTT--", function( pl, role )
    ---@diagnostic disable-next-line: undefined-global
    if role ~= ROLE_TRAITOR or pl ~= LocalPlayer() then return end

    sound.PlayURL( "https://raw.githubusercontent.com/space-wizards/space-station-14/refs/heads/master/Resources/Audio/Ambience/Antag/traitor_start.ogg", "mono noplay", function( channel )
        if channel ~= nil and channel:IsValid() then
            channel:SetVolume( 0.8 )
            channel:Play()
        end
    end )
end )

-- ---@class Player
-- ---@field IsTerror fun( self: Player ): boolean

-- do


--     ---@class lotl_puppeter : ENT
--     local e_pttr = {
--         Type = "anim"
--     }

--     function e_pttr:Initialize()
--         local owner = self:GetOwner()
--         if owner == nil or not owner:IsValid() then
--             self:Remove()
--             return
--         end

--         self:SetModel( owner:GetModel() )
--     end

--     function e_pttr:Think()
--         if self:IsSequenceFinished() then
--             local seq = self:SelectWeightedSequence( ACT_HL2MP_RUN_FAST )
--             self:ResetSequence( seq )
--         end
--     end

--     scripted_ents.Register( e_pttr, "lotl_puppeter" )

--     if CLIENT then
--         return
--     end



--     local puppeter = ents.Create( "lotl_puppeter" )

--     puppeter:SetOwner( Entity( 3 ) )


--     -- local puppet = ents.Create( "prop_ragdoll" )



--     return
-- end

-- if SERVER then

--     ---@param pl Player
--     hook.Add( "PostPlayerDeath", addon_name, function(pl)
--         local ragdoll = pl.server_ragdoll
--         if ragdoll == nil then return end

--         pl:SetNW2Var( addon_name, ragdoll )

--         -- pl:SetTeam( 666 )
--         -- pl:SetNoDraw( true )

--         pl:Spawn()
--         pl:UnSpectate()

--         pl:SetPos( ragdoll:GetPos() )

--     end, PRE_HOOK )

--     local temp_temp = Vector( 0, 0, 0 )

--     ---@type table<Entity, table>
--     local puppeters = {}

--     setmetatable( puppeters, {
--         __index = function( self, ragdoll )
--             local data = {}
--             self[ ragdoll ] = data
--             return data
--         end
--     })

--     ---@param pl Player
--     ---@param cmd CUserCmd
--     hook.Add( "StartCommand", addon_name, function( pl, cmd )
--         local ragdoll = pl:GetNW2Var( addon_name )
--         if ragdoll == nil then return end

--         ---@cast ragdoll Entity

--         if not ragdoll:IsValid() then
--             pl:SetNW2Var( addon_name, nil )
--             return
--         end

--         cmd:ClearMovement()

--         local keys = cmd:GetButtons()
--         cmd:SetButtons( 0 )

--         local view = cmd:GetViewAngles()

--         if pl:GetObserverMode() ~= 0 then
--             pl:SpectateEntity( ragdoll )
--             pl:SetObserverMode( 0 )
--         end

--         if bit.band( keys, IN_FORWARD ) ~= 0 then
--             temp_temp:Add( view:Forward() )
--         elseif bit.band( keys, IN_BACK ) ~= 0 then
--             temp_temp:Sub( view:Forward() )
--         elseif bit.band( keys, IN_MOVELEFT ) ~= 0 then
--             temp_temp:Sub( view:Right() )
--         elseif bit.band( keys, IN_MOVERIGHT ) ~= 0 then
--             temp_temp:Add( view:Right() )
--         end

--         local data = puppeters[ ragdoll ]

--         for i = 0, ragdoll:GetPhysicsObjectCount() - 1, 1 do
--             local phys = ragdoll:GetPhysicsObjectNum( i )
--             if phys ~= nil and phys:IsValid() then

--             end
--         end


--         -- pl:ChatPrint( tostring( temp_temp ) )
--     end, PRE_HOOK )

--     hook.Add( "PlayerPostThink", addon_name, function( pl )
--         local ragdoll = pl:GetNW2Var( addon_name )
--         if ragdoll == nil or not ragdoll:IsValid() then return end

--         ---@cast ragdoll Entity

--         if ragdoll:GetModel() ~= pl:GetModel() then
--             ---@diagnostic disable-next-line: param-type-mismatch
--             ragdoll:SetModel( pl:GetModel() )
--         end

--         for i = 0, ragdoll:GetPhysicsObjectCount() - 1, 1 do
--             local phys = ragdoll:GetPhysicsObjectNum( i )
--             if phys ~= nil and phys:IsValid() then
--                 local bone_id = pl:TranslatePhysBoneToBone( i )
--                 if bone_id ~= nil and bone_id >= 0 then
--                     local bone_matrix = pl:GetBoneMatrix( bone_id )
--                     if bone_matrix ~= nil then
--                         local pl_pos, pl_ang = WorldToLocal( bone_matrix:GetTranslation(), bone_matrix:GetAngles(), pl:GetPos(), pl:GetRenderAngles() )
--                         local ragdoll_pos, ragdoll_ang = LocalToWorld( pl_pos, pl_ang, ragdoll:GetPos(), ragdoll:GetAngles() )
--                         print(pl_pos, ragdoll_pos)

--                         -- phys:SetPos( ragdoll_pos )
--                         -- phys:SetAngles( ragdoll_ang )
--                     end
--                 end
--             end
--         end

--     end )


--     local p = Entity(3)
--     p:SetTeam( 2 )
--     p:Spawn()

-- end

-- hook.Add( "FinishMove", addon_name, function( pl, mv )
--     local ragdoll = pl:GetNW2Var( addon_name )
--     if ragdoll == nil or not ragdoll:IsValid() then return end
--     return true
-- end )

-- if CLIENT then


--     ---@type CamData
--     local view = {
--         drawviewer = false
--     }

--     local hull_size = 3
--     local maxs = Vector( hull_size, hull_size, hull_size )

--     ---@type Entity[]
--     local filter = {}

--     ---@type TraceResult
--     local trace_result = {}

--     ---@type HullTrace
--     local trace = {
--         filter = filter,
--         mins = -maxs,
--         maxs = maxs,
--         output = trace_result,
--         mask = MASK_SOLID_BRUSHONLY
--     }



--     hook.Add( "CalcView", addon_name, function( pl, origin, angles, fov )
--         local ragdoll = pl:GetNW2Var( addon_name )
--         if ragdoll == nil or not ragdoll:IsValid() then return end

--         ---@cast ragdoll Entity

--         local origin = ragdoll:WorldSpaceCenter()

--         trace.start = origin
--         trace.endpos = origin - angles:Forward() * 128

--         filter[ 1 ] = pl
--         filter[ 2 ] = ragdoll

--         util.TraceHull( trace )

--         view.origin = trace_result.HitPos

--         return view
--     end )

-- end


-- -- hook.Add( "PlayerCanPickupWeapon", addon_name, function( pl )
-- --     if pl:Team() == 666 then return false end
-- -- end )

-- -- hook.Add( "KeyPress", addon_name, function( pl, key )
-- --     if pl:Team() == 666 then
-- --         ---@diagnostic disable-next-line: redundant-return-value
-- --         return true
-- --     end
-- -- end )

-- print("ass")




-- -- timer.Simple( 0, function()

-- --     function ()

-- --     end

-- -- end )

-- -- hook.Add( "PlayerTick", addon_name, function( pl )
-- --     if pl:Team() == 666 then
-- --         pl:UnSpectate()
-- --     end
-- -- end )
