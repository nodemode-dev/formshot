import '../configurator/configurator.css';
import { el, setClass, setHidden, setText } from '../../shell/dom';
import { t } from '../../i18n';
import { choiceOf, movedOptions, optionOf, type Moved } from '../configurator/model';
import { mountOptions } from '../configurator/options';
import { CONFIG_CMD, ConfigStore } from '../configurator/store';
import { engineNote, pageHead, section, type PageMount } from './page';

const BARRIER = 'history.barrier';

export const mountConfiguratorPage: PageMount = (host, ws) => {
  const store = new ConfigStore(ws);
  pageHead(host, 'Configurator');
  const offNote = engineNote(host, ws);
  const status = el('<p class="fsh-cfg-status" role="status" data-no-i18n></p>');
  const error = el('<p class="fsh-ws-note fsh-cfg-error" role="alert" hidden></p>');
  host.append(status, error);

  let moved: Moved[] = [];
  let said = '';
  let busy = false;

  const optionsHost = section(host, 'Options');
  const options = mountOptions(optionsHost, ws, store, {
    moved: () => moved,
    picked: (option, choice) => { void pick(option, choice); },
  });

  const movedText = (list: readonly Moved[]): string => {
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

  const paint = (): void => { paintStatus(); options.update(); };

  const visible = (): void => store.setVisible(!host.hidden && ws.ctx.shell.isOpen('inspector'));
  const watch = new MutationObserver(visible);
  watch.observe(host, { attributes: true, attributeFilter: ['hidden'] });
  const offLayout = ws.ctx.shell.onLayout(visible);
  const offs = [store.onChange(paint), ws.client.onState(paint)];
  visible();
  paint();
  return () => { watch.disconnect(); offLayout(); offNote(); options.dispose(); for (const off of offs) off(); store.dispose(); };
};
