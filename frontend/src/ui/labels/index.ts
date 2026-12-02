import type { Workspace } from '../context';

export interface LabelsSection {
  show(material: string | null): void;
}

export function mountLabels(_host: HTMLElement, _ws: Workspace): LabelsSection {
  return { show: () => undefined };
}
