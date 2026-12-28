import { Link } from 'react-router';

import type { Project } from '../api/client';
import { useAuth } from '../auth/context';
import { plural } from '../format';
import { Strip } from './Strip';

export function ProjectRows({ projects }: { projects: Project[] }) {
  const { user } = useAuth();
  return (
    <ul className="rows projects">
      {projects.map((project) => {
        const { total, completed } = project.task_counts;
        return (
          <li key={project.id}>
            <div className="row-text">
              <Link to={`/projects/${project.id}`}>{project.name}</Link>
              {project.owner_id !== user.id && <span className="note">Another user’s project</span>}
            </div>
            <Strip counts={project.task_counts} />
            <span className="count">
              {total ? `${completed} of ${plural(total, 'task')} done` : 'No tasks yet'}
            </span>
          </li>
        );
      })}
    </ul>
  );
}
