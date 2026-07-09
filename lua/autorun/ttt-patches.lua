if engine.ActiveGamemode() ~= "terrortown" then return end

local realm = SERVER and "lsv" or "lcl"
local files, folders = file.Find( "ttt-patches/*", realm )

---@type FCVAR
local flags = bit.bor( FCVAR_ARCHIVE, FCVAR_REPLICATED )

local function is_enabled( name )
    return CreateConVar( string.format( "ttt_patches_%s", string.gsub( name, "[^%w]", "_" ) ), "1", flags, string.format( "Enables '%s' module of ttt-patches.", name ), 0, 1 ):GetBool()
end

for i = 1, #folders, 1 do
    local folder_name = folders[ i ]
    local folder_path = "ttt-patches/" .. folder_name

    if is_enabled( folder_name ) then
        if SERVER then
            if file.Exists( folder_path .. "/cl_init.lua", "lsv" ) then
                AddCSLuaFile( folder_path .. "/cl_init.lua" )
            end

            if file.Exists( folder_path .. "/init.lua", "lsv" ) then
                include( folder_path .. "/init.lua" )
            end
        elseif CLIENT and file.Exists( folder_path .. "/cl_init.lua", "lcl" ) then
            include( folder_path .. "/cl_init.lua" )
        end
    end
end

for i = 1, #files, 1 do
    local file_name = files[ i ]
    local file_path = "ttt-patches/" .. file_name
    if is_enabled( file_name ) and file.Exists( file_path, realm ) then
        include( file_path )
    end
end
