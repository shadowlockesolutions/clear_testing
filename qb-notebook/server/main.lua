local QBCore = exports['qb-core']:GetCoreObject()

local function safeQuery(query)
    local ok, result = pcall(function()
        return MySQL.query.await(query)
    end)

    if ok then
        return true, result
    end

    print(('[qb-notebook] SQL error on query `%s`: %s'):format(query, tostring(result)))
    return false, nil
end

local function ensureSchema()
    safeQuery([[CREATE TABLE IF NOT EXISTS `notebook_notes` (
        `notebook_id` VARCHAR(64) NOT NULL,
        `content` LONGTEXT NULL,
        `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`notebook_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;]])

    local ok, columns = safeQuery("SHOW COLUMNS FROM notebook_notes")
    if not ok or type(columns) ~= 'table' then
        return
    end

    local hasPages = false
    for _, col in ipairs(columns) do
        if col.Field == 'pages' then
            hasPages = true
            break
        end
    end

    if not hasPages then
        local altered = safeQuery("ALTER TABLE notebook_notes ADD COLUMN pages LONGTEXT NULL AFTER notebook_id")
        if altered then
            print('[qb-notebook] Added missing `pages` column to notebook_notes table.')
        end
    end
end

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    ensureSchema()
    print(('[qb-notebook] started. notebook=%s note=%s'):format(Config.ItemName, Config.NoteItemName))
end)

local function createNotebookId(src)
    return ('NB-%s-%s-%s'):format(src, os.time(), math.random(100000, 999999))
end

local function createPageId()
    return ('PAGE-%s-%s'):format(os.time(), math.random(100000, 999999))
end

local function truncate(value, maxLength)
    value = tostring(value or '')
    if #value > maxLength then
        return value:sub(1, maxLength)
    end
    return value
end

local function setItemInfo(source, player, item, info)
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

local function getItemByNameAndSlot(player, itemName, slot)
    local items = player.PlayerData.items or {}
    local slottedItem = items[slot]

    if slottedItem and slottedItem.name == itemName then
        return slottedItem
    end

    return nil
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

local function normalizePages(rawPages)
    local pages = {}

    if type(rawPages) == 'table' then
        for index, page in ipairs(rawPages) do
            if index > Config.MaxPages then break end
            if type(page) == 'table' then
                pages[#pages + 1] = {
                    id = truncate(page.id ~= '' and page.id or createPageId(), 64),
                    title = truncate(page.title ~= '' and page.title or ('Page %s'):format(index), Config.MaxTitleLength),
                    content = truncate(page.content or '', Config.MaxCharacters)
                }
            end
        end
    end

    if #pages == 0 then
        pages[1] = {
            id = createPageId(),
            title = 'Page 1',
            content = ''
        }
    end

    return pages
end

local function getNotebookPages(notebookId)
    local raw
    local ok = pcall(function()
        raw = MySQL.scalar.await('SELECT pages FROM notebook_notes WHERE notebook_id = ?', { notebookId })
    end)

    if ok and raw and raw ~= '' then
        local decoded = json.decode(raw)
        if type(decoded) == 'table' then
            return normalizePages(decoded)
        end
    elseif not ok then
        ensureSchema()
    end

    local legacyContent = MySQL.scalar.await('SELECT content FROM notebook_notes WHERE notebook_id = ?', { notebookId })
    if legacyContent and legacyContent ~= '' then
        return normalizePages({
            {
                id = createPageId(),
                title = 'Imported Page',
                content = legacyContent
            }
        })
    end

    return normalizePages({})
end

local function saveNotebookPages(notebookId, pages)
    local normalized = normalizePages(pages)
    local encoded = json.encode(normalized)

    local sql = [[
        INSERT INTO notebook_notes (notebook_id, pages)
        VALUES (?, ?)
        ON DUPLICATE KEY UPDATE pages = VALUES(pages), updated_at = CURRENT_TIMESTAMP
    ]]

    local saved = pcall(function()
        MySQL.insert.await(sql, { notebookId, encoded })
    end)

    if not saved then
        ensureSchema()
        MySQL.insert.await(sql, { notebookId, encoded })
    end

    return normalized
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

        local metadataSet = setItemInfo(source, Player, item, info)
        if not metadataSet then
            TriggerClientEvent('QBCore:Notify', source, 'Unable to prepare this notebook item.', 'error')
            return
        end
    end

    local pages = getNotebookPages(notebookId)

    TriggerClientEvent('qb-notebook:client:OpenNotebook', source, {
        notebookId = notebookId,
        slot = item.slot,
        pages = pages
    })
end)

QBCore.Functions.CreateUseableItem(Config.NoteItemName, function(source, item)
    local info = item and item.info or {}

    if type(info.noteContent) ~= 'string' or info.noteContent == '' then
        TriggerClientEvent('QBCore:Notify', source, 'This note is empty or invalid.', 'error')
        return
    end

    TriggerClientEvent('qb-notebook:client:HandleNoteItem', source, {
        slot = item.slot,
        title = truncate(info.noteTitle or 'Imported Note', Config.MaxTitleLength),
        content = truncate(info.noteContent, Config.MaxCharacters)
    })
end)

RegisterNetEvent('qb-notebook:server:SaveNotebook', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end
    if type(data) ~= 'table' then return end

    local notebookId = data.notebookId
    local slot = tonumber(data.slot)
    local pages = data.pages

    if not notebookId or notebookId == '' then return end

    if Config.RequireNotebookForSave then
        local item = getNotebookItem(Player, notebookId, slot)
        if not item then
            TriggerClientEvent('QBCore:Notify', src, 'You no longer have that notebook.', 'error')
            return
        end
    end

    local normalized = saveNotebookPages(notebookId, pages)
    TriggerClientEvent('qb-notebook:client:NotebookSaved', src, normalized)
    TriggerClientEvent('QBCore:Notify', src, 'Notebook saved.', 'success')
end)

RegisterNetEvent('qb-notebook:server:CreateNoteItem', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end
    if type(data) ~= 'table' then return end

    local notebookId = data.notebookId
    local slot = tonumber(data.slot)
    local title = truncate(data.title or 'Shared Note', Config.MaxTitleLength)
    local content = truncate(data.content or '', Config.MaxCharacters)

    if not notebookId or notebookId == '' or content == '' then
        TriggerClientEvent('QBCore:Notify', src, 'Cannot create a blank shared note item.', 'error')
        return
    end

    local notebookItem = getNotebookItem(Player, notebookId, slot)
    if not notebookItem then
        TriggerClientEvent('QBCore:Notify', src, 'You do not have that notebook.', 'error')
        return
    end

    local info = {
        noteTitle = title,
        noteContent = content,
        sourceNotebookId = notebookId,
        createdAt = os.time()
    }

    local added = Player.Functions.AddItem(Config.NoteItemName, 1, false, info)
    if not added then
        TriggerClientEvent('QBCore:Notify', src, 'No inventory space for note item.', 'error')
        return
    end

    local itemDef = QBCore.Shared.Items[Config.NoteItemName]
    if itemDef then
        TriggerClientEvent('inventory:client:ItemBox', src, itemDef, 'add', 1)
    end

    TriggerClientEvent('QBCore:Notify', src, 'Created a sharable note item.', 'success')
end)

RegisterNetEvent('qb-notebook:server:ImportNoteItem', function(data)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    if not Player then return end
    if type(data) ~= 'table' then return end

    local notebookId = data.notebookId
    local notebookSlot = tonumber(data.notebookSlot)
    local noteSlot = tonumber(data.noteSlot)

    if not notebookId or not noteSlot then return end

    local notebookItem = getNotebookItem(Player, notebookId, notebookSlot)
    if not notebookItem then
        TriggerClientEvent('QBCore:Notify', src, 'Notebook not found.', 'error')
        return
    end

    local noteItem = getItemByNameAndSlot(Player, Config.NoteItemName, noteSlot)
    if not noteItem then
        TriggerClientEvent('QBCore:Notify', src, 'Note item not found.', 'error')
        return
    end

    local info = noteItem.info or {}
    local content = truncate(info.noteContent or '', Config.MaxCharacters)
    if content == '' then
        TriggerClientEvent('QBCore:Notify', src, 'That note item has no content.', 'error')
        return
    end

    local title = truncate(info.noteTitle or 'Imported Note', Config.MaxTitleLength)

    local pages = getNotebookPages(notebookId)
    if #pages >= Config.MaxPages then
        TriggerClientEvent('QBCore:Notify', src, 'Notebook is at max pages.', 'error')
        return
    end

    pages[#pages + 1] = {
        id = createPageId(),
        title = title,
        content = content
    }

    local normalized = saveNotebookPages(notebookId, pages)

    local removed = Player.Functions.RemoveItem(Config.NoteItemName, 1, noteSlot)
    if not removed then
        TriggerClientEvent('QBCore:Notify', src, 'Failed to consume note item.', 'error')
        return
    end

    local noteDef = QBCore.Shared.Items[Config.NoteItemName]
    if noteDef then
        TriggerClientEvent('inventory:client:ItemBox', src, noteDef, 'remove', 1)
    end

    TriggerClientEvent('qb-notebook:client:ImportedNote', src, normalized)
    TriggerClientEvent('QBCore:Notify', src, 'Imported note into notebook.', 'success')
end)
