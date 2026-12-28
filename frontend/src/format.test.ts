import { expect, test } from 'vitest';

import { toApiError } from './api/client';
import { formatDate, isOverdue, plural } from './format';

test('a task is overdue only after its due date, and never once completed', () => {
  const now = new Date('2027-01-10T12:00:00Z');
  expect(isOverdue({ status: 'pending', due_date: '2027-01-09' }, now)).toBe(true);
  expect(isOverdue({ status: 'pending', due_date: '2027-01-10' }, now)).toBe(false);
  expect(isOverdue({ status: 'completed', due_date: '2027-01-09' }, now)).toBe(false);
  expect(isOverdue({ status: 'pending', due_date: null }, now)).toBe(false);
});

test('text helpers', () => {
  expect(formatDate('2027-01-09')).toBe('9 Jan 2027');
  expect(plural(1, 'task')).toBe('1 task');
  expect(plural(1200, 'task')).toBe('1,200 tasks');
});

test('server errors become messages people can use', () => {
  const invalid = toApiError(422, { errors: { json: { email: ['Not a valid email address.'] } } });
  expect(invalid.fields).toEqual({ email: 'Not a valid email address.' });
  expect(toApiError(409, { message: 'Already registered.' }).message).toBe('Already registered.');
  expect(toApiError(500, { message: 'Internal detail' }).message).not.toContain('Internal');
  expect(toApiError(429, { message: '10 per 1 minute' }).message).toMatch(/Too many attempts/);
  expect(toApiError(502, undefined).message).toMatch(/Try again/);
});
