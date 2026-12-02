import { useMemo, useState } from 'react';
import Icon from './Icon';

function defaultKey(row, index) {
  return row?.id ?? index;
}

function cellValue(row, column) {
  if (column.sortValue) return column.sortValue(row);
  return row?.[column.key];
}

/** Client-side sort helper: numbers compare numerically, everything else as text. */
function compare(a, b) {
  const aNum = typeof a === 'number' ? a : Number.NaN;
  const bNum = typeof b === 'number' ? b : Number.NaN;
  if (Number.isFinite(aNum) && Number.isFinite(bNum)) return aNum - bNum;
  return String(a ?? '').localeCompare(String(b ?? ''), undefined, {
    numeric: true,
    sensitivity: 'base',
  });
}

export default function Table({
  columns,
  rows = [],
  rowKey = 'id',
  loading = false,
  loadingRows = 5,
  emptyTitle = 'Nothing to show yet',
  emptyText = 'Data will appear here once transactions are recorded.',
  emptyIcon = 'inbox',
  emptyAction = null,
  className = '',
  ariaLabel,
  initialSort = null,
}) {
  const [sort, setSort] = useState(initialSort);

  const sortedRows = useMemo(() => {
    if (!sort?.key) return rows;
    const column = columns.find((item) => item.key === sort.key);
    if (!column) return rows;
    const direction = sort.direction === 'desc' ? -1 : 1;
    return [...rows].sort(
      (left, right) =>
        compare(cellValue(left, column), cellValue(right, column)) * direction,
    );
  }, [rows, columns, sort]);

  const getKey = (row, index) =>
    typeof rowKey === 'function' ? rowKey(row, index) : defaultKey(row, index);

  function toggleSort(key) {
    setSort((current) => {
      if (current?.key !== key) return { key, direction: 'desc' };
      if (current.direction === 'desc') return { key, direction: 'asc' };
      return null; // third click returns to the server order
    });
  }

  return (
    <div className={`table-wrap ${className}`.trim()}>
      <table className="data-table" aria-label={ariaLabel} aria-busy={loading}>
        <thead>
          <tr>
            {columns.map((column) => {
              const sortable = column.sortable !== false && !loading;
              const active = sort?.key === column.key;
              return (
                <th
                  key={column.key}
                  scope="col"
                  className={[
                    column.align === 'right' ? 'align-right' : '',
                    column.headerClassName || '',
                    sortable ? 'is-sortable' : '',
                    active ? 'is-sorted' : '',
                  ].filter(Boolean).join(' ')}
                  aria-sort={
                    active ? (sort.direction === 'desc' ? 'descending' : 'ascending') : undefined
                  }
                >
                  {sortable ? (
                    <button
                      type="button"
                      className="th-sort"
                      onClick={() => toggleSort(column.key)}
                      title={`Sort by ${column.header}`}
                    >
                      <span>{column.header}</span>
                      <Icon
                        name={active && sort.direction === 'asc' ? 'chevronDown' : 'chevronDown'}
                        size={13}
                        className={`th-sort-icon ${active ? 'is-active' : ''} ${
                          active && sort.direction === 'asc' ? 'is-asc' : ''
                        }`.trim()}
                      />
                    </button>
                  ) : (
                    column.header
                  )}
                </th>
              );
            })}
          </tr>
        </thead>
        <tbody>
          {loading
            ? Array.from({ length: loadingRows }).map((_, rowIndex) => (
                <tr key={`loading-${rowIndex}`} className="skeleton-row" aria-hidden="true">
                  {columns.map((column) => (
                    <td
                      key={column.key}
                      className={column.align === 'right' ? 'align-right' : ''}
                    >
                      <span className="skeleton skeleton-text" />
                    </td>
                  ))}
                </tr>
              ))
            : sortedRows.map((row, index) => (
                <tr key={getKey(row, index)}>
                  {columns.map((column) => (
                    <td
                      key={column.key}
                      className={[
                        column.align === 'right' ? 'align-right' : '',
                        column.className || '',
                      ].filter(Boolean).join(' ')}
                    >
                      {column.render
                        ? column.render(row, index)
                        : row[column.key] ?? '—'}
                    </td>
                  ))}
                </tr>
              ))}

          {!loading && rows.length === 0 ? (
            <tr>
              <td colSpan={columns.length}>
                <div className="empty-state">
                  <span className="empty-state-icon" aria-hidden="true">
                    <Icon name={emptyIcon} size={24} />
                  </span>
                  <strong>{emptyTitle}</strong>
                  {emptyText ? <p>{emptyText}</p> : null}
                  {emptyAction}
                </div>
              </td>
            </tr>
          ) : null}
        </tbody>
      </table>
    </div>
  );
}
