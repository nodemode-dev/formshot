import '../transport/transport.css';
import { api } from '../../shell/api';
import { events } from '../../shell/events';
import { el, q, setAttr, setHidden, setText, setTitle } from '../../shell/dom';
import { t } from '../../i18n';
import { cpuOnlyText, features } from '../transport/features';
import { cpuBadge } from '../transport/badge';
import { Check, section } from './fields';
import { errorText } from './store';
import type { RenderWindow } from './window';

const SET = 'render.set_settings';

export function mountTransport(win: RenderWindow): void {
  const sec = section('Light transport', 'fsh-render-transport');
  const spectral = new Check('Spectral rendering', (on) => void send(on), 'fsh-tr-spectral');
  const badge = cpuBadge();
  spectral.el.appendChild(badge.el);
  const help = el('<p class="fsh-tr-help">Traces wavelengths of light instead of red, green and blue: accurate dispersion and colour, but slower to clear up. CPU engine only for now.</p>');
  const note = el('<p class="fsh-tr-note" role="status" aria-live="polite" data-no-i18n></p>');
  const err = el('<p class="fsh-tr-error" role="alert" data-no-i18n></p>');
  sec.append(spectral.el, help, note, err);
  let sending = false;
  let failure = '';

  const paint = (): void => {
    const on = features.spectralOn();
    spectral.set(on === true);
    spectral.disable(sending || !features.available || on === null);
    const refused = features.refusedList();
    badge.set(features.refused('spectral'));
    const text = refused.length ? cpuOnlyText(refused) : '';
    setText(note, text);
    setTitle(note, text);
    setAttr(note, 'data-on', text ? 'true' : null);
    const e = failure || (!features.available && features.loaded ? t('This engine does not report light transport features.') : '');
    setText(err, e);
    setHidden(err, e === '');
  };

  const send = async (on: boolean): Promise<void> => {
    if (sending) return;
    sending = true;
    failure = '';
    features.setSpectral(on);
    try {
      await api.dispatch(SET, { values: { transport: { spectral: { enabled: on } } } }, { timeoutMs: 20000 });
      events.emit({ type: 'document.changed', source: 'render' });
    } catch (e) {
      failure = t('Spectral rendering could not be changed: {reason}', { reason: errorText(e) });
      features.setSpectral(!on);
    } finally {
      sending = false;
      features.schedule(0);
      paint();
    }
  };

  features.onChange(paint);
  let release: (() => void) | null = null;
  win.onOpen((open) => {
    if (open && !release) release = features.use();
    else if (!open && release) { release(); release = null; }
  });
  paint();
  queueMicrotask(() => win.settings.appendChild(sec));
}
