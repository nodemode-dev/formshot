import { mountParams, type ParamTable } from '../params';
import { engineNote, pageHead, section, type PageMount } from './page';

export const ENVIRONMENT_TABLE: ParamTable = {
  source: 'environment',
  rows: [
    { label: 'Background', command: 'environment.set', field: 'mode', kind: 'select', options: [['sky', 'Sky'], ['color', 'Colour']], fallback: 'sky' },
    { label: 'Colour', command: 'environment.set', field: 'color', kind: 'color', fallback: '#808080', showWhen: { field: 'mode', equals: 'color' } },
    { label: 'Rotation', command: 'environment.set', field: 'rotation_deg', kind: 'number', min: -180, max: 180, step: 1, unit: '°', fallback: 0 },
    { label: 'Brightness', command: 'environment.set', field: 'intensity', kind: 'number', min: 0, max: 20, step: 0.01, fallback: 1 },
  ],
};

export const mountEnvironmentPage: PageMount = (host, ws) => {
  pageHead(host, 'Environment');
  const offNote = engineNote(host, ws);
  const offEnv = mountParams(section(host, 'Background'), ws, ENVIRONMENT_TABLE);
  return () => { offNote(); offEnv(); };
};
