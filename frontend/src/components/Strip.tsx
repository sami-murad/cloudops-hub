import type { TaskCounts } from '../api/client';
import { STATUSES } from '../format';

const MOST_BARS = 40;

/**
 * Shows work the way a status page shows uptime: one bar for each task, completed first.
 * With many tasks, the bars join into one block for each status, sized by its share.
 */
export function Strip({ counts, large = false }: { counts: TaskCounts; large?: boolean }) {
  const label = counts.total
    ? STATUSES.map(({ value, name }) => `${counts[value]} ${name.toLowerCase()}`).join(', ')
    : 'No tasks yet';
  const separate = counts.total <= MOST_BARS;

  return (
    <div className={large ? 'strip large' : 'strip'} role="img" aria-label={label}>
      {STATUSES.flatMap(({ value }) =>
        separate
          ? Array.from({ length: counts[value] }, (_, index) => (
              <i key={`${value}-${index}`} className={value} />
            ))
          : counts[value] > 0 && (
              <i key={value} className={value} style={{ flexGrow: counts[value] }} />
            ),
      )}
    </div>
  );
}
