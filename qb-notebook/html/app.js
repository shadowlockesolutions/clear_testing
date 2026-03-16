const app = document.getElementById('app');
const notebookIdEl = document.getElementById('notebook-id');
const pageListEl = document.getElementById('page-list');
const pageTitleEl = document.getElementById('page-title');
const contentEl = document.getElementById('content');
const importOfferEl = document.getElementById('import-offer');
const importSummaryEl = document.getElementById('import-summary');

let notebookId = null;
let pages = [];
let activePageId = null;
let limits = {
  maxCharacters: 8000,
  maxTitleLength: 60,
  maxPages: 100
};
let pendingImport = null;

const postNui = async (action, data = {}) => {
  const resourceName = window.GetParentResourceName();
  const response = await fetch(`https://${resourceName}/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data)
  });

  return response.json();
};

const createLocalPage = (title = null, content = '') => ({
  id: `local-${Date.now()}-${Math.floor(Math.random() * 10000)}`,
  title: (title || `Page ${pages.length + 1}`).slice(0, limits.maxTitleLength),
  content: (content || '').slice(0, limits.maxCharacters)
});

const getActivePage = () => pages.find((p) => p.id === activePageId) || null;

const renderPageList = () => {
  pageListEl.innerHTML = '';

  pages.forEach((page, index) => {
    const li = document.createElement('li');
    li.textContent = `${index + 1}. ${page.title || `Page ${index + 1}`}`;
    li.classList.toggle('active', page.id === activePageId);
    li.addEventListener('click', () => {
      persistActivePageEdits();
      activePageId = page.id;
      renderEditor();
      renderPageList();
    });
    pageListEl.appendChild(li);
  });
};

const renderEditor = () => {
  const page = getActivePage();
  if (!page) {
    pageTitleEl.value = '';
    contentEl.value = '';
    return;
  }

  pageTitleEl.value = page.title || '';
  contentEl.value = page.content || '';
};

const persistActivePageEdits = () => {
  const page = getActivePage();
  if (!page) return;

  page.title = pageTitleEl.value.slice(0, limits.maxTitleLength) || 'Untitled';
  page.content = contentEl.value.slice(0, limits.maxCharacters);
};

const setPages = (incomingPages = []) => {
  pages = Array.isArray(incomingPages) ? incomingPages.map((page, idx) => ({
    id: String(page.id || `page-${idx + 1}`),
    title: String(page.title || `Page ${idx + 1}`).slice(0, limits.maxTitleLength),
    content: String(page.content || '').slice(0, limits.maxCharacters)
  })) : [];

  if (pages.length === 0) {
    pages.push(createLocalPage('Page 1', ''));
  }

  if (!pages.some((p) => p.id === activePageId)) {
    activePageId = pages[0].id;
  }

  renderPageList();
  renderEditor();
};

const openUi = (data) => {
  notebookId = data.notebookId;
  notebookIdEl.textContent = `ID: ${notebookId}`;
  app.classList.remove('hidden');

  limits = {
    maxCharacters: Number(data.maxCharacters || 8000),
    maxTitleLength: Number(data.maxTitleLength || 60),
    maxPages: Number(data.maxPages || 100)
  };

  contentEl.maxLength = limits.maxCharacters;
  pageTitleEl.maxLength = limits.maxTitleLength;

  setPages(data.pages || []);
};

const closeUi = () => {
  app.classList.add('hidden');
  notebookId = null;
  pages = [];
  activePageId = null;
  pendingImport = null;
  importOfferEl.classList.add('hidden');
};

window.addEventListener('message', (event) => {
  const { action, data } = event.data;

  if (action === 'open') {
    openUi(data);
  }

  if (action === 'close') {
    closeUi();
  }

  if (action === 'syncPages') {
    setPages((data && data.pages) || []);
  }

  if (action === 'offerImport') {
    pendingImport = data;
    importSummaryEl.textContent = `Import note "${data.title}" into this notebook?`;
    importOfferEl.classList.remove('hidden');
  }
});

document.getElementById('new-page').addEventListener('click', () => {
  if (pages.length >= limits.maxPages) return;

  persistActivePageEdits();
  const page = createLocalPage();
  pages.push(page);
  activePageId = page.id;
  renderPageList();
  renderEditor();
});

document.getElementById('delete-page').addEventListener('click', () => {
  if (pages.length <= 1) return;

  pages = pages.filter((p) => p.id !== activePageId);
  activePageId = pages[0].id;
  renderPageList();
  renderEditor();
});

document.getElementById('save').addEventListener('click', async () => {
  persistActivePageEdits();
  await postNui('saveNotebook', { pages });
});

document.getElementById('create-note-item').addEventListener('click', async () => {
  persistActivePageEdits();
  const page = getActivePage();
  if (!page) return;

  await postNui('createNoteItem', {
    title: page.title,
    content: page.content
  });
});

document.getElementById('import-note').addEventListener('click', async () => {
  if (!pendingImport) return;
  await postNui('importNote', { noteSlot: pendingImport.noteSlot });
  pendingImport = null;
  importOfferEl.classList.add('hidden');
});

document.getElementById('dismiss-import').addEventListener('click', () => {
  pendingImport = null;
  importOfferEl.classList.add('hidden');
});

document.getElementById('close').addEventListener('click', async () => {
  await postNui('close');
});

pageTitleEl.addEventListener('input', () => {
  persistActivePageEdits();
  renderPageList();
});

contentEl.addEventListener('input', () => {
  persistActivePageEdits();
});

document.addEventListener('keyup', async (event) => {
  if (event.key === 'Escape') {
    await postNui('close');
  }
});
