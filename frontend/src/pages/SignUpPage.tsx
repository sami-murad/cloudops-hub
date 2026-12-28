import { useState, type FormEvent } from 'react';
import { Link, useLocation } from 'react-router';

import { api, call } from '../api/client';
import { startSession } from '../api/session';
import { Field, Problem } from '../components/ui';
import { AuthPage } from './AuthPage';

export function SignUpPage() {
  const { state } = useLocation();
  const [error, setError] = useState<unknown>(null);
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const email = String(form.get('email'));
    const password = String(form.get('password'));
    setPending(true);
    setError(null);
    try {
      const body = { name: String(form.get('name')), email, password };
      await call(api.POST('/api/auth/register', { body }));
      startSession(await call(api.POST('/api/auth/login', { body: { email, password } })));
    } catch (problem) {
      setError(problem);
      setPending(false);
    }
  }

  return (
    <AuthPage title="Create your account">
      <form onSubmit={(event) => void submit(event)}>
        <Field label="Name" name="name" error={error}>
          {(props) => <input {...props} autoComplete="name" maxLength={100} required autoFocus />}
        </Field>
        <Field label="Email" name="email" error={error}>
          {(props) => <input {...props} type="email" autoComplete="username" required />}
        </Field>
        <Field label="Password" name="password" error={error} hint="At least 12 characters.">
          {(props) => (
            <input
              {...props}
              type="password"
              autoComplete="new-password"
              minLength={12}
              maxLength={128}
              required
            />
          )}
        </Field>
        {error != null && <Problem error={error} />}
        <button className="button" disabled={pending}>
          Create account
        </button>
      </form>
      <p>
        Already have an account?{' '}
        <Link to="/sign-in" state={state}>
          Sign in
        </Link>
      </p>
    </AuthPage>
  );
}
