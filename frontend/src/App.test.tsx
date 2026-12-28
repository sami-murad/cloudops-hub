import { render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router';
import { expect, test } from 'vitest';

import { App } from './App';
import { mockServer, page, project, session, stats, task, user } from './test/server';

const signedOut = { 'POST /api/auth/refresh': { status: 401 } };
const signedIn = {
  'POST /api/auth/refresh': session(),
  'GET /api/stats': stats,
  'GET /api/projects': page(project),
  'GET /api/projects/project-1': { body: project },
  'GET /api/projects/project-1/tasks': page(task),
};
const admin = { ...user, id: 'admin-1', name: 'Bilal', role: 'admin' as const };

function open(path: string) {
  render(
    <MemoryRouter initialEntries={[path]}>
      <App />
    </MemoryRouter>,
  );
  return userEvent.setup();
}

test('signing in returns to the page that was asked for', async () => {
  const requests = mockServer({ ...signedIn, ...signedOut, 'POST /api/auth/login': session() });
  const person = open('/projects/project-1');
  await person.type(await screen.findByLabelText('Email'), 'sana@example.com');
  await person.type(screen.getByLabelText('Password'), 'correct horse battery');
  await person.click(screen.getByRole('button', { name: 'Sign in' }));
  expect(await screen.findByRole('heading', { name: 'Website' })).toBeVisible();
  expect(requests.find(({ key }) => key === 'POST /api/auth/login')?.body).toEqual({
    email: 'sana@example.com',
    password: 'correct horse battery',
  });
});

test('a wrong password shows the reason and keeps the form', async () => {
  mockServer({
    ...signedOut,
    'POST /api/auth/login': { status: 401, body: { message: 'The email or password is wrong.' } },
  });
  const person = open('/');
  await person.type(await screen.findByLabelText('Email'), 'sana@example.com');
  await person.type(screen.getByLabelText('Password'), 'wrong');
  await person.click(screen.getByRole('button', { name: 'Sign in' }));
  expect(await screen.findByRole('alert')).toHaveTextContent('The email or password is wrong.');
  expect(screen.getByLabelText('Email')).toHaveValue('sana@example.com');
});

test('sign-up shows the server message beside the field', async () => {
  mockServer({
    ...signedOut,
    'POST /api/auth/register': {
      status: 422,
      body: { errors: { json: { password: ['Is too easy to guess.'] } } },
    },
  });
  const person = open('/sign-up');
  await person.type(await screen.findByLabelText('Name'), 'Sana');
  await person.type(screen.getByLabelText('Email'), 'sana@example.com');
  await person.type(screen.getByLabelText('Password'), 'aaaaaaaaaaaa');
  await person.click(screen.getByRole('button', { name: 'Create account' }));
  expect(await screen.findByText('Is too easy to guess.')).toBeVisible();
  expect(screen.getByLabelText('Password')).toBeInvalid();
});

test('when the server is down, the user can try again and is not signed out', async () => {
  let up = false;
  mockServer({ ...signedIn, 'POST /api/auth/refresh': () => (up ? session() : { status: 503 }) });
  const person = open('/');
  await screen.findByRole('heading', { name: 'The server cannot be reached' });
  up = true;
  await person.click(screen.getByRole('button', { name: 'Try again' }));
  expect(await screen.findByRole('heading', { name: '1 of 3 tasks done' })).toBeVisible();
});

test('the dashboard shows progress, and normal users see no administrator tools', async () => {
  mockServer(signedIn);
  open('/');
  expect(await screen.findByRole('heading', { name: '1 of 3 tasks done' })).toBeVisible();
  expect(
    screen.getAllByRole('img', { name: '1 completed, 1 in progress, 1 pending' }),
  ).not.toHaveLength(0);
  expect(await screen.findByRole('link', { name: 'Website' })).toBeVisible();
  expect(screen.queryByRole('link', { name: 'Users' })).toBeNull();
  expect(screen.queryByRole('group', { name: 'Show' })).toBeNull();
});

test('normal users cannot open the users page by its address', async () => {
  mockServer(signedIn);
  open('/users');
  expect(await screen.findByRole('heading', { name: 'Page not found' })).toBeVisible();
});

test('creating a project opens it', async () => {
  const requests = mockServer({
    ...signedIn,
    'POST /api/projects': { status: 201, body: project },
  });
  const person = open('/projects');
  await person.click(await screen.findByRole('button', { name: 'New project' }));
  await person.type(screen.getByLabelText('Name'), 'Website');
  await person.click(screen.getByRole('button', { name: 'Create project' }));
  expect(await screen.findByRole('button', { name: 'New task' })).toBeVisible();
  expect(requests.find(({ key }) => key === 'POST /api/projects')?.body).toEqual({
    name: 'Website',
    description: '',
  });
});

test('adding a task sends every field, and an empty due date as null', async () => {
  const requests = mockServer({
    ...signedIn,
    'POST /api/projects/project-1/tasks': { status: 201, body: task },
  });
  const person = open('/projects/project-1');
  await person.click(await screen.findByRole('button', { name: 'New task' }));
  await person.type(screen.getByLabelText('Title'), 'Ship it');
  await person.click(screen.getByRole('button', { name: 'Add task' }));
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
  expect(requests.find(({ key }) => key.startsWith('POST /api/projects/'))?.body).toEqual({
    title: 'Ship it',
    description: '',
    status: 'pending',
    due_date: null,
  });
});

test('changing a status saves only the status, and a failure is shown', async () => {
  let fail = false;
  const requests = mockServer({
    ...signedIn,
    'PATCH /api/tasks/task-1': () => (fail ? { status: 500 } : { body: task }),
  });
  const person = open('/projects/project-1');
  const status = await screen.findByLabelText('Status of Write tests');
  await person.selectOptions(status, 'completed');
  await waitFor(() =>
    expect(requests.find(({ key }) => key.startsWith('PATCH'))?.body).toEqual({
      status: 'completed',
    }),
  );
  fail = true;
  await waitFor(() => expect(status).toBeEnabled());
  await person.selectOptions(status, 'in_progress');
  expect(await screen.findByRole('alert')).toBeVisible();
  expect(status).toHaveValue('pending');
});

test('deleting a project asks first', async () => {
  const requests = mockServer({ ...signedIn, 'DELETE /api/projects/project-1': { status: 204 } });
  const person = open('/projects/project-1');
  await person.click(await screen.findByRole('button', { name: 'Delete project' }));
  const dialog = screen.getByRole('dialog', { name: 'Delete this project?' });
  expect(dialog).toHaveTextContent('its 3 tasks will be deleted');
  expect(requests.some(({ key }) => key.startsWith('DELETE'))).toBe(false);
  await person.click(within(dialog).getByRole('button', { name: 'Delete project' }));
  expect(await screen.findByRole('heading', { name: 'Projects' })).toBeVisible();
});

test('a project that is missing or private shows a clear page', async () => {
  mockServer({ ...signedIn, 'GET /api/projects/project-1': { status: 404 } });
  open('/projects/project-1');
  expect(await screen.findByRole('heading', { name: 'Page not found' })).toBeVisible();
});

test('administrators can see all projects and manage users', async () => {
  const requests = mockServer({
    ...signedIn,
    'POST /api/auth/refresh': session(admin),
    'GET /api/users': page(admin, user),
    'PATCH /api/users/user-1': { body: { ...user, is_active: false } },
    'PATCH /api/users/admin-1': {
      status: 409,
      body: { message: 'At least one active administrator is required.' },
    },
  });
  const person = open('/');
  await person.click(await screen.findByRole('button', { name: 'Everyone’s' }));
  await waitFor(() =>
    expect(
      requests.some(({ key, search }) => key === 'GET /api/stats' && search === '?scope=all'),
    ).toBe(true),
  );
  await person.click(screen.getByRole('link', { name: 'Users' }));
  await person.selectOptions(await screen.findByLabelText('Role of Bilal'), 'user');
  expect(await screen.findByRole('alert')).toHaveTextContent('At least one active administrator');

  await person.click(screen.getByRole('button', { name: 'Deactivate Sana' }));
  await person.click(screen.getByRole('button', { name: 'Deactivate account' }));
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
  expect(requests.findLast(({ key }) => key === 'PATCH /api/users/user-1')?.body).toEqual({
    is_active: false,
  });
});

test('signing out returns to the sign-in page', async () => {
  mockServer({ ...signedIn, 'POST /api/auth/logout': { status: 204 } });
  const person = open('/');
  await person.click(await screen.findByRole('button', { name: 'Sign out' }));
  expect(await screen.findByRole('heading', { name: 'Sign in' })).toBeVisible();
});
