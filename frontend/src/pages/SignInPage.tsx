import { useState, type FormEvent } from 'react';
import { Link, useLocation } from 'react-router';

import { api, call } from '../api/client';
import { startSession } from '../api/session';
import { Field, Problem } from '../components/ui';
import { AuthPage } from './AuthPage';

export function SignInPage() {
  const { state } = useLocation();
  const [error, setError] = useState<unknown>(null);
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const body = { email: String(form.get('email')), password: String(form.get('password')) };
    setPending(true);
    setError(null);
    try {
      startSession(await call(api.POST('/api/auth/login', { body })));
    } catch (problem) {
      setError(problem);
      setPending(false);
    }
  }

  return (
    <AuthPage title="Sign in">
      <form onSubmit={(event) => void submit(event)}>
        <Field label="Email" name="email" error={error}>
          {(props) => <input {...props} type="email" autoComplete="username" required autoFocus />}
        </Field>
        <Field label="Password" name="password" error={error}>
          {(props) => <input {...props} type="password" autoComplete="current-password" required />}
        </Field>
        {error != null && <Problem error={error} />}
        <button className="button" disabled={pending}>
          Sign in
        </button>
      </form>
      <p>
        No account yet?{' '}
        <Link to="/sign-up" state={state}>
          Create one
        </Link>
      </p>
    </AuthPage>
  );
}
