import createClient from 'openapi-fetch';

import { authorizedFetch } from './session';
import type { components, paths } from './schema';

type Schemas = components['schemas'];
export type User = Schemas['User'];
export type Project = Schemas['Project'];
export type Task = Schemas['Task'];
export type TaskStatus = Task['status'];
export type TaskCounts = Schemas['TaskCounts'];
export type Dashboard = Schemas['Dashboard'];
export type Scope = 'own' | 'all';

export class ApiError extends Error {
  readonly status: number;
  /** Messages for single form fields, such as { email: 'Not a valid email address.' }. */
  readonly fields: Record<string, string>;

  constructor(status: number, message: string, fields: Record<string, string> = {}) {
    super(message);
    this.status = status;
    this.fields = fields;
  }
}

const FALLBACK: Record<number, string> = {
  413: 'That is too much text to save.',
  429: 'Too many attempts. Wait a few minutes, then try again.',
};

export function toApiError(status: number, body: unknown): ApiError {
  const { message, errors } = (body ?? {}) as {
    message?: string;
    errors?: { json?: Record<string, string[]> };
  };
  if (status === 422) {
    const entries = Object.entries(errors?.json ?? {}).map(([field, messages]) => [
      field,
      messages.join(' '),
    ]);
    return new ApiError(status, 'Check the highlighted fields.', Object.fromEntries(entries));
  }
  const usable = status < 500 && status !== 429 ? message : undefined;
  return new ApiError(
    status,
    usable ?? FALLBACK[status] ?? 'The server could not do that. Try again in a moment.',
  );
}

export const api = createClient<paths>({
  baseUrl: window.location.origin,
  fetch: authorizedFetch,
});

/** Returns the data of a successful call and throws an ApiError for any other result. */
export async function call<T>(
  request: Promise<{ data?: T; error?: unknown; response: Response }>,
): Promise<T> {
  const { data, error, response } = await request;
  if (!response.ok) throw toApiError(response.status, error);
  return data as T;
}

export function errorMessage(error: unknown): string {
  if (error instanceof ApiError) return error.message;
  return 'The server cannot be reached. Check your connection, then try again.';
}
