// Only injected by the loopback preview server. The release shell stays untouched.
(() => {
  const version = document.currentScript.dataset.version;
  const banner = document.createElement('div');
  banner.setAttribute('role', 'status');
  banner.style.cssText = 'position:fixed;z-index:10;bottom:8px;left:50%;transform:translateX(-50%);' +
    'background:#092f30;color:#fff1cf;padding:6px 14px;border-radius:12px;pointer-events:none;font-size:13px';
  banner.hidden = true;
  document.body.append(banner);
  document.title = 'Branch Rush · Live preview';

  const key = 'branch-rush-preview';
  const preview = window.branchRushPreview = {start: '', mode: ''};
  try {
    preview.start = sessionStorage.getItem(key) || '';
    sessionStorage.removeItem(key);
  } catch { /* Storage is optional. */ }

  const stream = new EventSource('/events');
  stream.onerror = () => {
    banner.textContent = 'Reconnecting to preview…';
    banner.hidden = false;
  };
  stream.onmessage = event => {
    const state = JSON.parse(event.data);
    if (state.version && state.version !== version) {
      stream.close();
      try { sessionStorage.setItem(key, preview.mode); } catch {}
      location.reload();
      return;
    }
    banner.textContent = state.status;
    banner.hidden = !state.status;
  };
})();
