import { expect, test, vi } from 'vitest';

import { mockServer, session, stats, user } from '../test/server';
import { api, call } from './client';
import { refreshSession, startSession, watchSession } from './session';

const getStats = () => call(api.GET('/api/stats'));
const expired = { status: 401, body: { message: 'Expired' } };

function serverWithNewToken() {
  const requests = mockServer({
    'POST /api/auth/refresh': session(user, 'new'),
    'GET /api/stats': () => (requests.at(-1)?.token === 'Bearer new' ? stats : expired),
  });
  return requests;
}

test('an expired token is replaced once, even when several requests fail together', async () => {
  startSession(session(user, 'old').body as never);
  let token = 'old';
  const requests = mockServer({
    'POST /api/auth/refresh': () => {
      token = 'new';
      return session(user, 'new');
    },
    'GET /api/stats': () => (token === 'new' ? stats : expired),
  });
  const results = await Promise.all([getStats(), getStats(), getStats()]);
  expect(results).toEqual([stats.body, stats.body, stats.body]);
  expect(requests.filter(({ key }) => key === 'POST /api/auth/refresh')).toHaveLength(1);
});

test('the repeated request sends the new token', async () => {
  startSession(session(user, 'old').body as never);
  const requests = serverWithNewToken();
  await getStats();
  expect(requests.map(({ token }) => token)).toEqual(['Bearer old', null, 'Bearer new']);
});

test('a rejected refresh ends the session', async () => {
  startSession(session().body as never);
  const onChange = vi.fn();
  watchSession(onChange);
  mockServer({ 'POST /api/auth/refresh': expired, 'GET /api/stats': expired });
  await expect(getStats()).rejects.toMatchObject({ status: 401 });
  expect(onChange).toHaveBeenLastCalledWith(null);
});

test('a server problem during refresh does not sign the user out', async () => {
  const onChange = vi.fn();
  watchSession(onChange);
  mockServer({ 'POST /api/auth/refresh': { status: 503 } });
  await expect(refreshSession()).rejects.toThrow();
  expect(onChange).not.toHaveBeenCalled();
});

test('a wrong password does not try to refresh the session', async () => {
  const requests = mockServer({ 'POST /api/auth/login': expired });
  const body = { email: 'a@example.com', password: 'x' };
  await expect(call(api.POST('/api/auth/login', { body }))).rejects.toMatchObject({ status: 401 });
  expect(requests).toHaveLength(1);
});
