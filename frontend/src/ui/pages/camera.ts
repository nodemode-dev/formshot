import { mountParams, type ParamTable } from '../params';
import { engineNote, pageHead, section, type PageMount } from './page';

export const CAMERA_TABLE: ParamTable = {
  source: 'camera',
  rows: [
    { label: 'Focal length', command: 'camera.set', field: 'focal_length_mm', kind: 'number', min: 4, max: 1200, step: 1, unit: 'mm', fallback: 50 },
    { label: 'f-number', command: 'camera.set', field: 'f_number', kind: 'number', min: 0.5, max: 64, step: 0.1, fallback: 8 },
    { label: 'Focus distance', command: 'camera.set', field: 'focus_distance_m', kind: 'number', min: 0.01, max: 10000, step: 0.01, unit: 'm', fallback: 2 },
  ],
};

export const mountCameraPage: PageMount = (host, ws) => {
  pageHead(host, 'Camera');
  const offNote = engineNote(host, ws);
  const offLens = mountParams(section(host, 'Lens'), ws, CAMERA_TABLE);
  return () => { offNote(); offLens(); };
};
