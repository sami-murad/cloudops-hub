import type { Task, TaskStatus } from '../api/client';
import { useCreateTask, useUpdateTask } from '../api/queries';
import { STATUSES } from '../format';
import { Dialog, Field, Problem } from './ui';

export function TaskForm({
  projectId,
  task,
  onClose,
}: {
  projectId: string;
  task?: Task;
  onClose: () => void;
}) {
  const create = useCreateTask(projectId);
  const update = useUpdateTask();
  const save = task ? update : create;
  return (
    <Dialog title={task ? 'Edit task' : 'New task'} onClose={onClose}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          const form = new FormData(event.currentTarget);
          const input = {
            title: String(form.get('title')),
            description: String(form.get('description')),
            status: String(form.get('status')) as TaskStatus,
            due_date: String(form.get('due_date')) || null,
          };
          if (task) update.mutate({ id: task.id, ...input }, { onSuccess: onClose });
          else create.mutate(input, { onSuccess: onClose });
        }}
      >
        <Field label="Title" name="title" error={save.error}>
          {(props) => (
            <input {...props} defaultValue={task?.title} maxLength={200} required autoFocus />
          )}
        </Field>
        <Field label="Description (optional)" name="description" error={save.error}>
          {(props) => (
            <textarea {...props} defaultValue={task?.description} maxLength={5000} rows={4} />
          )}
        </Field>
        <div className="pair">
          <Field label="Status" name="status" error={save.error}>
            {(props) => (
              <select {...props} defaultValue={task?.status ?? 'pending'}>
                {[...STATUSES].reverse().map(({ value, name }) => (
                  <option key={value} value={value}>
                    {name}
                  </option>
                ))}
              </select>
            )}
          </Field>
          <Field label="Due date (optional)" name="due_date" error={save.error}>
            {(props) => <input {...props} type="date" defaultValue={task?.due_date ?? ''} />}
          </Field>
        </div>
        {save.isError && <Problem error={save.error} />}
        <div className="actions">
          <button className="button" disabled={save.isPending}>
            {task ? 'Save changes' : 'Add task'}
          </button>
          <button type="button" className="button quiet" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Dialog>
  );
}
