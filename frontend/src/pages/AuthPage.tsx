import { useEffect, type ReactNode } from 'react';

import { Brand } from '../components/Brand';

export function AuthPage({ title, children }: { title: string; children: ReactNode }) {
  useEffect(() => {
    document.title = `${title} | CloudOps Hub`;
  }, [title]);
  return (
    <main className="auth">
      <Brand />
      <div>
        <h1>{title}</h1>
        {children}
      </div>
    </main>
  );
}
