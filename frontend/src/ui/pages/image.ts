import { mountImage } from '../image';
import { mountParams, type ParamTable } from '../params';
import { engineNote, pageHead, section, type PageMount } from './page';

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
  const offImage = mountImage(host, host, ws);
  const offRender = mountParams(section(host, 'Render settings'), ws, RENDER_TABLE);
  return () => { offNote(); offImage(); offRender(); };
};
