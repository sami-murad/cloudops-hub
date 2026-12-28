import { useCallback, useState } from 'react';
import { useSearchParams } from 'react-router';

import type { User } from '../api/client';
import { useUpdateUser, useUsers } from '../api/queries';
import { refreshSession } from '../api/session';
import { useAuth } from '../auth/context';
import { Confirm, PageHeader, Pager, Problem } from '../components/ui';
import { formatDate } from '../format';
import { readPage } from './params';

type Change = { id: string } & Partial<Pick<User, 'role' | 'is_active'>>;

export function UsersPage() {
  const { user: me } = useAuth();
  const [params, setParams] = useSearchParams();
  const page = readPage(params);
  const users = useUsers(page);
  const update = useUpdateUser();
  const [deactivating, setDeactivating] = useState<User | null>(null);
  const setPage = useCallback((next: number) => setParams({ page: String(next) }), [setParams]);

  const change = (input: Change) =>
    update.mutate(input, {
      onSuccess: () => {
        setDeactivating(null);
        // Changing your own account can change what you may see.
        if (input.id === me.id) refreshSession().catch(() => undefined);
      },
    });

  return (
    <>
      <PageHeader title="Users" />
      {users.isError && <Problem error={users.error} retry={() => void users.refetch()} />}
      {users.isPending && <p>Loading users…</p>}
      {update.isError && !deactivating && <Problem error={update.error} />}
      {users.data && (
        <>
          <ul className="rows" aria-label="Users">
            {users.data.items.map((user) => (
              <li key={user.id} className="person">
                <div className="row-text">
                  <span className="title">
                    {user.name}
                    {user.id === me.id && ' (you)'}
                  </span>
                  <span className="note">{user.email}</span>
                  <span className="note">
                    {user.is_active ? `Joined ${formatDate(user.created_at)}` : 'Deactivated'}
                  </span>
                </div>
                <select
                  aria-label={`Role of ${user.name}`}
                  value={user.role}
                  disabled={update.isPending}
                  onChange={(event) =>
                    change({ id: user.id, role: event.target.value as User['role'] })
                  }
                >
                  <option value="user">User</option>
                  <option value="admin">Administrator</option>
                </select>
                <div className="actions">
                  <button
                    className="link"
                    disabled={update.isPending}
                    aria-label={`${user.is_active ? 'Deactivate' : 'Activate'} ${user.name}`}
                    onClick={() => {
                      update.reset();
                      if (user.is_active) setDeactivating(user);
                      else change({ id: user.id, is_active: true });
                    }}
                  >
                    {user.is_active ? 'Deactivate' : 'Activate'}
                  </button>
                </div>
              </li>
            ))}
          </ul>
          <Pager page={page} total={users.data.total} onChange={setPage} />
        </>
      )}
      {deactivating && (
        <Confirm
          title="Deactivate this account?"
          action="Deactivate account"
          pending={update.isPending}
          error={update.error}
          onConfirm={() => change({ id: deactivating.id, is_active: false })}
          onClose={() => setDeactivating(null)}
        >
          {deactivating.name} will be signed out everywhere and cannot sign in. Their projects are
          kept, and you can activate the account again.
        </Confirm>
      )}
    </>
  );
}
