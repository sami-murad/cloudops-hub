import '@testing-library/jest-dom/vitest';

import { cleanup } from '@testing-library/react';
import { afterEach, vi } from 'vitest';

import { clearSession } from '../api/session';

window.scrollTo = () => undefined;

// jsdom does not open modal windows. The browser tests cover the real behaviour.
HTMLDialogElement.prototype.showModal = function () {
  this.open = true;
};
HTMLDialogElement.prototype.close = function () {
  this.open = false;
};

afterEach(() => {
  cleanup();
  clearSession();
  vi.unstubAllGlobals();
});
