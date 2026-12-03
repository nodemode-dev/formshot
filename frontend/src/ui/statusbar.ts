import { el, q, setAttr, setText, setTitle } from '../shell/dom';
import { registerPanel } from '../shell/registry';
import { t } from '../i18n';
import type { Workspace } from './context';
import { showStacked, stackedHtml } from './stacked';
import { outputSize } from './viewport';

const MESSAGE_MS = 8000;

export function mountStatusbar(ws: Workspace): void {
  const { client, render, ctx } = ws;

  registerPanel({
    id: 'workspace.status',
    slot: 'status',
    order: 10,
    grow: true,
    title: 'Selection and messages',
    mount(host) {
      const root = el(`<div class="fsh-ws-status is-left">
<span class="fsh-ws-status-sel" data-no-i18n></span>
<span class="fsh-sep" aria-hidden="true"></span>
<span class="fsh-ws-status-msg" role="status" aria-live="polite"></span>
</div>`);
      host.appendChild(root);
      const sel = q(root, '.fsh-ws-status-sel');
      const msg = q(root, '.fsh-ws-status-msg');
      let timer: number | undefined;

      const paintSelection = (): void => {
        const s = client.summary;
        const ids = s?.selection ?? [];
        let text: string;
        if (!s) text = t('No scene');
        else if (ids.length === 0) text = t('Nothing selected');
        else if (ids.length === 1) {
          const n = s.nodes.find((x) => String(x.id) === String(ids[0]));
          text = n ? t('{name} selected', { name: n.name }) : t('1 selected');
        } else text = t('{n} selected', { n: ids.length });
        setText(sel, text);
      };

      client.onMessage((text, kind) => {
        setText(msg, text);
        setTitle(msg, text);
        setAttr(msg, 'data-kind', kind);
        window.clearTimeout(timer);
        timer = window.setTimeout(() => { setText(msg, ''); setTitle(msg, ''); }, MESSAGE_MS);
      });
      client.onSummary(paintSelection);
      client.onState(paintSelection);
      paintSelection();
    },
  });

  registerPanel({
    id: 'workspace.status-right',
    slot: 'status',
    order: 90,
    title: 'Engine status',
    mount(host) {
      const ENGINE_LABELS = { ready: t('Engine ready'), connecting: t('Connecting to the engine'), offline: t('Service not reachable'), unavailable: t('Engine not available') };
      const root = el(`<div class="fsh-ws-status is-right">
<span class="fsh-ws-status-engine"><span class="fsh-ws-dot"></span><span class="fsh-ws-status-engine-text fsh-ws-stack">${stackedHtml(ENGINE_LABELS)}</span></span>
<span class="fsh-sep" aria-hidden="true"></span>
<span class="fsh-ws-status-size fsh-tabular" data-no-i18n></span>
<span class="fsh-sep" aria-hidden="true"></span>
<span class="fsh-ws-status-version fsh-tabular" translate="no"></span>
</div>`);
      host.appendChild(root);
      const engine = q(root, '.fsh-ws-status-engine');
      const engineText = q(root, '.fsh-ws-status-engine-text');
      const size = q(root, '.fsh-ws-status-size');
      for (const [k, v] of [['data-cmd', 'render.outputSize'], ['role', 'button'], ['tabindex', '0'], ['title', 'Output Size...']]) size.setAttribute(k, v);
      setText(q(root, '.fsh-ws-status-version'), `v${ctx.version}`);

      const paint = (): void => {
        const state = client.state;
        const key = state === 'ready' ? (render.info.state === 'converging' || render.info.state === 'starting' ? 'busy' : 'settled')
          : state === 'connecting' ? 'busy' : 'off';
        setAttr(engine, 'data-state', key);
        showStacked(engineText, state);
        setTitle(engine, client.reason);
        const out = outputSize(ws);
        setText(size, `${out.width} × ${out.height}`);
      };
      client.onState(paint);
      client.onSummary(paint);
      render.onChange(paint);
      paint();
    },
  });
}
