import '../lighting/lighting.css';
import { mountDome } from '../lighting/dome';
import { Edits } from '../lighting/edits';
import { EnvStore } from '../lighting/env-store';
import { mountPicture } from '../lighting/pictures';
import { mountPins } from '../lighting/pins';
import { mountSky } from '../lighting/sky';
import { mountStudio } from '../lighting/studio';
import { mountParams, type ParamTable } from '../params';
import { engineNote, pageHead, section, type PageMount } from './page';

export const ENVIRONMENT_TABLE: ParamTable = {
  source: 'environment',
  rows: [
    { label: 'Background', command: 'environment.set', field: 'mode', kind: 'select', options: [['sky', 'Sky'], ['studio', 'Studio backdrop'],['color', 'Colour'], ['transparent', 'Transparent']], fallback: 'sky' },
    { label: 'Colour', command: 'environment.set', field: 'color', kind: 'color', fallback: '#808080', showWhen: { field: 'mode', equals: 'color' } },
    { label: 'Rotation', command: 'environment.set', field: 'rotation_deg', kind: 'number', min: -180, max: 180, step: 1, unit: '°', fallback: 0 },
    { label: 'Brightness', command: 'environment.set', field: 'intensity', kind: 'number', min: 0, max: 20, step: 0.01, fallback: 1 },
  ],
};

export const mountEnvironmentPage: PageMount = (host, ws) => {
  pageHead(host, 'Environment');
  const offNote = engineNote(host, ws);
  const offEnv = mountParams(section(host, 'Background'), ws, ENVIRONMENT_TABLE);
  const edits = new Edits(ws);
  const store = new EnvStore(ws);
  const parts = [
    mountSky(section(host, 'Sky'), ws, edits),
    mountStudio(section(host, 'Studio presets'), ws, edits),
    mountPins(section(host, 'Pins'), ws, edits, store),
    mountDome(section(host, 'Finite dome'), ws, edits, store),
    mountPicture(section(host, 'Backplate'), ws, edits, store, 'backplate'),
    mountPicture(section(host, 'Background image'), ws, edits, store, 'background'),
  ];
  return () => { offNote(); offEnv(); for (const p of parts) p.dispose(); store.dispose(); };
};
