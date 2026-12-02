export const APP_ID = 'formshot';
export const APP_NAME = 'FormShot';
export const APP_IDENTIFIER = 'ai.nodemode.formshot';
export const PROJECT_EXTENSION = '.fshot';

const MARK = '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M12 2.8 20 7.4v9.2L12 21.2 4 16.6V7.4z"/><circle cx="12" cy="12" r="3.4" fill="none" stroke="currentColor" stroke-width="1.6"/><path fill="currentColor" opacity=".55" d="M12 8.6a3.4 3.4 0 0 1 3.4 3.4H12z"/>';

export function brandMark(size: number, label = APP_NAME): string {
  return `<svg class="fsh-mark" viewBox="0 0 24 24" width="${size}" height="${size}" role="img" aria-label="${label}">${MARK}</svg>`;
}

export const BRAND_IMAGE = '/formshot-logo.svg';
