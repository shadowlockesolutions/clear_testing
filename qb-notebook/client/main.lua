local QBCore = exports['qb-core']:GetCoreObject()

local notebookOpen = false
local currentNotebook = nil

local function setNotebookUi(state, payload)
    SetNuiFocus(state, state)
    notebookOpen = state

    SendNUIMessage({
        action = state and 'open' or 'close',
        data = payload
    })
end

RegisterNetEvent('qb-notebook:client:OpenNotebook', function(data)
    currentNotebook = data
    setNotebookUi(true, {
        notebookId = data.notebookId,
        pages = data.pages or {},
        maxCharacters = Config.MaxCharacters,
        maxTitleLength = Config.MaxTitleLength,
        maxPages = Config.MaxPages
    })
end)

RegisterNetEvent('qb-notebook:client:NotebookSaved', function(pages)
    if currentNotebook then
        currentNotebook.pages = pages
    end

    SendNUIMessage({
        action = 'syncPages',
        data = { pages = pages }
    })
end)

RegisterNetEvent('qb-notebook:client:ImportedNote', function(pages)
    if currentNotebook then
        currentNotebook.pages = pages
    end

    SendNUIMessage({
        action = 'syncPages',
        data = { pages = pages }
    })
end)

RegisterNetEvent('qb-notebook:client:HandleNoteItem', function(noteData)
    if not notebookOpen or not currentNotebook then
        QBCore.Functions.Notify('Open a notebook first, then use the note item to import it.', 'primary')
        return
    end

    SendNUIMessage({
        action = 'offerImport',
        data = {
            noteSlot = noteData.slot,
            title = noteData.title,
            content = noteData.content
        }
    })
end)

RegisterNUICallback('saveNotebook', function(payload, cb)
    if not currentNotebook then
        cb({ ok = false })
        return
    end

    TriggerServerEvent('qb-notebook:server:SaveNotebook', {
        notebookId = currentNotebook.notebookId,
        slot = currentNotebook.slot,
        pages = payload.pages
    })

    cb({ ok = true })
end)

RegisterNUICallback('createNoteItem', function(payload, cb)
    if not currentNotebook then
        cb({ ok = false })
        return
    end

    TriggerServerEvent('qb-notebook:server:CreateNoteItem', {
        notebookId = currentNotebook.notebookId,
        slot = currentNotebook.slot,
        title = payload.title,
        content = payload.content
    })

    cb({ ok = true })
end)

RegisterNUICallback('importNote', function(payload, cb)
    if not currentNotebook then
        cb({ ok = false })
        return
    end

    local noteSlot = tonumber(payload.noteSlot)
    if not noteSlot then
        cb({ ok = false })
        return
    end

    TriggerServerEvent('qb-notebook:server:ImportNoteItem', {
        notebookId = currentNotebook.notebookId,
        notebookSlot = currentNotebook.slot,
        noteSlot = noteSlot
    })

    cb({ ok = true })
end)

RegisterNUICallback('close', function(_, cb)
    setNotebookUi(false)
    currentNotebook = nil
    cb({ ok = true })
end)

CreateThread(function()
    while true do
        if notebookOpen and IsPauseMenuActive() then
            setNotebookUi(false)
            currentNotebook = nil
        end
        Wait(250)
    end
end)
