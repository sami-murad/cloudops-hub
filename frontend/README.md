# Frontend

React and TypeScript, built with Vite. Run the commands from the repository's main folder in
Windows PowerShell. Set up the [backend](../backend/README.md) first.

## Run

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\dev.ps1
```

This starts PostgreSQL, opens a second window for the API, and starts the web application at
<http://localhost:5173>. Press `Ctrl+C` in each window to stop.

## Test

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\test-frontend.ps1
```

The browser tests use Microsoft Edge, which Windows already has. They start their own servers on
ports 5001 and 4173, and use only the test database. Do not run them at the same time as the backend
tests, because both use that database. To use Chrome, first run `$env:E2E_BROWSER = 'chrome'`.

## How it works

- **Same address for pages and API.** Vite passes `/api` on to Flask, as CloudFront will on AWS.
  The browser therefore needs no cross-origin permissions.
- **Sessions.** The access token stays in memory. After a reload, the HttpOnly cookie gets a new
  one. Several requests share one refresh, and other tabs wait for their turn.
- **API types.** `src/api/schema.d.ts` is generated from the backend's description. After changing
  an endpoint, run `npm run api:update` in this folder. A backend test fails if you forget.
- **Design.** Colour always means task status. The strip shows one bar for each task.

## Folders

| Path              | Content                                                 |
| ----------------- | ------------------------------------------------------- |
| `src/api/`        | Requests, session and generated types                   |
| `src/components/` | Shared parts of the screens                             |
| `src/pages/`      | One file for each screen                                |
| `e2e/`            | Tests in a real browser, including accessibility checks |
