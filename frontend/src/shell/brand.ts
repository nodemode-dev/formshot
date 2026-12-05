export const APP_ID = 'formshot';
export const APP_NAME = 'FormShot';
export const APP_IDENTIFIER = 'ai.nodemode.formshot';
export const PROJECT_EXTENSION = '.fshot';

export const BRAND_IMAGE = '/formshot-icon.png';

export function brandMark(size: number, label = APP_NAME): string {
  return `<img class="fsh-mark" src="${BRAND_IMAGE}" width="${size}" height="${size}" alt="${label}" decoding="sync" draggable="false">`;
}
