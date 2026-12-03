import { setHidden } from '../../shell/dom';

export interface InlineName {
  begin(value: string): void;
  editing(): boolean;
}

export function inlineName(label: HTMLElement, input: HTMLInputElement, commit: (value: string) => void): InlineName {
  let start = '';
  let open = false;
  const end = (save: boolean): void => {
    if (!open) return;
    open = false;
    const v = input.value.trim();
    setHidden(input, true);
    setHidden(label, false);
    if (save && v && v !== start) commit(v);
  };
  input.addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Enter') { e.preventDefault(); end(true); label.closest<HTMLElement>('[tabindex]')?.focus(); }
    else if (e.key === 'Escape') { e.preventDefault(); end(false); label.closest<HTMLElement>('[tabindex]')?.focus(); }
  });
  input.addEventListener('blur', () => end(true));
  for (const type of ['click', 'dblclick', 'pointerdown'] as const) input.addEventListener(type, (e) => e.stopPropagation());
  return {
    begin: (value) => {
      start = value;
      input.value = value;
      open = true;
      setHidden(label, true);
      setHidden(input, false);
      input.focus();
      input.select();
    },
    editing: () => open,
  };
}
