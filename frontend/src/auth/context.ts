import { createContext, use } from 'react';

import type { User } from '../api/client';

export interface Auth {
  user: User;
  signOut: () => Promise<void>;
}

export const AuthContext = createContext<Auth | null>(null);

export function useAuth(): Auth {
  const auth = use(AuthContext);
  if (!auth) throw new Error('useAuth needs a signed-in user');
  return auth;
}
