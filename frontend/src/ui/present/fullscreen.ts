import { inTauri } from '../../shell/dom';

export class FullScreen {
  on = false;
  private viaWindow = false;
  private fns = new Set<() => void>();

  constructor() {
    document.addEventListener('fullscreenchange', () => {
      if (this.viaWindow) return;
      const now = document.fullscreenElement !== null;
      if (now !== this.on) { this.on = now; this.changed(); }
    });
  }

  onChange(fn: () => void): () => void { this.fns.add(fn); return () => { this.fns.delete(fn); }; }

  async set(on: boolean): Promise<void> {
    if (on === this.on) return;
    if (inTauri() && (on || this.viaWindow)) {
      try {
        const { getCurrentWindow } = await import('@tauri-apps/api/window');
        await getCurrentWindow().setFullscreen(on);
        this.viaWindow = on;
        this.on = on;
        this.changed();
        return;
      } catch (err) {
        this.viaWindow = false;
        console.warn('the window did not change full screen', err);
      }
    }
    if (on) await document.documentElement.requestFullscreen({ navigationUI: 'hide' });
    else if (document.fullscreenElement) await document.exitFullscreen();
    const now = document.fullscreenElement !== null;
    if (now !== this.on) { this.on = now; this.changed(); }
  }

  private changed(): void { for (const fn of this.fns) fn(); }
}
