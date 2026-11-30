import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

const adminRoot = path.dirname(fileURLToPath(import.meta.url));

/**
 * Vite config for the admin-only E-Vouchers console.
 *
 * `npm run build` from the project root resolves this file, builds the app in
 * `admin/` and writes static assets to `admin/dist` (served by server/app.js).
 * The dev server keeps /api same-origin and proxies it to the local API.
 */
export default defineConfig({
  root: adminRoot,
  plugins: [react()],
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    sourcemap: false,
    target: 'es2020',
  },
  server: {
    port: 5173,
    strictPort: true,
    proxy: {
      '/api': {
        target: 'http://localhost:8787',
        changeOrigin: true,
      },
    },
  },
  preview: {
    port: 4173,
    strictPort: true,
  },
});
