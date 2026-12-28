import { defineConfig, devices, type PlaywrightTestConfig } from '@playwright/test';

import { backendFolder, findPython } from './scripts/backend.mjs';

// Set E2E_BASE_URL to test an application that is already running, such as the containers.
const runningApp = process.env.E2E_BASE_URL;

const API = 'http://127.0.0.1:5001';
const WEB = 'http://localhost:4173';

// Uses a browser that is already installed, so nothing extra is downloaded.
const channel = process.env.E2E_BROWSER ?? (process.platform === 'win32' ? 'msedge' : 'chrome');

/** Separate ports and the separate test database keep your development data untouched. */
function localServers(): PlaywrightTestConfig['webServer'] {
  const python = findPython();
  return [
    {
      command: `"${python}" -m flask db upgrade && "${python}" -m flask run --port 5001`,
      cwd: backendFolder,
      env: { POSTGRES_DB: 'cloudops_test', APP_ENV: 'development', LOG_LEVEL: 'WARNING' },
      url: `${API}/ready`,
      reuseExistingServer: false,
    },
    {
      command: 'npm run build && npm run preview',
      env: { API_URL: API },
      url: WEB,
      reuseExistingServer: false,
    },
  ];
}

export default defineConfig({
  testDir: 'e2e',
  workers: 1,
  forbidOnly: Boolean(process.env.CI),
  reporter: 'list',
  use: {
    baseURL: runningApp ?? WEB,
    channel,
    screenshot: 'only-on-failure',
    trace: 'retain-on-failure',
  },
  projects: [
    { name: 'desktop', use: { viewport: { width: 1280, height: 800 } } },
    { name: 'phone', use: { ...devices['Pixel 7'], channel } },
  ],
  webServer: runningApp ? undefined : localServers(),
});
