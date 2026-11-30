import Icon from './Icon';

function defaultKey(row, index) {
  return row?.id ?? index;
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
}) {
  const getKey = (row, index) =>
    typeof rowKey === 'function' ? rowKey(row, index) : defaultKey(row, index);

  return (
    <div className={`table-wrap ${className}`.trim()}>
      <table className="data-table" aria-label={ariaLabel} aria-busy={loading}>
        <thead>
          <tr>
            {columns.map((column) => (
              <th
                key={column.key}
                scope="col"
                className={[
                  column.align === 'right' ? 'align-right' : '',
                  column.headerClassName || '',
                ].filter(Boolean).join(' ')}
              >
                {column.header}
              </th>
            ))}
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
            : rows.map((row, index) => (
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
