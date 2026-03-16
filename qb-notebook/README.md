# qb-notebook

A QBCore notebook resource where the notebook is a real inventory item, opens a note UI on use, stores notes persistently in SQL, and can be handed to another player while keeping the same note content.

## Features
- **Physical notebook item** (`notebook`) opened via usable item registration.
- **Persistent notes** stored in SQL by a unique `notebookId`.
- **Transferable ownership** by sharing the item with a nearby player (by server ID from the UI).
- **NUI editor** with save/share/close actions.

## Installation
1. Copy `qb-notebook` into your resources folder.
2. Import SQL file:
   - `qb-notebook/sql/notebook_notes.sql`
3. Add item to `qb-core/shared/items.lua`:

```lua
notebook                    = { name = 'notebook', label = 'Notebook', weight = 100, type = 'item', image = 'notebook.png', unique = true, useable = true, shouldClose = true, description = 'A notebook for writing and sharing notes.' },
```

4. Make sure you have a notebook image in your inventory image folder.
5. Add to `server.cfg`:

```cfg
ensure qb-notebook
```

## Usage
- Use the notebook item from inventory.
- Type notes and press **Save**.
- Enter a nearby player's server ID and press **Share Notebook** to hand over the item.
- The receiver keeps the same notebook contents because the item carries the same `notebookId` metadata.

## Notes
- Requires `qb-core`, `qb-inventory`, and `oxmysql`.
- Share distance and limits are configurable in `config.lua`.

## Troubleshooting
- If using the item does nothing, check server console for `[qb-notebook] started. item=notebook` after resource start.
- Confirm your item key exactly matches `Config.ItemName` in `config.lua` (default: `notebook`).
- Confirm item is `useable = true` in `qb-core/shared/items.lua`.
- Ensure resource order includes `ensure qb-core`, `ensure qb-inventory`, `ensure oxmysql`, then `ensure qb-notebook`.
