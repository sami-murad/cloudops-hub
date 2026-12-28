// Saves the backend's current API description as openapi.json.
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

import { backendFolder, findPython } from './backend.mjs';

const output = fileURLToPath(new URL('../openapi.json', import.meta.url));
execFileSync(findPython(), ['-m', 'flask', 'openapi', 'write', '--format=json', output], {
  cwd: backendFolder,
  stdio: 'inherit',
});
