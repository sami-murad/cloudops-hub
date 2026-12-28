// Finds the backend's Python, on Windows and on Linux.
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const backendFolder = fileURLToPath(new URL('../../backend/', import.meta.url));

export function findPython() {
  const python =
    process.env.BACKEND_PYTHON ??
    ['.venv/Scripts/python.exe', '.venv/bin/python']
      .map((path) => backendFolder + path)
      .find((path) => existsSync(path));
  if (!python) {
    throw new Error('Backend Python not found. Run scripts/setup-backend.ps1 first.');
  }
  return python;
}
