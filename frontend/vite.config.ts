import react from '@vitejs/plugin-react';
import { defineConfig } from 'vitest/config';

// The browser talks only to this server, which passes /api on to Flask. Cookies and
// addresses therefore work the same way in development and after deployment.
const apiProxy = { '/api': process.env.API_URL ?? 'http://127.0.0.1:5000' };

export default defineConfig({
  plugins: [react()],
  server: { port: 5173, strictPort: true, proxy: apiProxy },
  preview: { port: 4173, strictPort: true, proxy: apiProxy },
  test: {
    environment: 'jsdom',
    include: ['src/**/*.test.{ts,tsx}'],
    setupFiles: ['src/test/setup.ts'],
    restoreMocks: true,
    coverage: {
      include: ['src/**/*.{ts,tsx}'],
      exclude: ['src/test/**', 'src/api/schema.d.ts', 'src/main.tsx'],
      thresholds: { lines: 75, statements: 75 },
    },
  },
});
