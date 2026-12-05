import { t } from '../../i18n';
import type { Inspection, Offer, SyncLink } from './service';

const ROLES: Record<string, string> = {
  base_colour: 'Base colour',
  roughness: 'Roughness',
  metalness: 'Metalness',
  normal: 'Normal',
  bump: 'Height',
  opacity: 'Opacity',
  emission: 'Emission',
  occlusion_roughness_metalness: 'Occlusion, roughness and metalness',
  other: 'Other maps',
};

export function appName(o: { app_name?: string | null; app?: string | null }): string {
  return o.app_name || o.app || t('another app');
}

export function kindText(i: Inspection): string {
  if (i.kind === 'map_folder') return i.materials_only ? t('Maps by role, without a mesh') : t('A mesh with maps by role');
  if (i.kind === 'gof_folder') return t('An object from the GoF folder');
  return t('A model file');
}

export function offerLine(o: Offer): string {
  if (o.source === 'formsurface') return t('{count} maps from FormSurface', { count: o.maps ?? 0 });
  if (typeof o.triangles === 'number') return t('{format} file, {count} triangles', { format: o.format.toUpperCase(), count: o.triangles.toLocaleString() });
  return t('{format} file', { format: o.format.toUpperCase() });
}

export function contentsText(i: Inspection): string {
  const c = i.contents;
  if (!c) return t('Not read yet');
  if (c.error) return c.error;
  if (i.materials_only) return t('{count} materials', { count: c.materials.length });
  return t('{meshes} meshes, {triangles} triangles, {materials} materials', {
    meshes: c.meshes, triangles: c.triangles.toLocaleString(), materials: c.materials.length,
  });
}

export function mapsText(i: Inspection): string {
  if (!i.maps.length) return t('None');
  const roles = i.roles.map((r) => t(ROLES[r] ?? 'Other maps'));
  return t('{count} maps: {roles}', { count: i.maps.length, roles: roles.join(', ') });
}

const PAUSED: Record<string, string> = {
  render: 'Paused while rendering',
  import: 'Paused while importing',
  group: 'Paused during an edit',
};

export function syncText(link: SyncLink | null | undefined): string {
  if (!link || !link.on) return t('Off');
  switch (link.state) {
    case 'waiting': return t('Change seen');
    case 'writing': return t('Being written');
    case 'syncing': return t('Updating...');
    case 'paused': return t(PAUSED[link.reason ?? ''] ?? 'Paused');
    case 'missing': return t('Source removed');
    case 'absent': return t('Not in this document');
    case 'blocked': return t('App blocked');
    case 'error': return t('Could not be read');
    default: return link.updated ? t('Updated {when}', { when: ago(link.updated) }) : t('Watching');
  }
}

export function ago(ms: number): string {
  const s = Math.max(0, Math.round((Date.now() - ms) / 1000));
  if (s < 60) return t('just now');
  if (s < 3600) return t('{n} min ago', { n: Math.round(s / 60) });
  if (s < 86400) return t('{n} h ago', { n: Math.round(s / 3600) });
  return t('{n} days ago', { n: Math.round(s / 86400) });
}
