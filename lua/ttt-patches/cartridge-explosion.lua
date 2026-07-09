local exploded = {}

setmetatable( exploded, {
    __mode = "k"
} )

---@param entity Entity
local function explode( entity )
    if exploded[ entity ] then return end

    exploded[ entity ] = true

    local effectdata = EffectData()
    effectdata:SetOrigin( entity:GetPos() )
    util.Effect( "Explosion", effectdata )

    util.BlastDamage( entity, entity, entity:GetPos(), 256, 45 )
    entity:Remove()
end

---@param entity Entity
---@param damage_info CTakeDamageInfo
hook.Add( "EntityTakeDamage", "TTT++", function( entity, damage_info )
    ---@diagnostic disable-next-line: undefined-field
    local base = entity.Base
    if base == "weapon_tttbasegrenade" then
        if entity.was_thrown then return end

        ---@diagnostic disable-next-line: inject-field
        entity.was_thrown = true

        ---@diagnostic disable-next-line: undefined-field
        entity:SetDetTime( CurTime() + 0.25 )

        ---@diagnostic disable-next-line: undefined-field
        entity:CreateGrenade( entity:WorldSpaceCenter(), angle_zero, vector_up, vector_up, damage_info:GetAttacker() )

        ---@diagnostic disable-next-line: undefined-field
        entity:SetThrowTime( 0 )

        entity:Remove()
    elseif base == "base_ammo_ttt" then
        if damage_info:IsBulletDamage() then
            if math.random( 1, 10 ) == 4 then return end

            entity:Ignite( 10, 32 )
        elseif damage_info:IsDamageType( DMG_BURN ) and math.random( 1, 10 ) == 3 then
            explode( entity )
        elseif damage_info:IsDamageType( DMG_BLAST ) then
            if math.random( 1, 10 ) == 5 then return end

            explode( entity )
        end
    end
end, PRE_HOOK )
