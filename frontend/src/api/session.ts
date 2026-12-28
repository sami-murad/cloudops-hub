import type { components } from './schema';

type Session = components['schemas']['Session'];
type User = Session['user'];

/**
 * The access token stays in memory, so other scripts cannot read it from browser storage.
 * After a reload, the HttpOnly refresh cookie gets a new one.
 */
let accessToken: string | null = null;
let refreshing: Promise<User | null> | null = null;
let listener: (user: User | null) => void = () => undefined;

/** Calls `onChange` when the session starts, ends or changes to another user. */
export function watchSession(onChange: (user: User | null) => void): () => void {
  listener = onChange;
  return () => {
    listener = () => undefined;
  };
}

export function startSession(session: Session): void {
  accessToken = session.access_token;
  listener(session.user);
}

export function clearSession(): void {
  accessToken = null;
  listener(null);
}

/**
 * Gets a new access token. Each refresh cookie works once, so requests in this tab share one
 * refresh, and a browser lock makes other tabs wait for their turn.
 *
 * Returns null when the user is signed out. Throws when the server cannot answer, because a
 * short network problem must not sign anybody out.
 */
export function refreshSession(): Promise<User | null> {
  refreshing ??= withLock(async () => {
    const response = await fetch('/api/auth/refresh', { method: 'POST' });
    if (response.status === 401) {
      clearSession();
      return null;
    }
    if (!response.ok) throw new Error('The session could not be checked');
    const session = (await response.json()) as Session;
    startSession(session);
    return session.user;
  }).finally(() => {
    refreshing = null;
  });
  return refreshing;
}

function withLock<T>(work: () => Promise<T>): Promise<T> {
  // Browsers offer locks only on HTTPS and localhost.
  if (!('locks' in navigator)) return work();
  return navigator.locks.request('cloudops-session', work) as Promise<T>;
}

function send(request: Request): Promise<Response> {
  const copy = request.clone();
  if (accessToken) copy.headers.set('Authorization', `Bearer ${accessToken}`);
  return fetch(copy);
}

/** Adds the access token. If it has expired, gets a new one and repeats the request once. */
export async function authorizedFetch(request: Request): Promise<Response> {
  const usedToken = accessToken;
  const response = await send(request);
  const isAuthCall = /\/api\/auth\/(login|register|logout)$/.test(new URL(request.url).pathname);
  if (response.status !== 401 || isAuthCall) return response;

  // Another request may already have replaced the token while this one was waiting.
  if (accessToken === usedToken && !(await refreshSession())) return response;
  return send(request);
}
