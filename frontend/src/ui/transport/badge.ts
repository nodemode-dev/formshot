import { el, setAttr, setClass, setTitle } from '../../shell/dom';
import { t } from '../../i18n';

export interface Badge {
  readonly el: HTMLElement;
  set(on: boolean, why?: string): void;
}

const CHIP = '<svg viewBox="0 0 24 24" width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="6" y="6" width="12" height="12" rx="2"/><path d="M9 2v4M15 2v4M9 18v4M15 18v4M2 9h4M2 15h4M18 9h4M18 15h4"/></svg>';

export function cpuBadge(): Badge {
  const node = el(`<span class="fsh-tr-badge" aria-hidden="true">${CHIP}<span class="fsh-tr-badge-text">CPU</span></span>`);
  let shown: boolean | null = null;
  return {
    el: node,
    set: (on, why) => {
      setTitle(node, on ? why ?? t('The GPU engine refuses this, so the picture renders on the CPU.') : '');
      if (shown === on) return;
      shown = on;
      setClass(node, 'is-on', on);
      setAttr(node, 'aria-hidden', on ? null : 'true');
      setAttr(node, 'role', on ? 'note' : null);
    },
  };
}
