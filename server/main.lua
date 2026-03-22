local spawnedSetsCount = 0
local playerSpawnedSets = {}

local webhook = "" -- ton webhook

local function sendDiscordLog(title, description, color)
    if not webhook or webhook == '' then return end

    local embed = {
        {
            ["color"] = color or 56108,
            ["title"] = title,
            ["description"] = description,
            ["footer"] = {
                ["text"] = os.date('%d/%m/%Y %H:%M:%S')
            }
        }
    }

    PerformHttpRequest(webhook, function(err, text, headers) end, 'POST',
        json.encode({ username = 'OldXBlunt', embeds = embed, avatar_url = 'https://i.goopics.net/sek245.png' }),
        { ['Content-Type'] = 'application/json' })
end

ESX.RegisterServerCallback('old_propsSet:canSpawnSet', function(source, cb)
    local count = playerSpawnedSets[source] or 0

    if spawnedSetsCount >= Config.MaxSetsGlobal then
        cb(false, "La limite globale de sets sur la map est atteinte.")
        return
    end

    if count >= Config.MaxSetsPerPlayer then
        cb(false, "Vous avez atteint votre limite de sets actifs sur la map.")
        return
    end

    cb(true, "")
end)

RegisterNetEvent('old_propsSet:addSpawn')
AddEventHandler('old_propsSet:addSpawn', function()
    local src = source
    playerSpawnedSets[src] = (playerSpawnedSets[src] or 0) + 1
    spawnedSetsCount = spawnedSetsCount + 1
    sendDiscordLog("Spawn un set de props",
        "Le joueur **" ..
        GetPlayerName(src) .. "** a fais spawn un set\n" .. "**POS:** " .. GetEntityCoords(GetPlayerPed(src)))
end)

RegisterNetEvent('old_propsSet:removeSpawn')
AddEventHandler('old_propsSet:removeSpawn', function()
    local src = source
    if playerSpawnedSets[src] and playerSpawnedSets[src] > 0 then
        playerSpawnedSets[src] = playerSpawnedSets[src] - 1
        spawnedSetsCount = spawnedSetsCount - 1
        sendDiscordLog("Ranger un set de props",
            "Le joueur **" ..
            GetPlayerName(src) .. "** a ranger un set\n" .. "**POS:** " .. GetEntityCoords(GetPlayerPed(src)), 15548997)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    if playerSpawnedSets[src] then
        spawnedSetsCount = spawnedSetsCount - playerSpawnedSets[src]
        playerSpawnedSets[src] = nil
    end
end)

ESX.RegisterServerCallback('old_propsSet:getSets', function(source, cb)
    local xPlayer = ESX.GetPlayerFromId(source)

    MySQL.query('SELECT * FROM old_propsets WHERE identifier = ?', { xPlayer.identifier }, function(result)
        if result then
            for i = 1, #result do
                result[i].props = json.decode(result[i].props)
            end
            cb(result)
        else
            cb({})
        end
    end)
end)

ESX.RegisterServerCallback('old_propsSet:createSet', function(source, cb, name)
    local xPlayer = ESX.GetPlayerFromId(source)

    MySQL.insert('INSERT INTO old_propsets (identifier, name, props) VALUES (?, ?, ?)', {
        xPlayer.identifier,
        name,
        '[]'
    }, function(id)
        cb(id, "Set créé avec succès.")
        sendDiscordLog('Creation de set (BDD)',
            "le joueur " .. GetPlayerName(source) .. " a save un set en BDD\nID du set: " .. id)
    end)
end)

ESX.RegisterServerCallback('old_propsSet:importSet', function(source, cb, targetId)
    local xPlayer = ESX.GetPlayerFromId(source)

    MySQL.query('SELECT name, props FROM old_propsets WHERE id = ?', { targetId }, function(result)
        if result and result[1] then
            local newName = result[1].name .. " (Copie)"
            local propsString = result[1].props

            MySQL.insert('INSERT INTO old_propsets (identifier, name, props) VALUES (?, ?, ?)', {
                xPlayer.identifier,
                newName,
                propsString
            }, function(id)
                cb(true, "Set importé avec succès.")
                sendDiscordLog('Copie de set (BDD)',
                    "le joueur " .. GetPlayerName(source) .. " a copier un set en BDD\nID du set: " .. targetId, 3447003)
            end)
        else
            cb(false, "Aucun set trouvé avec cet ID.")
        end
    end)
end)

RegisterNetEvent('old_propsSet:updateSet')
AddEventHandler('old_propsSet:updateSet', function(setId, propsTable)
    local xPlayer = ESX.GetPlayerFromId(source)

    if #propsTable > Config.MaxPropsPerSet then return end

    MySQL.update('UPDATE old_propsets SET props = ? WHERE id = ? AND identifier = ?', {
        json.encode(propsTable),
        setId,
        xPlayer.identifier
    })

    sendDiscordLog('Modifier un set (BDD)',
        "le joueur " .. GetPlayerName(source) .. " a modifié un set en BDD\nID du set: " .. setId, 16705372)
end)

RegisterNetEvent('old_propsSet:deleteSet')
AddEventHandler('old_propsSet:deleteSet', function(setId)
    local xPlayer = ESX.GetPlayerFromId(source)

    MySQL.query('DELETE FROM old_propsets WHERE id = ? AND identifier = ?', {
        setId,
        xPlayer.identifier
    })
    sendDiscordLog('Delete un set (BDD)',
        "le joueur " .. GetPlayerName(source) .. " a supprimé un set en BDD\nID du set: " .. setId, 15548997)
end)
