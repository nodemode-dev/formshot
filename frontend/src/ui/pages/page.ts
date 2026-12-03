import './page.css';
import { el, escapeHtml, q, setHidden, setText } from '../../shell/dom';
import { t } from '../../i18n';
import type { Workspace } from '../context';

export type PageMount = (host: HTMLElement, ws: Workspace) => void | (() => void);

export function pageHead(host: HTMLElement, title: string): HTMLElement {
  const head = el(`<header class="fsh-ws-page-head"><h2 class="fsh-ws-page-title">${escapeHtml(t(title))}</h2></header>`);
  host.appendChild(head);
  return head;
}

export function section(host: HTMLElement, title: string): HTMLElement {
  const node = el(`<section class="fsh-ws-section"><h3 class="fsh-ws-section-title">${escapeHtml(t(title))}</h3><div class="fsh-ws-section-body"></div></section>`);
  host.appendChild(node);
  return q(node, '.fsh-ws-section-body');
}

export function engineNote(host: HTMLElement, ws: Workspace): () => void {
  const note = el('<p class="fsh-ws-note" role="status" hidden></p>');
  const head = host.querySelector<HTMLElement>(':scope > .fsh-ws-page-head');
  if (head) { note.classList.add('fsh-ws-page-note'); head.appendChild(note); }
  else host.appendChild(note);
  const client = ws.client;
  const paint = (): void => {
    const text = client.state === 'offline' ? t('The FormShot service is not reachable')
      : client.state === 'unavailable' ? t('The engine is not available. Values show their defaults and cannot change yet.')
      : client.state === 'connecting' ? t('Waiting for the engine')
      : '';
    setText(note, text);
    setHidden(note, text === '');
  };
  paint();
  const offs = [client.onState(paint), client.onCatalogue(paint)];
  return () => { for (const off of offs) off(); };
}

export function emptyPage(title: string, line: string): PageMount {
  return (host) => {
    pageHead(host, title);
    host.appendChild(el(`<p class="fsh-ws-empty">${escapeHtml(t(line))}</p>`));
  };
}
