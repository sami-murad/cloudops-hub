import { useState } from 'react';
import { Link } from 'react-router';

import type { Dashboard, Scope } from '../api/client';
import { useDashboard, useProjects } from '../api/queries';
import { useAuth } from '../auth/context';
import { ProjectRows } from '../components/ProjectRows';
import { Strip } from '../components/Strip';
import { PageHeader, Problem, ScopeSwitch } from '../components/ui';
import { plural, STATUSES } from '../format';

function headline({ tasks }: Dashboard): string {
  if (tasks.total === 0) return 'No tasks yet';
  if (tasks.completed === tasks.total) return `All ${plural(tasks.total, 'task')} done`;
  return `${tasks.completed} of ${plural(tasks.total, 'task')} done`;
}

export function DashboardPage() {
  const { user } = useAuth();
  const [scope, setScope] = useState<Scope>('own');
  const stats = useDashboard(scope);
  const recent = useProjects(scope, 1, 5);

  return (
    <>
      <PageHeader title={stats.data ? headline(stats.data) : 'Dashboard'} tab="Dashboard">
        {user.role === 'admin' && <ScopeSwitch scope={scope} onChange={setScope} />}
      </PageHeader>
      {stats.isError && <Problem error={stats.error} retry={() => void stats.refetch()} />}
      {stats.data && (
        <section aria-label="Tasks by status">
          <Strip counts={stats.data.tasks} large />
          <dl className="legend">
            {STATUSES.map(({ value, name }) => (
              <div key={value} className={value}>
                <dt>{name}</dt>
                <dd>{stats.data.tasks[value]}</dd>
              </div>
            ))}
            <div className={stats.data.tasks.overdue ? 'overdue' : ''}>
              <dt>Overdue</dt>
              <dd>{stats.data.tasks.overdue}</dd>
            </div>
          </dl>
        </section>
      )}
      <section>
        <div className="section-header">
          <h2>Newest projects</h2>
          <Link to="/projects">See all projects</Link>
        </div>
        {recent.isError && <Problem error={recent.error} retry={() => void recent.refetch()} />}
        {recent.data?.total === 0 && (
          <p className="empty">
            Projects hold your tasks. <Link to="/projects?new">Create your first project</Link>
          </p>
        )}
        {recent.data && <ProjectRows projects={recent.data.items} />}
      </section>
    </>
  );
}
