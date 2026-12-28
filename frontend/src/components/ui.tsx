import { useEffect, useId, useRef, type ReactNode } from 'react';

import { ApiError, errorMessage, type Scope } from '../api/client';
import { PAGE_SIZE } from '../api/queries';

export function PageHeader({
  title,
  tab = title,
  children,
}: {
  title: ReactNode;
  tab?: ReactNode;
  children?: ReactNode;
}) {
  useEffect(() => {
    document.title = `${String(tab)} | CloudOps Hub`;
  }, [tab]);
  return (
    <div className="page-header">
      <h1>{title}</h1>
      {children && <div className="actions">{children}</div>}
    </div>
  );
}

export function Problem({ error, retry }: { error: unknown; retry?: () => void }) {
  return (
    <div className="problem" role="alert">
      <p>{errorMessage(error)}</p>
      {retry && (
        <button className="button quiet" onClick={retry}>
          Try again
        </button>
      )}
    </div>
  );
}

interface FieldProps {
  label: string;
  name: string;
  error?: unknown;
  hint?: string;
  children: (props: {
    id: string;
    name: string;
    'aria-invalid': boolean;
    'aria-describedby': string | undefined;
  }) => ReactNode;
}

/** A labelled input. Shows the server's message for this field, if there is one. */
export function Field({ label, name, error, hint, children }: FieldProps) {
  const id = useId();
  const message = error instanceof ApiError ? error.fields[name] : undefined;
  const note = message ?? hint;
  return (
    <div className="field">
      <label htmlFor={id}>{label}</label>
      {children({
        id,
        name,
        'aria-invalid': Boolean(message),
        'aria-describedby': note ? `${id}-note` : undefined,
      })}
      {note && (
        <p id={`${id}-note`} className={message ? 'note bad' : 'note'}>
          {note}
        </p>
      )}
    </div>
  );
}

/** A modal window. The browser handles focus, the Escape key and the background. */
export function Dialog({
  title,
  onClose,
  children,
}: {
  title: string;
  onClose: () => void;
  children: ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();
  useEffect(() => {
    const dialog = ref.current;
    if (dialog && !dialog.open) dialog.showModal();
    return () => dialog?.close();
  }, []);
  return (
    <dialog
      ref={ref}
      aria-labelledby={id}
      onCancel={(event) => {
        event.preventDefault();
        onClose();
      }}
    >
      <h2 id={id}>{title}</h2>
      {children}
    </dialog>
  );
}

export function Confirm({
  title,
  action,
  children,
  pending,
  error,
  onConfirm,
  onClose,
}: {
  title: string;
  action: string;
  children: ReactNode;
  pending: boolean;
  error: unknown;
  onConfirm: () => void;
  onClose: () => void;
}) {
  return (
    <Dialog title={title} onClose={onClose}>
      <p>{children}</p>
      {error != null && <Problem error={error} />}
      <div className="actions">
        <button className="button danger" disabled={pending} onClick={onConfirm}>
          {action}
        </button>
        <button className="button quiet" onClick={onClose}>
          Cancel
        </button>
      </div>
    </Dialog>
  );
}

export function Pager({
  page,
  total,
  onChange,
}: {
  page: number;
  total: number;
  onChange: (page: number) => void;
}) {
  const last = Math.max(1, Math.ceil(total / PAGE_SIZE));
  // Deleting the only item on the last page leaves an empty page. Step back to a full one.
  useEffect(() => {
    if (page > last) onChange(last);
  }, [page, last, onChange]);
  if (last === 1) return null;
  return (
    <nav className="pager" aria-label="Pages">
      <button className="button quiet" disabled={page <= 1} onClick={() => onChange(page - 1)}>
        Previous
      </button>
      <span>
        Page {page} of {last}
      </span>
      <button className="button quiet" disabled={page >= last} onClick={() => onChange(page + 1)}>
        Next
      </button>
    </nav>
  );
}

export function ScopeSwitch({
  scope,
  onChange,
}: {
  scope: Scope;
  onChange: (scope: Scope) => void;
}) {
  return (
    <div className="switch" role="group" aria-label="Show">
      <button aria-pressed={scope === 'own'} onClick={() => onChange('own')}>
        My projects
      </button>
      <button aria-pressed={scope === 'all'} onClick={() => onChange('all')}>
        Everyone’s
      </button>
    </div>
  );
}
