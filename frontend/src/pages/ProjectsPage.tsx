import { useCallback } from 'react';
import { useNavigate, useSearchParams } from 'react-router';

import { useProjects } from '../api/queries';
import { useAuth } from '../auth/context';
import { ProjectForm } from '../components/ProjectForm';
import { ProjectRows } from '../components/ProjectRows';
import { PageHeader, Pager, Problem, ScopeSwitch } from '../components/ui';
import { readPage } from './params';

export function ProjectsPage() {
  const { user } = useAuth();
  const navigate = useNavigate();
  const [params, setParams] = useSearchParams();
  const scope = user.role === 'admin' && params.get('show') === 'all' ? 'all' : 'own';
  const page = readPage(params);
  const projects = useProjects(scope, page);

  const setPage = useCallback(
    (next: number) =>
      setParams((old) => {
        old.set('page', String(next));
        return old;
      }),
    [setParams],
  );

  return (
    <>
      <PageHeader title="Projects">
        {user.role === 'admin' && (
          <ScopeSwitch
            scope={scope}
            onChange={(next) => setParams(next === 'all' ? { show: 'all' } : {})}
          />
        )}
        <button className="button" onClick={() => setParams({ new: '' })}>
          New project
        </button>
      </PageHeader>
      {projects.isError && <Problem error={projects.error} retry={() => void projects.refetch()} />}
      {projects.isPending && <p>Loading projects…</p>}
      {projects.data?.total === 0 && (
        <p className="empty">Projects hold your tasks. Create one to start planning.</p>
      )}
      {projects.data && (
        <>
          <ProjectRows projects={projects.data.items} />
          <Pager page={page} total={projects.data.total} onChange={setPage} />
        </>
      )}
      {params.has('new') && (
        <ProjectForm
          onClose={() => setParams({}, { replace: true })}
          onSaved={(project) => void navigate(`/projects/${project.id}`, { replace: true })}
        />
      )}
    </>
  );
}
