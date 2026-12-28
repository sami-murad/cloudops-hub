import { Link } from 'react-router';

import { PageHeader } from '../components/ui';

export function NotFoundPage() {
  return (
    <>
      <PageHeader title="Page not found" />
      <p>
        It may have been deleted, or you may not have access.{' '}
        <Link to="/projects">Go to projects</Link>
      </p>
    </>
  );
}
