local QBCore = exports['qb-core']:GetCoreObject()


AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    print(('[qb-notebook] started. item=%s'):format(Config.ItemName))
end)

local function createNotebookId(src)
    return ('NB-%s-%s-%s'):format(src, os.time(), math.random(100000, 999999))
end

local function setNotebookInfo(source, player, item, info)
    local ok = pcall(function()
        exports['qb-inventory']:SetItemData(source, item.name, 'info', info, item.slot)
    end)

    if ok then
        return true
    end

    local items = player.PlayerData.items or {}
    if not items[item.slot] then
        return false
    end

    items[item.slot].info = info
    player.Functions.SetPlayerData('items', items)
    return true
end

local function getNotebookItem(player, notebookId, slot)
    local items = player.PlayerData.items or {}

    if slot then
        local slottedItem = items[slot]
        if slottedItem and slottedItem.name == Config.ItemName and slottedItem.info and slottedItem.info.notebookId == notebookId then
            return slottedItem
        end
    end

    for _, item in pairs(items) do
        if item and item.name == Config.ItemName and item.info and item.info.notebookId == notebookId then
            return item
        end
    end

    return nil
end

local function upsertNotebook(noteId, content)
    local sql = [[
        INSERT INTO notebook_notes (notebook_id, content)
        VALUES (?, ?)
        ON DUPLICATE KEY UPDATE content = VALUES(content), updated_at = CURRENT_TIMESTAMP
    ]]

    MySQL.insert.await(sql, { noteId, content })
end

QBCore.Functions.CreateUseableItem(Config.ItemName, function(source, item)
    if not item then
        TriggerClientEvent('QBCore:Notify', source, 'Notebook item data was not found.', 'error')
        return
    end

    local Player = QBCore.Functions.GetPlayer(source)
    if not Player then return end

    local info = item.info or {}
    local notebookId = info.notebookId

    if not notebookId then
        notebookId = createNotebookId(source)
        info.notebookId = notebookId

        local metadataSet = setNotebookInfo(source, Player, item, info)
        if not metadataSet then
            TriggerClientEvent('QBCore:Notify', source, 'Unable to prepare this notebook item.', 'error')
            return
        end
    end

    local content = MySQL.scalar.await('SELECT content FROM notebook_notes WHERE notebook_id = ?', { notebookId }) or ''

    if not notebookId then
        TriggerClientEvent('QBCore:Notify', source, 'Notebook ID could not be generated.', 'error')
        return
    end

    TriggerClientEvent('qb-notebook:client:OpenNotebook', source, {
        notebookId = notebookId,
        slot = item.slot,
        content = content
    })
end)

RegisterNetEvent('qb-notebook:server:SaveNote', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if type(data) ~= 'table' then return end

    local notebookId = data.notebookId
    local slot = tonumber(data.slot)
    local content = tostring(data.content or '')

    if not notebookId or notebookId == '' then return end
    if #content > Config.MaxCharacters then
        content = content:sub(1, Config.MaxCharacters)
    end

    if Config.RequireNotebookForSave then
        local item = getNotebookItem(Player, notebookId, slot)
        if not item then
            TriggerClientEvent('QBCore:Notify', src, 'You no longer have that notebook.', 'error')
            return
        end
    end

    upsertNotebook(notebookId, content)
    TriggerClientEvent('QBCore:Notify', src, 'Notebook saved.', 'success')
end)

RegisterNetEvent('qb-notebook:server:ShareNotebook', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end

    if type(data) ~= 'table' then return end

    local targetId = tonumber(data.targetId)
    local notebookId = data.notebookId
    local slot = tonumber(data.slot)

    if not targetId or not notebookId then return end

    local Target = QBCore.Functions.GetPlayer(targetId)
    if not Target then
        TriggerClientEvent('QBCore:Notify', src, 'Target player is not online.', 'error')
        return
    end

    local srcPed = GetPlayerPed(src)
    local targetPed = GetPlayerPed(targetId)

    if not srcPed or not targetPed then
        TriggerClientEvent('QBCore:Notify', src, 'Unable to verify nearby player.', 'error')
        return
    end

    local srcCoords = GetEntityCoords(srcPed)
    local targetCoords = GetEntityCoords(targetPed)

    if #(srcCoords - targetCoords) > Config.ShareDistance then
        TriggerClientEvent('QBCore:Notify', src, 'Player is too far away.', 'error')
        return
    end

    local item = getNotebookItem(Player, notebookId, slot)
    if not item then
        TriggerClientEvent('QBCore:Notify', src, 'Notebook could not be found in your inventory.', 'error')
        return
    end

    local removed = Player.Functions.RemoveItem(Config.ItemName, 1, item.slot)
    if not removed then
        TriggerClientEvent('QBCore:Notify', src, 'Failed to remove notebook from your inventory.', 'error')
        return
    end

    local added = Target.Functions.AddItem(Config.ItemName, 1, false, item.info)
    if not added then
        Player.Functions.AddItem(Config.ItemName, 1, item.slot, item.info)
        TriggerClientEvent('QBCore:Notify', src, 'Target inventory is full.', 'error')
        return
    end

    local notebookDef = QBCore.Shared.Items[Config.ItemName]
    if notebookDef then
        TriggerClientEvent('inventory:client:ItemBox', src, notebookDef, 'remove', 1)
        TriggerClientEvent('inventory:client:ItemBox', targetId, notebookDef, 'add', 1)
    end

    TriggerClientEvent('QBCore:Notify', src, 'You handed over your notebook.', 'success')
    TriggerClientEvent('QBCore:Notify', targetId, ('You received a notebook from %s.'):format(GetPlayerName(src) or 'someone'), 'success')
end)
