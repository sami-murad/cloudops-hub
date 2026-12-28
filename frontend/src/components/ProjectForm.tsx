import type { Project } from '../api/client';
import { useSaveProject } from '../api/queries';
import { Dialog, Field, Problem } from './ui';

export function ProjectForm({
  project,
  onClose,
  onSaved,
}: {
  project?: Project;
  onClose: () => void;
  onSaved: (project: Project) => void;
}) {
  const save = useSaveProject(project?.id);
  return (
    <Dialog title={project ? 'Edit project' : 'New project'} onClose={onClose}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          const form = new FormData(event.currentTarget);
          save.mutate(
            { name: String(form.get('name')), description: String(form.get('description')) },
            { onSuccess: onSaved },
          );
        }}
      >
        <Field label="Name" name="name" error={save.error}>
          {(props) => (
            <input {...props} defaultValue={project?.name} maxLength={120} required autoFocus />
          )}
        </Field>
        <Field label="Description (optional)" name="description" error={save.error}>
          {(props) => (
            <textarea {...props} defaultValue={project?.description} maxLength={5000} rows={4} />
          )}
        </Field>
        {save.isError && <Problem error={save.error} />}
        <div className="actions">
          <button className="button" disabled={save.isPending}>
            {project ? 'Save changes' : 'Create project'}
          </button>
          <button type="button" className="button quiet" onClick={onClose}>
            Cancel
          </button>
        </div>
      </form>
    </Dialog>
  );
}
