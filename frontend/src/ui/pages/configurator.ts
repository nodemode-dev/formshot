import '../configurator/configurator.css';
import { el, escapeHtml, setClass, setHidden, setPressed, setText, setTitle } from '../../shell/dom';
import { icon } from '../../shell/icons';
import { t } from '../../i18n';
import { choiceOf, movedOptions, optionOf, type Moved } from '../configurator/model';
import { mountOptions } from '../configurator/options';
import { mountRules, problemList } from '../configurator/rules';
import { ChoiceSheet } from '../configurator/sheet';
import { mountFooter } from '../configurator/footer';
import { registerTemplates } from '../templates';
import { CONFIG_CMD, ConfigStore } from '../configurator/store';
import { engineNote, pageHead, section, type PageMount } from './page';

const BARRIER = 'history.barrier';

registerTemplates();

export const mountConfiguratorPage: PageMount = (host, ws) => {
  const store = new ConfigStore(ws);
  host.classList.add('fsh-cfg-page');
  const head = pageHead(host, 'Configurator');
  const editBtn = el<HTMLButtonElement>(`<button type="button" class="fsh-btn is-sm fsh-cfg-edit" aria-pressed="false">${icon('sliders', 14)}<span>${escapeHtml(t('Edit options'))}</span></button>`);
  head.appendChild(editBtn);
  const offNote = engineNote(host, ws);
  const status = el('<p class="fsh-cfg-status" role="status" data-no-i18n></p>');
  const error = el('<p class="fsh-ws-note fsh-cfg-error" role="alert" hidden></p>');
  const general = el('<ul class="fsh-cfg-problems fsh-cfg-general" hidden></ul>');
  host.append(status, error, general);

  const send = async (name: string, args: Record<string, unknown>): Promise<unknown> => {
    const out = await ws.run(name, args);
    if (out !== undefined && ws.canRun(BARRIER)) await ws.client.dispatch(BARRIER, {}).catch(() => undefined);
    return out;
  };

  let editing = false;
  const setEditing = (on: boolean): void => {
    editing = on;
    setClass(host, 'is-editing', on);
    setPressed(editBtn, on);
    setTitle(editBtn, on ? t('Stop editing the options and rules') : t('Edit the options, choices and rules'));
    if (!on) sheet.close();
    options.update();
  };
  editBtn.addEventListener('click', () => setEditing(!editing));

  let moved: Moved[] = [];
  let said = '';
  let busy = false;

  const optionsHost = section(host, 'Options');
  const sheet = new ChoiceSheet(ws, store, send);
  const options = mountOptions(optionsHost, ws, store, {
    moved: () => moved,
    picked: (option, choice) => { void pick(option, choice); },
    editing: () => editing,
    editChoice: (option, choice) => sheet.open(option, choice, host),
    send,
  });

  const rules = mountRules(section(host, 'Rules'), ws, store, send);
  const footer = mountFooter(section(host, 'Every configuration'), ws, store);
  setEditing(false);

  const movedText =(list: readonly Moved[]): string => {
    const s = store.state;
    return list.map((m) => t('{option} to {choice}', { option: optionOf(s, m.option)?.name ?? m.option, choice: (m.to && choiceOf(s, m.option, m.to)?.name) || '' })).join(', ');
  };

  const paintStatus = (): void => {
    const s = store.state;
    moved = moved.filter((m) => optionOf(s, m.option)?.current === m.to);
    if (said && !moved.length) said = '';
    let text = said;
    if (!text && store.loaded && s.name) text = s.valid ? t('Current configuration: {name}', { name: s.name }) : t('Current configuration: {name} (breaks a rule)', { name: s.name });
    setText(status, text);
    setClass(status, 'is-moved', said !== '');
    setText(error, store.error);
    setHidden(error, store.error === '');
  };

  const pick = async (option: string, choice: string): Promise<void> => {
    if (busy || !ws.canRun(CONFIG_CMD.select)) return;
    busy = true;
    const before = store.state;
    try {
      const out = await ws.run(CONFIG_CMD.select, { option, choice });
      if (out === undefined) return;
      if (ws.canRun(BARRIER)) await ws.client.dispatch(BARRIER, {}).catch(() => undefined);
      const after = await store.fetchState();
      moved = movedOptions(before, after, option);
      const picked = choiceOf(after, option, choice)?.name ?? choice;
      said = moved.length ? t('{choice} moved {list} to keep the rules.', { choice: picked, list: movedText(moved) }) : '';
      store.state = after;
      options.update();
      paintStatus();
    } finally {
      busy = false;
    }
  };

  const paint = (): void => {
    paintStatus();
    options.update();
    rules.update();
    footer.update();
    problemList(general, store.problems.filter((p) => p.option === null && p.rule === null));
  };

  const visible = (): void => store.setVisible(!host.hidden && ws.ctx.shell.isOpen('inspector'));
  const watch = new MutationObserver(visible);
  watch.observe(host, { attributes: true, attributeFilter: ['hidden'] });
  const offLayout = ws.ctx.shell.onLayout(visible);
  const offs = [store.onChange(paint), ws.client.onState(paint)];
  visible();
  paint();
  return () => { watch.disconnect(); offLayout(); offNote(); options.dispose(); rules.dispose(); sheet.dispose(); footer.dispose(); for (const off of offs) off(); store.dispose(); };
};
