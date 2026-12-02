import { defineConfig } from 'vite';

const FRONTEND_PORT = 5300;
const PREVIEW_PORT = 5301;
const SERVICE = 'http://127.0.0.1:8300';

export default defineConfig({
  root: '.',
  publicDir: 'public',
  build: { outDir: 'dist', target: 'es2022' },
  server: {
    host: false,
    port: FRONTEND_PORT,
    strictPort: true,
    proxy: { '/api': { target: SERVICE, ws: true } },
  },
  preview: {
    host: false,
    port: PREVIEW_PORT,
    strictPort: true,
    proxy: { '/api': { target: SERVICE, ws: true } },
  },
});
