import type { Task, TaskStatus } from './api/client';

/** The order used everywhere: finished work first, as in the strip. */
export const STATUSES: { value: TaskStatus; name: string }[] = [
  { value: 'completed', name: 'Completed' },
  { value: 'in_progress', name: 'In progress' },
  { value: 'pending', name: 'Pending' },
];

export const statusName = (status: TaskStatus) =>
  STATUSES.find(({ value }) => value === status)?.name ?? status;

/** Due dates have no time zone, so they are always read and shown as UTC. */
export function formatDate(value: string): string {
  return new Date(value).toLocaleDateString('en-GB', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
    timeZone: value.length === 10 ? 'UTC' : undefined,
  });
}

/** Uses the same rule as the server: not completed, and due before today in UTC. */
export const isOverdue = (task: Pick<Task, 'status' | 'due_date'>, now = new Date()) =>
  task.status !== 'completed' &&
  task.due_date !== null &&
  task.due_date < now.toISOString().slice(0, 10);

export const plural = (count: number, one: string, many = `${one}s`) =>
  `${count.toLocaleString('en-GB')} ${count === 1 ? one : many}`;
