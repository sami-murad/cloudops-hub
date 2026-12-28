import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query';

import { api, call, type Scope, type TaskStatus, type User } from './client';

export const PAGE_SIZE = 20;

export interface ProjectInput {
  name: string;
  description: string;
}
export interface TaskInput {
  title: string;
  description: string;
  status: TaskStatus;
  due_date: string | null;
}

export const useDashboard = (scope: Scope) =>
  useQuery({
    queryKey: ['stats', scope],
    queryFn: () => call(api.GET('/api/stats', { params: { query: { scope } } })),
  });

export const useProjects = (scope: Scope, page: number, pageSize = PAGE_SIZE) =>
  useQuery({
    queryKey: ['projects', 'list', scope, page, pageSize],
    queryFn: () =>
      call(api.GET('/api/projects', { params: { query: { scope, page, page_size: pageSize } } })),
    placeholderData: keepPreviousData,
  });

export const useProject = (id: string) =>
  useQuery({
    queryKey: ['projects', 'one', id],
    queryFn: () =>
      call(api.GET('/api/projects/{project_id}', { params: { path: { project_id: id } } })),
  });

export const useTasks = (projectId: string, status: TaskStatus | undefined, page: number) =>
  useQuery({
    queryKey: ['tasks', projectId, status ?? 'any', page],
    queryFn: () =>
      call(
        api.GET('/api/projects/{project_id}/tasks', {
          params: {
            path: { project_id: projectId },
            query: { status, page, page_size: PAGE_SIZE },
          },
        }),
      ),
    placeholderData: keepPreviousData,
  });

export const useUsers = (page: number) =>
  useQuery({
    queryKey: ['users', page],
    queryFn: () =>
      call(api.GET('/api/users', { params: { query: { page, page_size: PAGE_SIZE } } })),
    placeholderData: keepPreviousData,
  });

/** After a change, reload everything that could now be different. */
function useChange<Input, Output>(work: (input: Input) => Promise<Output>) {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: work,
    onSuccess: () =>
      Promise.all(
        ['projects', 'tasks', 'stats', 'users'].map((key) =>
          queries.invalidateQueries({ queryKey: [key] }),
        ),
      ),
  });
}

export const useSaveProject = (id?: string) =>
  useChange((body: ProjectInput) =>
    call(
      id
        ? api.PATCH('/api/projects/{project_id}', { params: { path: { project_id: id } }, body })
        : api.POST('/api/projects', { body }),
    ),
  );

export function useDeleteProject() {
  const queries = useQueryClient();
  return useMutation({
    mutationFn: (id: string) =>
      call(api.DELETE('/api/projects/{project_id}', { params: { path: { project_id: id } } })),
    onSuccess: (_, id) => {
      // Mark as out of date without asking the server again, because the project is gone.
      const refetchType = 'none';
      void queries.invalidateQueries({ queryKey: ['projects', 'one', id], refetchType });
      void queries.invalidateQueries({ queryKey: ['tasks', id], refetchType });
      void queries.invalidateQueries({ queryKey: ['projects', 'list'] });
      void queries.invalidateQueries({ queryKey: ['stats'] });
    },
  });
}

export const useCreateTask = (projectId: string) =>
  useChange((body: TaskInput) =>
    call(
      api.POST('/api/projects/{project_id}/tasks', {
        params: { path: { project_id: projectId } },
        body,
      }),
    ),
  );

export const useUpdateTask = () =>
  useChange(({ id, ...body }: Partial<TaskInput> & { id: string }) =>
    call(api.PATCH('/api/tasks/{task_id}', { params: { path: { task_id: id } }, body })),
  );

export const useDeleteTask = () =>
  useChange((id: string) =>
    call(api.DELETE('/api/tasks/{task_id}', { params: { path: { task_id: id } } })),
  );

export const useUpdateUser = () =>
  useChange(({ id, ...body }: { id: string } & Partial<Pick<User, 'role' | 'is_active'>>) =>
    call(api.PATCH('/api/users/{user_id}', { params: { path: { user_id: id } }, body })),
  );
