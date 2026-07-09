hook.Add( "EntityTakeDamage", "TTT::Door Breach", function( entity, damage_info )
    if entity:GetClass() ~= "prop_door_rotating" then return end

    if entity:GetMaxHealth() == 1 then
        entity:SetMaxHealth( 500 )
        entity:SetHealth( 500 )
    end

    local health = math.max( 0, entity:Health() - damage_info:GetDamage() )
    entity:SetHealth( health )

    if health == 0 then
        local prop_physics = ents.Create( "prop_physics" )

        prop_physics:SetModel( entity:GetModel() or "" )
        prop_physics:SetSkin( entity:GetSkin() )

        prop_physics:SetAngles( entity:GetAngles() )
        prop_physics:SetPos( entity:GetPos() )

        prop_physics:Spawn()

        local attacker = damage_info:GetAttacker()
        if attacker ~= nil and attacker:IsValid() and attacker:IsPlayer() then
            ---@cast attacker Player
            prop_physics:SetPhysicsAttacker( attacker )
        end

        prop_physics:SetCollisionGroup( COLLISION_GROUP_WEAPON )
        prop_physics:SetVelocity( damage_info:GetDamageForce() )

        prop_physics:PhysWake()

        entity:Remove()
    end
end )
