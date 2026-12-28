const NOT_TYPED = ['button', 'checkbox', 'color', 'file', 'image', 'radio', 'range', 'reset', 'submit'];
const TYPED = `textarea, input:not(${NOT_TYPED.map((type) => `[type="${type}"]`).join(', ')}), .xterm`;

export function keepsBrowserMenu(event: Event): boolean {
  const at = event.composedPath()[0] as HTMLElement | undefined;
  if (!at || at.nodeType !== 1) return false;
  return at.isContentEditable || at.closest(TYPED) !== null || onSelectedText(event);
}

export function onSelectedText(event: Event): boolean {
  const at = event.composedPath()[0] as HTMLElement | undefined;
  const picked = at && at.nodeType === 1 ? at.ownerDocument.getSelection() : null;
  if (!at || !picked || picked.isCollapsed) return false;
  return picked.containsNode(at, false) || Array.from(at.childNodes).some((node) => node.nodeType === 3 && !!node.textContent?.trim() && picked.containsNode(node, true));
}

export function hideBrowserMenu(page: Document = document): void {
  if (/Android/.test(navigator.userAgent)) return;
  page.addEventListener('contextmenu', (event) => {
    if (!keepsBrowserMenu(event)) event.preventDefault();
  });
}
