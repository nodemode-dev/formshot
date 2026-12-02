const CONCURRENCY = 3;
const RETRY_MS = 60000;

type Done = (ok: boolean) => void;

interface Job { url: string; waiters: Set<Done> }

export class ThumbLoader {
  private readonly loaded = new Set<string>();
  private readonly failed = new Map<string, number>();
  private readonly queue: Job[] = [];
  private readonly jobs = new Map<string, Job>();
  private running = 0;

  isLoaded(url: string): boolean { return this.loaded.has(url); }

  request(url: string, done: Done): () => void {
    if (this.loaded.has(url)) { done(true); return () => undefined; }
    const failedAt = this.failed.get(url);
    if (failedAt !== undefined && performance.now() - failedAt < RETRY_MS) { done(false); return () => undefined; }
    let job = this.jobs.get(url);
    if (!job) {
      job = { url, waiters: new Set() };
      this.jobs.set(url, job);
      this.queue.push(job);
    }
    job.waiters.add(done);
    const j = job;
    this.pump();
    return () => {
      j.waiters.delete(done);
      if (j.waiters.size) return;
      const i = this.queue.indexOf(j);
      if (i >= 0) { this.queue.splice(i, 1); this.jobs.delete(j.url); }
    };
  }

  private pump(): void {
    while (this.running < CONCURRENCY) {
      const job = this.queue.pop();
      if (!job) return;
      this.running++;
      void this.fetch(job.url).then((ok) => {
        this.running--;
        this.jobs.delete(job.url);
        if (ok) { this.loaded.add(job.url); this.failed.delete(job.url); } else this.failed.set(job.url, performance.now());
        for (const fn of job.waiters) fn(ok);
        this.pump();
      });
    }
  }

  private fetch(url: string): Promise<boolean> {
    return new Promise((resolve) => {
      const img = new Image();
      img.decoding = 'async';
      img.onload = () => {
        if (typeof img.decode === 'function') img.decode().then(() => resolve(true), () => resolve(true));
        else resolve(true);
      };
      img.onerror = () => resolve(false);
      img.src = url;
    });
  }
}
