import { useCallback, useState } from 'react';
import { useNavigate, useParams, useSearchParams } from 'react-router';

import { ApiError } from '../api/client';
import { useDeleteProject, useProject, useTasks } from '../api/queries';
import { ProjectForm } from '../components/ProjectForm';
import { Strip } from '../components/Strip';
import { TaskForm } from '../components/TaskForm';
import { TaskRow } from '../components/TaskRow';
import { Confirm, PageHeader, Pager, Problem } from '../components/ui';
import { plural, STATUSES, statusName } from '../format';
import { NotFoundPage } from './NotFoundPage';
import { readPage } from './params';

export function ProjectPage() {
  const { projectId = '' } = useParams();
  const navigate = useNavigate();
  const [params, setParams] = useSearchParams();
  const [open, setOpen] = useState<'task' | 'edit' | 'delete' | null>(null);
  const status = STATUSES.find(({ value }) => value === params.get('status'))?.value;
  const page = readPage(params);

  const project = useProject(projectId);
  const tasks = useTasks(projectId, status, page);
  const remove = useDeleteProject();

  const setPage = useCallback(
    (next: number) =>
      setParams((old) => {
        old.set('page', String(next));
        return old;
      }),
    [setParams],
  );

  if (project.error instanceof ApiError && project.error.status === 404) return <NotFoundPage />;
  if (project.isError) {
    return <Problem error={project.error} retry={() => void project.refetch()} />;
  }
  if (!project.data) return <p>Loading project…</p>;

  const { name, description, task_counts: counts } = project.data;
  return (
    <>
      <PageHeader title={name}>
        <button className="button" onClick={() => setOpen('task')}>
          New task
        </button>
        <button className="button quiet" onClick={() => setOpen('edit')}>
          Edit project
        </button>
        <button className="button quiet" onClick={() => setOpen('delete')}>
          Delete project
        </button>
      </PageHeader>
      {description && <p className="description">{description}</p>}
      <Strip counts={counts} large />
      <div className="switch" role="group" aria-label="Filter tasks">
        <button aria-pressed={!status} onClick={() => setParams({})}>
          All {counts.total}
        </button>
        {STATUSES.map(({ value, name: label }) => (
          <button
            key={value}
            aria-pressed={status === value}
            onClick={() => setParams({ status: value })}
          >
            {label} {counts[value]}
          </button>
        ))}
      </div>
      {tasks.isError && <Problem error={tasks.error} retry={() => void tasks.refetch()} />}
      {tasks.data?.total === 0 && (
        <p className="empty">
          {status
            ? `No tasks are ${statusName(status).toLowerCase()}.`
            : 'No tasks yet. Add the first piece of work.'}
        </p>
      )}
      {tasks.data && (
        <>
          <ul className="rows" aria-label="Tasks">
            {tasks.data.items.map((task) => (
              <TaskRow key={task.id} task={task} />
            ))}
          </ul>
          <Pager page={page} total={tasks.data.total} onChange={setPage} />
        </>
      )}
      {open === 'task' && <TaskForm projectId={projectId} onClose={() => setOpen(null)} />}
      {open === 'edit' && (
        <ProjectForm
          project={project.data}
          onClose={() => setOpen(null)}
          onSaved={() => setOpen(null)}
        />
      )}
      {open === 'delete' && (
        <Confirm
          title="Delete this project?"
          action="Delete project"
          pending={remove.isPending}
          error={remove.error}
          onConfirm={() =>
            remove.mutate(projectId, {
              onSuccess: () => void navigate('/projects', { replace: true }),
            })
          }
          onClose={() => setOpen(null)}
        >
          “{name}” and its {plural(counts.total, 'task')} will be deleted. This cannot be undone.
        </Confirm>
      )}
    </>
  );
}
