import { el, q, setHidden, setText, setValue } from '../../shell/dom';
import { t } from '../../i18n';
import { service, type AppChoice } from './service';

const APPS: [string, string][] = [['formsculpt', 'FormSculpt'], ['formfabric', 'FormFabric'], ['formsurface', 'FormSurface'], ['formcad', 'FormCAD'], ['formblocks', 'FormBlocks']];

export function settingsPage(host: HTMLElement): void {
  const root = el(`<div class="fsh-handoff-settings">
  <p class="fsh-note">FormShot watches the GoF folder and FormSurface's exports while this window is open. When a Form app hands something over, FormShot asks here before opening it.</p>
  <div class="fsh-handoff-apps"></div>
  <div class="fsh-handoff-sources fsh-note fsh-selectable" data-no-i18n></div>
  <p class="fsh-handoff-error" role="status" hidden>The FormShot service is not reachable, so these choices cannot be read or changed now.</p>
</div>`);
  const apps = q(root, '.fsh-handoff-apps');
  const error = q(root, '.fsh-handoff-error');
  const selects = new Map<string, HTMLSelectElement>();
  const portal = new Map<string, HTMLElement>();
  for (const [id, name] of APPS) {
    const r = el(`<label class="fsh-handoff-app"><span class="fsh-handoff-app-who"><span class="fsh-handoff-app-name" data-no-i18n></span><span class="fsh-note fsh-handoff-portal" hidden>Installed through FormPortal</span></span><select class="fsh-input fsh-handoff-app-choice">
  <option value="ask">Ask each time</option>
  <option value="allowed">Always allow</option>
  <option value="blocked">Block</option>
</select></label>`);
    setText(q(r, '.fsh-handoff-app-name'), name);
    const s = q<HTMLSelectElement>(r, 'select');
    s.setAttribute('aria-label', t('Hand-offs from {app}', { app: name }));
    s.addEventListener('change', () => {
      void service.setApp(id, s.value as AppChoice).then(() => setHidden(error, true), () => { setHidden(error, false); void read(); });
    });
    selects.set(id, s);
    portal.set(id, q(r, '.fsh-handoff-portal'));
    apps.appendChild(r);
  }
  const read = async (): Promise<void> => {
    try {
      const reply = await service.offers();
      for (const [id, s] of selects) setValue(s, reply.apps[id] ?? 'ask');
      for (const [id, note] of portal) setHidden(note, reply.portal?.[id] !== true);
      setText(q(root, '.fsh-handoff-sources'), reply.sources.map((x) => `${t(x.label)}: ${x.folder}${x.found ? '' : ` (${t('not found')})`}`).join('\n'));
      setHidden(error, true);
    } catch {
      setHidden(error, false);
    }
  };
  host.appendChild(root);
  void read();
}
