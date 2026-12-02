import { el, escapeHtml } from '../../shell/dom';
import { t } from '../../i18n';
import { mountParams, type ParamTable } from '../params';
import { engineNote, pageHead, section, type PageMount } from './page';

export const IMAGE_TABLE: ParamTable = {
  source: 'image',
  rows: [
    { label: 'Exposure', command: 'image.set_style', field: 'exposure_ev', kind: 'number', min: -10, max: 10, step: 0.1, unit: 'EV', fallback: 0 },
    {
      label: 'Tone map', command: 'image.set_style', field: 'tone_map', kind: 'select', fallback: 'agx',
      options: [['agx', 'AgX'], ['aces', 'ACES'], ['neutral', 'PBR Neutral'], ['standard', 'Standard (clamp)']],
    },
  ],
};

export const RENDER_TABLE: ParamTable = {
  source: 'render',
  rows: [
    { label: 'Width', command: 'render.set_settings', field: 'width', kind: 'int', min: 16, max: 16384, step: 1, unit: 'px', fallback: 1920 },
    { label: 'Height', command: 'render.set_settings', field: 'height', kind: 'int', min: 16, max: 16384, step: 1, unit: 'px', fallback: 1080 },
    { label: 'Samples', command: 'render.set_settings', field: 'samples', kind: 'int', min: 1, max: 1000000, step: 1, fallback: 256 },
  ],
};

export const mountImagePage: PageMount = (host, ws) => {
  pageHead(host, 'Image');
  const offNote = engineNote(host, ws);
  const look = section(host, 'Look');
  const offLook = mountParams(look, ws, IMAGE_TABLE);
  look.appendChild(el(`<p class="fsh-ws-hint">${escapeHtml(t('Exposure and tone map change only the displayed picture. The render keeps its samples.'))}</p>`));
  const offRender = mountParams(section(host, 'Render settings'), ws, RENDER_TABLE);
  return () => { offNote(); offLook(); offRender(); };
};
