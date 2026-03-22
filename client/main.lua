local menuOpen = false
local mySets = {}
local selectedSet = nil
local SpawnedSets = {}
local selectedIndex = nil
local listIndexes = {}
local hoveredPropIndex = nil
local isEditing = false

local mainMenu = RageUI.CreateMenu("Prop Sets", "Gestion de vos props")
local subMenu = RageUI.CreateSubMenu(mainMenu, "Détails du Set", "Actions sur le set")

mainMenu.Closed = function() menuOpen = false end
subMenu.Closed = function() end

function CalculateOffset(baseCoords, baseHeading, targetCoords)
    local dx = targetCoords.x - baseCoords.x
    local dy = targetCoords.y - baseCoords.y
    local dz = targetCoords.z - baseCoords.z
    local rad = math.rad(-baseHeading)
    local cosH, sinH = math.cos(rad), math.sin(rad)
    return vector3(dx * cosH - dy * sinH, dx * sinH + dy * cosH, dz)
end

function GetWorldCoordsFromOffset(baseCoords, baseHeading, offset)
    local rad = math.rad(baseHeading)
    local cosH, sinH = math.cos(rad), math.sin(rad)
    return vector3(baseCoords.x + (offset.x * cosH - offset.y * sinH), baseCoords.y + (offset.x * sinH + offset.y * cosH),
        baseCoords.z + offset.z)
end

function OpenPropsMenu(autoOpenSetId)
    if menuOpen then return end
    menuOpen = true

    ESX.TriggerServerCallback('old_propsSet:getSets', function(sets)
        mySets = sets

        if autoOpenSetId then
            for i = 1, #mySets do
                if mySets[i].id == autoOpenSetId then
                    selectedSet = mySets[i]
                    selectedIndex = i
                    RageUI.Visible(subMenu, true)
                    break
                end
            end
        end

        if not RageUI.Visible(subMenu) then
            RageUI.Visible(mainMenu, true)
        end

        Citizen.CreateThread(function()
            while menuOpen do
                hoveredPropIndex = nil

                RageUI.IsVisible(mainMenu, function()
                    RageUI.Button("Créer un nouveau set", nil, {}, true, {
                        onSelected = function()
                            RageUI.CloseAll()
                            menuOpen = false
                            Citizen.CreateThread(function()
                                local input = lib.inputDialog('Nouveau Set', { 'Nom du set' })
                                if input and input[1] and input[1] ~= "" then
                                    ESX.TriggerServerCallback('old_propsSet:createSet', function(result, msg)
                                        if result then
                                            ESX.ShowNotification("~g~" .. msg)
                                            OpenPropsMenu(result)
                                        else
                                            ESX.ShowNotification("~r~" .. msg)
                                            OpenPropsMenu()
                                        end
                                    end, input[1])
                                else
                                    OpenPropsMenu()
                                end
                            end)
                        end
                    })

                    RageUI.Button("Importer un set via son ID", "Copiez un set existant",
                        {}, true, {
                            onSelected = function()
                                RageUI.CloseAll()
                                menuOpen = false
                                Citizen.CreateThread(function()
                                    local input = lib.inputDialog('Importer un Set',
                                        { { type = 'number', label = 'ID du set', required = true } })
                                    if input and input[1] then
                                        ESX.TriggerServerCallback('old_propsSet:importSet', function(success, msg)
                                            if success then
                                                ESX.ShowNotification("~g~" .. msg)
                                            else
                                                ESX.ShowNotification("~r~" .. msg)
                                            end
                                            OpenPropsMenu()
                                        end, tonumber(input[1]))
                                    else
                                        OpenPropsMenu()
                                    end
                                end)
                            end
                        })

                    RageUI.Separator("Vos Sets")

                    for i = 1, #mySets do
                        local v = mySets[i]
                        local isSpawned = SpawnedSets[v.id] ~= nil
                        RageUI.Button(isSpawned and ("~g~" .. v.name) or v.name,
                            "ID: " .. v.id .. " | Props: " .. #v.props, { RightLabel = "→" }, true, {
                                onSelected = function()
                                    selectedSet = v
                                    selectedIndex = i
                                end
                            }, subMenu)
                    end
                end)

                RageUI.IsVisible(subMenu, function()
                    if selectedSet then
                        local isSpawned = SpawnedSets[selectedSet.id] ~= nil

                        if isSpawned then
                            RageUI.Button("~r~Ranger ce set", nil, {}, true, {
                                onSelected = function()
                                    ClearSet(selectedSet.id)
                                    ESX.ShowNotification("Set rangé avec succès.")
                                end
                            })
                        else
                            RageUI.Button("Faire apparaître le set", nil, {}, #selectedSet.props > 0, {
                                onSelected = function()
                                    ESX.TriggerServerCallback('old_propsSet:canSpawnSet', function(canSpawn, msg)
                                        if canSpawn then
                                            RageUI.CloseAll()
                                            menuOpen = false
                                            PreviewAndSpawnSet(selectedSet)
                                        else
                                            ESX.ShowNotification("~r~" .. msg)
                                        end
                                    end)
                                end
                            })
                        end

                        RageUI.Button("Ajouter un prop", "Limite : " .. Config.MaxPropsPerSet, {},
                            #selectedSet.props < Config.MaxPropsPerSet, {
                                onSelected = function()
                                    RageUI.CloseAll()
                                    menuOpen = false
                                    Citizen.CreateThread(function()
                                        local input = lib.inputDialog('Ajouter un prop', { 'Nom du modèle' })
                                        if input and input[1] and input[1] ~= "" then
                                            StartPlacementMode(input[1], selectedSet)
                                        else
                                            OpenPropsMenu(selectedSet.id)
                                        end
                                    end)
                                end
                            })

                        RageUI.Button("~r~Supprimer ce set (BDD)", nil, {}, true, {
                            onSelected = function()
                                local alert = lib.alertDialog({
                                    header = "Êtes-vous sûr ?",
                                    content = "De supprimer ce set (Action irréversible)",
                                    centered = true,
                                    cancel = true
                                })
                                if alert == "confirm" then
                                    ClearSet(selectedSet.id)
                                    TriggerServerEvent('old_propsSet:deleteSet', selectedSet.id)
                                    table.remove(mySets, selectedIndex)
                                    ESX.ShowNotification("Set supprimé de la base de données.")
                                    RageUI.GoBack()
                                end
                            end
                        })

                        if #selectedSet.props > 0 then
                            RageUI.Separator("↓ Contenu du Set ↓")
                            for i = 1, #selectedSet.props do
                                local prop = selectedSet.props[i]

                                if not prop then break end

                                listIndexes[i] = listIndexes[i] or 1

                                RageUI.List(i .. ". " .. prop.model, { "Déplacer", "Supprimer" }, listIndexes[i], nil, {},
                                    true, {
                                        onListChange = function(Index) listIndexes[i] = Index end,
                                        onActive = function() hoveredPropIndex = i end,
                                        onSelected = function(Index)
                                            if Index == 1 then
                                                RageUI.CloseAll()
                                                menuOpen = false
                                                MoveChildProp(i, selectedSet)
                                            elseif Index == 2 then
                                                if i == 1 and #selectedSet.props > 1 then
                                                    ESX.ShowNotification(
                                                        "~r~Impossible de supprimer l'objet principal. Supprimez les enfants d'abord.")
                                                else
                                                    local alert = lib.alertDialog({
                                                        header = "Êtes-vous sûr ?",
                                                        content = "De supprimer ce prop (Action irréversible)",
                                                        centered = true,
                                                        cancel = true
                                                    })
                                                    if alert == 'confirm' then
                                                        table.remove(selectedSet.props, i)
                                                        TriggerServerEvent('old_propsSet:updateSet', selectedSet.id,
                                                            selectedSet.props)

                                                        if SpawnedSets[selectedSet.id] then
                                                            local ent = SpawnedSets[selectedSet.id][i]
                                                            if DoesEntityExist(ent) then DeleteEntity(ent) end
                                                            table.remove(SpawnedSets[selectedSet.id], i)
                                                            if #SpawnedSets[selectedSet.id] == 0 then
                                                                ClearSet(selectedSet.id)
                                                            end
                                                        end

                                                        ESX.ShowNotification("Objet supprimé du set.")
                                                        listIndexes[i] = 1
                                                    end
                                                end
                                            end
                                        end
                                    })
                            end
                        end
                    end
                end)

                for setId, entities in pairs(SpawnedSets) do
                    for i, prop in ipairs(entities) do
                        if DoesEntityExist(prop) then
                            local expectedHash = false
                            if selectedSet and selectedSet.id == setId and selectedSet.props[i] then
                                expectedHash = joaat(selectedSet.props[i].model)
                            end

                            if selectedSet and selectedSet.id == setId and i == hoveredPropIndex and expectedHash and GetEntityModel(prop) == expectedHash then
                                SetEntityDrawOutline(prop, true)
                                SetEntityDrawOutlineColor(0, 255, 0, 255)
                            else
                                SetEntityDrawOutline(prop, false)
                            end
                        end
                    end
                end

                Citizen.Wait(0)
            end

            for _, entities in pairs(SpawnedSets) do
                for _, prop in ipairs(entities) do
                    if DoesEntityExist(prop) then SetEntityDrawOutline(prop, false) end
                end
            end
        end)
    end)
end

function PreviewAndSpawnSet(setTable)
    local props = setTable.props
    if #props == 0 then return end

    isEditing = true

    local ped = cache.ped
    local pHeading = GetEntityHeading(ped)
    local frontCoords = GetOffsetFromEntityInWorldCoords(ped, 0.0, 3.0, 0.0)

    local baseHash = joaat(props[1].model)
    lib.requestModel(baseHash)
    local previewBase = CreateObject(baseHash, frontCoords.x, frontCoords.y, frontCoords.z, false, false, false)
    SetEntityCoordsNoOffset(previewBase, frontCoords.x, frontCoords.y, frontCoords.z, false, false, false)
    SetEntityHeading(previewBase, pHeading)
    SetEntityCollision(previewBase, false, false)
    SetEntityAlpha(previewBase, 200, false)
    FreezeEntityPosition(previewBase, true)

    local previewChildren = {}
    for i = 2, #props do
        local hash = joaat(props[i].model)
        lib.requestModel(hash)
        local obj = CreateObject(hash, 0.0, 0.0, 0.0, false, false, false)
        SetEntityCollision(obj, false, false)
        SetEntityAlpha(obj, 200, false)
        FreezeEntityPosition(obj, true)
        table.insert(previewChildren, obj)
        SetModelAsNoLongerNeeded(hash)
    end
    SetModelAsNoLongerNeeded(baseHash)

    local isPreviewing = true
    Citizen.CreateThread(function()
        while isPreviewing do
            Citizen.Wait(0)
            if DoesEntityExist(previewBase) then
                local baseCoords = GetEntityCoords(previewBase)
                local baseHeading = GetEntityHeading(previewBase)
                for i, child in ipairs(previewChildren) do
                    local propData = props[i + 1]
                    local spawnCoords = GetWorldCoordsFromOffset(baseCoords, baseHeading, propData.offset)
                    SetEntityCoordsNoOffset(child, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false)
                    SetEntityHeading(child, baseHeading + propData.rotZ)
                end
            end
        end
    end)

    local data = exports.object_gizmo:useGizmo(previewBase)
    isPreviewing = false
    isEditing = false

    if data then
        local finalBaseCoords = GetEntityCoords(previewBase)
        local finalBaseHeading = GetEntityHeading(previewBase)
        DeleteEntity(previewBase)
        for _, child in ipairs(previewChildren) do DeleteEntity(child) end

        SpawnedSets[setTable.id] = SpawnPropSetAtCoords(props, finalBaseCoords, finalBaseHeading)
        TriggerServerEvent('old_propsSet:addSpawn')
        ESX.ShowNotification("Set placé avec succès.")
        OpenPropsMenu(setTable.id)
    else
        DeleteEntity(previewBase)
        for _, child in ipairs(previewChildren) do DeleteEntity(child) end
        ESX.ShowNotification("Placement du set annulé.")
        OpenPropsMenu(setTable.id)
    end
end

function SpawnPropSetAtCoords(props, coords, heading)
    local entities = {}
    for i = 1, #props do
        local propData = props[i]
        local hash = joaat(propData.model)
        lib.requestModel(hash)

        local obj = nil
        if i == 1 then
            obj = CreateObject(hash, coords.x, coords.y, coords.z, true, false, false)
            SetEntityCoordsNoOffset(obj, coords.x, coords.y, coords.z, false, false, false)
            SetEntityHeading(obj, heading)
        else
            local baseEnt = entities[1]
            local baseCoords = GetEntityCoords(baseEnt)
            local baseHeading = GetEntityHeading(baseEnt)
            local spawnCoords = GetWorldCoordsFromOffset(baseCoords, baseHeading, propData.offset)

            obj = CreateObject(hash, spawnCoords.x, spawnCoords.y, spawnCoords.z, true, false, false)
            SetEntityCoordsNoOffset(obj, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false)
            SetEntityHeading(obj, baseHeading + propData.rotZ)
        end

        FreezeEntityPosition(obj, true)
        table.insert(entities, obj)
        SetModelAsNoLongerNeeded(hash)
    end
    return entities
end

function StartPlacementMode(modelStr, setTable)
    if #setTable.props >= Config.MaxPropsPerSet then return end

    local isAlreadySpawned = SpawnedSets[setTable.id] ~= nil

    if not isAlreadySpawned then
        ESX.TriggerServerCallback('old_propsSet:canSpawnSet', function(canSpawn, msg)
            if canSpawn then
                RunPlacement(modelStr, setTable)
            else
                ESX.ShowNotification("~r~" .. msg)
            end
        end)
    else
        RunPlacement(modelStr, setTable)
    end
end

function RunPlacement(modelStr, setTable)
    isEditing = true

    local hash = joaat(modelStr)
    lib.requestModel(hash)

    local isFirst = (#setTable.props == 0)
    local wasSpawned = SpawnedSets[setTable.id] ~= nil

    if not isFirst and not wasSpawned then
        local spawnCoords = GetEntityCoords(cache.ped) + GetEntityForwardVector(cache.ped) * 3.0
        local spawnHeading = GetEntityHeading(cache.ped)
        SpawnedSets[setTable.id] = SpawnPropSetAtCoords(setTable.props, spawnCoords, spawnHeading)
        TriggerServerEvent('old_propsSet:addSpawn')
        Citizen.Wait(500)
    end

    local baseEntity = nil
    if not isFirst then
        baseEntity = SpawnedSets[setTable.id][1]
    end

    local spawnCoords = GetEntityCoords(cache.ped) + GetEntityForwardVector(cache.ped) * 3.0

    local previewProp = CreateObject(hash, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false)
    SetEntityCoordsNoOffset(previewProp, spawnCoords.x, spawnCoords.y, spawnCoords.z, false, false, false)
    SetEntityCollision(previewProp, false, false)
    FreezeEntityPosition(previewProp, true)

    local data = exports.object_gizmo:useGizmo(previewProp)

    if data then
        local finalCoords = GetEntityCoords(previewProp)
        local finalHeading = GetEntityHeading(previewProp)
        local propData = { model = modelStr, offset = vector3(0, 0, 0), rotZ = 0.0 }

        if isFirst then
            propData.offset = vector3(0.0, 0.0, 0.0)
            propData.rotZ = 0.0
        else
            local baseCoords = GetEntityCoords(baseEntity)
            local baseHeading = GetEntityHeading(baseEntity)
            propData.offset = CalculateOffset(baseCoords, baseHeading, finalCoords)
            propData.rotZ = finalHeading - baseHeading
        end

        table.insert(setTable.props, propData)
        TriggerServerEvent('old_propsSet:updateSet', setTable.id, setTable.props)

        if wasSpawned then
            ClearSet(setTable.id)
            TriggerServerEvent('old_propsSet:addSpawn')

            local finalSpawnCoords = GetEntityCoords(previewProp)
            local finalSpawnHeading = GetEntityHeading(previewProp)
            if not isFirst then
                finalSpawnCoords = GetEntityCoords(baseEntity)
                finalSpawnHeading = GetEntityHeading(baseEntity)
            end
            SpawnedSets[setTable.id] = SpawnPropSetAtCoords(setTable.props, finalSpawnCoords, finalSpawnHeading)
        else
            if not isFirst then
                ClearSet(setTable.id)
            end
        end

        ESX.ShowNotification("Prop ajouté au set avec succès.")
    else
        if not wasSpawned and not isFirst then
            ClearSet(setTable.id)
        end
        ESX.ShowNotification("Placement annulé.")
    end

    DeleteEntity(previewProp)
    SetModelAsNoLongerNeeded(hash)

    isEditing = false
    Citizen.Wait(300)
    OpenPropsMenu(setTable.id)
end

function MoveChildProp(index, setTable)
    local isAlreadySpawned = SpawnedSets[setTable.id] ~= nil

    if not isAlreadySpawned then
        ESX.TriggerServerCallback('old_propsSet:canSpawnSet', function(canSpawn, msg)
            if canSpawn then
                local spawnCoords = GetEntityCoords(cache.ped) + GetEntityForwardVector(cache.ped) * 3.0
                local spawnHeading = GetEntityHeading(cache.ped)
                SpawnedSets[setTable.id] = SpawnPropSetAtCoords(setTable.props, spawnCoords, spawnHeading)
                TriggerServerEvent('old_propsSet:addSpawn')
                Citizen.Wait(500)
                RunMoveProp(index, setTable)
            else
                ESX.ShowNotification("~r~" .. msg)
            end
        end)
    else
        RunMoveProp(index, setTable)
    end
end

function RunMoveProp(index, setTable)
    isEditing = true
    local wasSpawned = SpawnedSets[setTable.id] ~= nil

    if not wasSpawned then
        local spawnCoords = GetEntityCoords(cache.ped) + GetEntityForwardVector(cache.ped) * 3.0
        local spawnHeading = GetEntityHeading(cache.ped)
        SpawnedSets[setTable.id] = SpawnPropSetAtCoords(setTable.props, spawnCoords, spawnHeading)
        TriggerServerEvent('old_propsSet:addSpawn')
        Citizen.Wait(500)
    end

    local targetObj = SpawnedSets[setTable.id][index]
    local baseObj = SpawnedSets[setTable.id][1]

    local data = exports.object_gizmo:useGizmo(targetObj)

    if data then
        if index == 1 then
            local newBaseCoords = GetEntityCoords(targetObj)
            local newBaseHeading = GetEntityHeading(targetObj)
            for i = 2, #setTable.props do
                local childObj = SpawnedSets[setTable.id][i]
                local childCoords = GetEntityCoords(childObj)
                local childHeading = GetEntityHeading(childObj)
                setTable.props[i].offset = CalculateOffset(newBaseCoords, newBaseHeading, childCoords)
                setTable.props[i].rotZ = childHeading - newBaseHeading
            end
        else
            local targetCoords = GetEntityCoords(targetObj)
            local targetHeading = GetEntityHeading(targetObj)
            local baseCoords = GetEntityCoords(baseObj)
            local baseHeading = GetEntityHeading(baseObj)
            setTable.props[index].offset = CalculateOffset(baseCoords, baseHeading, targetCoords)
            setTable.props[index].rotZ = targetHeading - baseHeading
        end

        TriggerServerEvent('old_propsSet:updateSet', setTable.id, setTable.props)
        ESX.ShowNotification("Position de l'objet mise à jour.")
    else
        ESX.ShowNotification("Déplacement annulé.")
    end

    if not wasSpawned then
        ClearSet(setTable.id)
    end

    isEditing = false
    Citizen.Wait(300)
    OpenPropsMenu(setTable.id)
end

function ClearSet(setId)
    if SpawnedSets[setId] then
        for _, prop in ipairs(SpawnedSets[setId]) do
            if DoesEntityExist(prop) then
                SetEntityDrawOutline(prop, false)
                DeleteEntity(prop)
            end
        end
        SpawnedSets[setId] = nil
        TriggerServerEvent('old_propsSet:removeSpawn')
    end
end

RegisterCommand("propset", function()
    OpenPropsMenu()
end, false)

Citizen.CreateThread(function()
    while true do
        local sleep = 1000

        if not isEditing then
            local pedCoords = GetEntityCoords(cache.ped)

            for setId, entities in pairs(SpawnedSets) do
                if entities[1] and DoesEntityExist(entities[1]) then
                    local dist = #(pedCoords - GetEntityCoords(entities[1]))
                    if dist <= 3.0 then
                        sleep = 0
                        ESX.ShowHelpNotification("Appuyez sur ~INPUT_VEH_DUCK~ pour ranger ce set")
                        if IsControlJustPressed(0, 73) then
                            ClearSet(setId)
                            ESX.ShowNotification("Set rangé avec succès.")
                        end
                        break
                    end
                end
            end
        end

        Citizen.Wait(sleep)
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        for setId, _ in pairs(SpawnedSets) do
            ClearSet(setId)
        end
    end
end)
