import { vi } from 'vitest';

import type { Project, Task, User } from '../api/client';

type Reply = { status?: number; body?: unknown };
type Handler = Reply | ((body: unknown, url: URL) => Reply | Promise<Reply>);

/** Replaces the network. Keys look like 'GET /api/projects'. Unknown requests fail the test. */
export function mockServer(handlers: Record<string, Handler>) {
  const requests: { key: string; body: unknown; token: string | null; search: string }[] = [];
  vi.stubGlobal('fetch', async (input: Request | string, init?: RequestInit) => {
    const request = new Request(
      typeof input === 'string' ? new URL(input, location.origin) : input,
      init,
    );
    const url = new URL(request.url);
    const key = `${request.method} ${url.pathname}`;
    const text = await request.text();
    const body: unknown = text ? JSON.parse(text) : undefined;
    requests.push({ key, body, token: request.headers.get('Authorization'), search: url.search });
    const handler = handlers[key];
    if (!handler) throw new Error(`Unexpected request: ${key}`);
    const reply = typeof handler === 'function' ? await handler(body, url) : handler;
    const status = reply.status ?? 200;
    return new Response(status === 204 ? null : JSON.stringify(reply.body ?? {}), {
      status,
      headers: { 'Content-Type': 'application/json' },
    });
  });
  return requests;
}

const created = '2026-12-28T10:00:00+00:00';

export const user: User = {
  id: 'user-1',
  email: 'sana@example.com',
  name: 'Sana',
  role: 'user',
  is_active: true,
  created_at: created,
};

export const session = (account: User = user, token = 'token-1') => ({
  body: { access_token: token, token_type: 'Bearer', expires_in: 900, user: account },
});

export const project: Project = {
  id: 'project-1',
  owner_id: 'user-1',
  name: 'Website',
  description: '',
  task_counts: { total: 3, pending: 1, in_progress: 1, completed: 1 },
  created_at: created,
  updated_at: created,
};

export const task: Task = {
  id: 'task-1',
  project_id: 'project-1',
  title: 'Write tests',
  description: '',
  status: 'pending',
  due_date: null,
  created_at: created,
  updated_at: created,
};

export const page = <T>(...items: T[]) => ({
  body: { items, page: 1, page_size: 20, total: items.length },
});

export const stats = {
  body: {
    projects: 1,
    tasks: { total: 3, pending: 1, in_progress: 1, completed: 1, overdue: 1 },
    completion_percent: 33.3,
  },
};
