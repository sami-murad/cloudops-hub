import { useState } from 'react';

import type { Task, TaskStatus } from '../api/client';
import { useDeleteTask, useUpdateTask } from '../api/queries';
import { formatDate, isOverdue, STATUSES } from '../format';
import { TaskForm } from './TaskForm';
import { Confirm, Problem } from './ui';

export function TaskRow({ task }: { task: Task }) {
  const [open, setOpen] = useState<'edit' | 'delete' | null>(null);
  const update = useUpdateTask();
  const remove = useDeleteTask();
  const overdue = isOverdue(task);
  const status = update.isPending ? (update.variables.status ?? task.status) : task.status;

  return (
    <li className={`task ${status}`}>
      <div className="row-text">
        <span className="title">{task.title}</span>
        {task.description && <p className="note clip">{task.description}</p>}
        {task.due_date && (
          <span className={overdue ? 'note bad' : 'note'}>
            {overdue ? 'Overdue since' : 'Due'} {formatDate(task.due_date)}
          </span>
        )}
      </div>
      <select
        aria-label={`Status of ${task.title}`}
        value={status}
        disabled={update.isPending}
        onChange={(event) =>
          update.mutate({ id: task.id, status: event.target.value as TaskStatus })
        }
      >
        {[...STATUSES].reverse().map(({ value, name }) => (
          <option key={value} value={value}>
            {name}
          </option>
        ))}
      </select>
      <div className="actions">
        <button className="link" aria-label={`Edit ${task.title}`} onClick={() => setOpen('edit')}>
          Edit
        </button>
        <button
          className="link"
          aria-label={`Delete ${task.title}`}
          onClick={() => setOpen('delete')}
        >
          Delete
        </button>
      </div>
      {update.isError && <Problem error={update.error} />}
      {open === 'edit' && (
        <TaskForm projectId={task.project_id} task={task} onClose={() => setOpen(null)} />
      )}
      {open === 'delete' && (
        <Confirm
          title="Delete this task?"
          action="Delete task"
          pending={remove.isPending}
          error={remove.error}
          onConfirm={() => remove.mutate(task.id)}
          onClose={() => setOpen(null)}
        >
          “{task.title}” will be deleted. This cannot be undone.
        </Confirm>
      )}
    </li>
  );
}
