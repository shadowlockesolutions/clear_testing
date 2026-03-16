const app = document.getElementById('app');
const notebookIdEl = document.getElementById('notebook-id');
const contentEl = document.getElementById('content');
const targetIdEl = document.getElementById('target-id');

let maxCharacters = 8000;

const postNui = async (action, data = {}) => {
  const resourceName = window.GetParentResourceName();
  const response = await fetch(`https://${resourceName}/${action}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data)
  });

  return response.json();
};

window.addEventListener('message', (event) => {
  const { action, data } = event.data;

  if (action === 'open') {
    app.classList.remove('hidden');
    notebookIdEl.textContent = `ID: ${data.notebookId}`;
    contentEl.value = data.content || '';
    maxCharacters = Number(data.maxCharacters || 8000);
    contentEl.maxLength = maxCharacters;
  }

  if (action === 'close') {
    app.classList.add('hidden');
    notebookIdEl.textContent = '';
    contentEl.value = '';
    targetIdEl.value = '';
  }
});

document.getElementById('save').addEventListener('click', async () => {
  await postNui('save', { content: contentEl.value.slice(0, maxCharacters) });
});

document.getElementById('share').addEventListener('click', async () => {
  await postNui('share', { targetId: targetIdEl.value });
});

document.getElementById('close').addEventListener('click', async () => {
  await postNui('close');
});

document.addEventListener('keyup', async (event) => {
  if (event.key === 'Escape') {
    await postNui('close');
  }
});
