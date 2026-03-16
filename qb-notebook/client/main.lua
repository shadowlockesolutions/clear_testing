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
        content = data.content,
        maxCharacters = Config.MaxCharacters
    })
end)

RegisterNUICallback('save', function(payload, cb)
    if not currentNotebook then
        cb({ ok = false })
        return
    end

    TriggerServerEvent('qb-notebook:server:SaveNote', {
        notebookId = currentNotebook.notebookId,
        slot = currentNotebook.slot,
        content = payload.content or ''
    })

    cb({ ok = true })
end)

RegisterNUICallback('share', function(payload, cb)
    if not currentNotebook then
        cb({ ok = false, message = 'No notebook loaded.' })
        return
    end

    local targetId = tonumber(payload.targetId)
    if not targetId then
        cb({ ok = false, message = 'Invalid server ID.' })
        return
    end

    TriggerServerEvent('qb-notebook:server:ShareNotebook', {
        targetId = targetId,
        notebookId = currentNotebook.notebookId,
        slot = currentNotebook.slot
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
