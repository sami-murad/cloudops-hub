import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page } from '@playwright/test';

const PASSWORD = 'correct horse battery';

async function checkPage(page: Page) {
  const { violations } = await new AxeBuilder({ page })
    .withTags(['wcag2a', 'wcag2aa', 'wcag21aa', 'wcag22aa'])
    .analyze();
  expect(violations.map(({ id, nodes }) => `${id}: ${nodes[0]?.html}`)).toEqual([]);
  const overflow = await page.evaluate(
    () => document.documentElement.scrollWidth - document.documentElement.clientWidth,
  );
  expect(overflow, 'the page must not scroll sideways').toBeLessThanOrEqual(0);
}

test('a new user can plan a project from start to finish', async ({ page, context }, info) => {
  const problems: string[] = [];
  page.on('pageerror', (error) => problems.push(error.message));
  page.on('response', (response) => {
    if (response.status() === 404) problems.push(`Not found: ${response.url()}`);
  });
  const email = `e2e-${info.project.name}-${Date.now()}@example.com`;

  await page.goto('/projects');
  await expect(page.getByRole('heading', { name: 'Sign in' })).toBeVisible();
  await checkPage(page);

  await page.getByRole('link', { name: 'Create one' }).click();
  await page.getByLabel('Name').fill('Sana');
  await page.getByLabel('Email').fill(email);
  await page.getByLabel('Password').fill(PASSWORD);
  await page.getByRole('button', { name: 'Create account' }).click();
  await expect(page.getByRole('heading', { name: 'Projects' })).toBeVisible();

  await page.getByRole('button', { name: 'New project' }).click();
  await checkPage(page);
  await page.getByLabel('Name').fill('Move the website to AWS');
  await page.getByRole('button', { name: 'Create project' }).click();
  await expect(page.getByRole('heading', { name: 'Move the website to AWS' })).toBeVisible();

  const tasks = [
    ['Create the network', '2026-01-31'],
    ['Build the container image', ''],
    ['Write the restore guide', ''],
  ] as const;
  for (const [title, due] of tasks) {
    await page.getByRole('button', { name: 'New task' }).click();
    await page.getByLabel('Title').fill(title);
    if (due) await page.getByLabel('Due date (optional)').fill(due);
    await page.getByRole('button', { name: 'Add task' }).click();
    await expect(page.getByRole('dialog')).toHaveCount(0);
  }
  await page.getByLabel('Status of Build the container image').selectOption('completed');
  await page.getByLabel('Status of Write the restore guide').selectOption('in_progress');
  await expect(page.getByRole('button', { name: 'Completed 1' })).toBeVisible();
  await expect(page.getByText('Overdue since 31 Jan 2026')).toBeVisible();
  await checkPage(page);
  await page.screenshot({ path: info.outputPath('project.png'), fullPage: true });

  // The session and the data survive a reload.
  await page.reload();
  await expect(page.getByLabel('Status of Build the container image')).toHaveValue('completed');

  await page.getByRole('link', { name: 'Dashboard' }).click();
  await expect(page.getByRole('heading', { name: '1 of 3 tasks done' })).toBeVisible();
  await checkPage(page);
  await page.screenshot({ path: info.outputPath('dashboard.png'), fullPage: true });
  await page.emulateMedia({ colorScheme: 'dark' });
  await checkPage(page);
  await page.screenshot({ path: info.outputPath('dashboard-dark.png'), fullPage: true });
  await page.emulateMedia({ colorScheme: 'light' });

  // The refresh token must be out of reach for scripts, and nothing may be saved for them.
  const cookie = (await context.cookies(`${info.project.use.baseURL}/api/auth`)).find(({ name }) =>
    name.startsWith('refresh_token'),
  );
  expect(cookie).toMatchObject({ httpOnly: true, sameSite: 'Strict' });
  expect(await page.evaluate(() => localStorage.length + sessionStorage.length)).toBe(0);

  // A second tab shares the session.
  const second = await context.newPage();
  await second.goto('/');
  await expect(second.getByRole('heading', { name: '1 of 3 tasks done' })).toBeVisible();
  await second.close();
  await page.reload();
  await expect(page.getByRole('heading', { name: '1 of 3 tasks done' })).toBeVisible();

  await page.getByRole('link', { name: 'Move the website to AWS' }).click();
  await page.getByRole('button', { name: 'Delete project' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Delete project' }).click();
  await expect(page.getByText('Create one to start planning.')).toBeVisible();

  await page.getByRole('button', { name: 'Sign out' }).click();
  await expect(page.getByRole('heading', { name: 'Sign in' })).toBeVisible();
  await page.goto('/projects');
  await expect(page.getByRole('heading', { name: 'Sign in' })).toBeVisible();
  expect(problems).toEqual([]);
});
