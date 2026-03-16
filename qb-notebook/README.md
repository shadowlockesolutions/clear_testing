# qb-notebook

A QBCore notebook resource where the notebook is a physical item with persistent multi-page notes, page headers, an index panel, and support for creating/importing sharable note items.

## Features
- **Physical notebook item** (`notebook`) opened via usable item registration.
- **Multi-page notebook UI** with page headers/titles and a clickable index for quick navigation.
- **Persistent pages** saved to SQL by `notebookId`.
- **Sharable note item creation** (`notebooknote`) from the currently selected page.
- **Import note item into notebook** by using the note item while notebook UI is open.

## Installation
1. Copy `qb-notebook` into your resources folder.
2. Import SQL file:
   - `qb-notebook/sql/notebook_notes.sql`
3. Add items to `qb-core/shared/items.lua`:

```lua
notebook                    = { name = 'notebook', label = 'Notebook', weight = 100, type = 'item', image = 'notebook.png', unique = true, useable = true, shouldClose = true, description = 'A notebook for organized notes.' },
notebooknote                = { name = 'notebooknote', label = 'Notebook Note', weight = 0, type = 'item', image = 'notepaper.png', unique = true, useable = true, shouldClose = true, description = 'A note page pulled from a notebook.' },
```

4. Add matching item images (`notebook.png`, `notepaper.png`) to inventory images.
5. Ensure resource order includes:

```cfg
ensure qb-core
ensure qb-inventory
ensure oxmysql
ensure qb-notebook
```

## Usage
- Use `notebook` to open UI.
- Create pages with **+ Page**, set a page title/header, and click index entries to jump between pages.
- Press **Save Notebook** to persist all pages.
- On any page, press **Create Sharable Note Item** to make a `notebooknote` item.
- Give that note item using your inventory system.
- To import someone else's note, open your notebook and then use the `notebooknote` item. Accept the import prompt.

## Config
- `Config.ItemName` notebook item key.
- `Config.NoteItemName` generated/imported note item key.
- `Config.MaxCharacters` max characters per page.
- `Config.MaxTitleLength` max page title length.
- `Config.MaxPages` max pages per notebook.
- `Config.RequireNotebookForSave` ownership check when saving.

## Notes
- Requires `qb-core`, `qb-inventory`, and `oxmysql`.
- Existing old single-page `content` rows are auto-read once as an imported page for backward compatibility.

## Database migration note
If you already had an older `notebook_notes` table without the `pages` column, this resource now auto-migrates it on start by adding `pages` for multi-page storage. You can also run this manually:

```sql
ALTER TABLE notebook_notes ADD COLUMN pages LONGTEXT NULL AFTER notebook_id;
```
