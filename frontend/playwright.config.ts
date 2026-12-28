import { defineConfig, devices } from '@playwright/test';

import { backendFolder, python } from './scripts/backend.mjs';

// Separate ports and the separate test database keep your development data untouched.
const API = 'http://127.0.0.1:5001';
const WEB = 'http://localhost:4173';

export default defineConfig({
  testDir: 'e2e',
  workers: 1,
  forbidOnly: Boolean(process.env.CI),
  reporter: 'list',
  use: {
    baseURL: WEB,
    // Uses a browser that is already installed, so nothing extra is downloaded.
    channel: process.env.E2E_BROWSER ?? (process.platform === 'win32' ? 'msedge' : 'chrome'),
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
  },
  projects: [
    { name: 'desktop', use: { viewport: { width: 1280, height: 800 } } },
    { name: 'phone', use: { ...devices['Pixel 7'], channel: undefined } },
  ].map((project) => ({
    ...project,
    use: {
      ...project.use,
      channel: process.env.E2E_BROWSER ?? (process.platform === 'win32' ? 'msedge' : 'chrome'),
    },
  })),
  webServer: [
    {
      command: `"${python}" -m flask db upgrade && "${python}" -m flask run --port 5001`,
      cwd: backendFolder,
      env: { POSTGRES_DB: 'cloudops_test', APP_ENV: 'development' },
      url: `${API}/ready`,
      reuseExistingServer: false,
    },
    {
      command: 'npm run build && npm run preview',
      env: { API_URL: API },
      url: WEB,
      reuseExistingServer: false,
    },
  ],
});
