import { useEffect, useState } from 'react';
import { NavLink, Outlet, useLocation } from 'react-router';

import { errorMessage } from '../api/client';
import { useAuth } from '../auth/context';
import { Brand } from './Brand';

export function Layout() {
  const { user, signOut } = useAuth();
  const { pathname } = useLocation();
  const [problem, setProblem] = useState('');

  // Move keyboard and screen reader users to the new page after a link is followed.
  useEffect(() => {
    document.getElementById('content')?.focus({ preventScroll: true });
    window.scrollTo(0, 0);
  }, [pathname]);

  return (
    <div className="shell">
      <a className="skip" href="#content">
        Skip to content
      </a>
      <header className="side">
        <Brand />
        <nav aria-label="Main">
          <NavLink to="/" end>
            Dashboard
          </NavLink>
          <NavLink to="/projects">Projects</NavLink>
          {user.role === 'admin' && <NavLink to="/users">Users</NavLink>}
        </nav>
        <div className="account">
          <p>
            <strong>{user.name}</strong>
            <span>{user.email}</span>
          </p>
          <button
            className="button quiet"
            onClick={() => {
              setProblem('');
              signOut().catch((error: unknown) => setProblem(errorMessage(error)));
            }}
          >
            Sign out
          </button>
          {problem && <p role="alert">{problem}</p>}
        </div>
      </header>
      <main id="content" tabIndex={-1}>
        <Outlet />
      </main>
    </div>
  );
}
