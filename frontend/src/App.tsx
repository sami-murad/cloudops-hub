import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useEffect, useRef, useState } from 'react';
import { Navigate, Route, Routes, useLocation } from 'react-router';

import { ApiError, api, call, type User } from './api/client';
import { clearSession, refreshSession, watchSession } from './api/session';
import { AuthContext } from './auth/context';
import { Layout } from './components/Layout';
import { DashboardPage } from './pages/DashboardPage';
import { NotFoundPage } from './pages/NotFoundPage';
import { ProjectPage } from './pages/ProjectPage';
import { ProjectsPage } from './pages/ProjectsPage';
import { SignInPage } from './pages/SignInPage';
import { SignUpPage } from './pages/SignUpPage';
import { UsersPage } from './pages/UsersPage';

function createQueryClient() {
  return new QueryClient({
    defaultOptions: {
      queries: {
        staleTime: 15_000,
        // Repeating a request helps with network problems, not with a clear "no".
        retry: (count, error) => count < 2 && !(error instanceof ApiError && error.status < 500),
      },
    },
  });
}

type State = 'checking' | 'unreachable' | User | null;

export function App() {
  const [queries] = useState(createQueryClient);
  const [state, setState] = useState<State>('checking');
  const userId = useRef<string | null>(null);

  useEffect(() => {
    const stop = watchSession((user) => {
      // Never show one person's saved data to the next person.
      if (userId.current !== (user?.id ?? null)) queries.clear();
      userId.current = user?.id ?? null;
      setState(user);
    });
    refreshSession().catch(() => setState('unreachable'));
    return stop;
  }, [queries]);

  if (state === 'checking') return <p className="splash">Loading…</p>;
  if (state === 'unreachable') {
    return (
      <main className="splash">
        <h1>The server cannot be reached</h1>
        <p>Check your connection, then try again.</p>
        <button
          className="button"
          onClick={() => {
            setState('checking');
            refreshSession().catch(() => setState('unreachable'));
          }}
        >
          Try again
        </button>
      </main>
    );
  }
  if (state === null) return <SignedOut />;

  const signOut = async () => {
    await call(api.POST('/api/auth/logout'));
    clearSession();
  };

  return (
    <QueryClientProvider client={queries}>
      <AuthContext value={{ user: state, signOut }}>
        <Routes>
          <Route element={<Layout />}>
            <Route index element={<DashboardPage />} />
            <Route path="projects" element={<ProjectsPage />} />
            <Route path="projects/:projectId" element={<ProjectPage />} />
            {state.role === 'admin' && <Route path="users" element={<UsersPage />} />}
            <Route path="sign-in" element={<ReturnToPage />} />
            <Route path="sign-up" element={<ReturnToPage />} />
            <Route path="*" element={<NotFoundPage />} />
          </Route>
        </Routes>
      </AuthContext>
    </QueryClientProvider>
  );
}

function SignedOut() {
  const { pathname, search } = useLocation();
  return (
    <Routes>
      <Route path="sign-in" element={<SignInPage />} />
      <Route path="sign-up" element={<SignUpPage />} />
      <Route
        path="*"
        element={<Navigate to="/sign-in" replace state={{ from: pathname + search }} />}
      />
    </Routes>
  );
}

/** After signing in, go back to the page that was asked for. */
function ReturnToPage() {
  const from = (useLocation().state as { from?: string } | null)?.from;
  return <Navigate to={from ?? '/'} replace />;
}
