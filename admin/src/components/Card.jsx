import Icon from './Icon';

export default function Card({
  title,
  subtitle,
  actions,
  children,
  className = '',
  bodyClassName = '',
  as: Tag = 'section',
}) {
  return (
    <Tag className={`card ${className}`.trim()}>
      {title || subtitle || actions ? (
        <header className="card-head">
          <div className="card-heading">
            {title ? <h2 className="card-title">{title}</h2> : null}
            {subtitle ? <p className="card-subtitle">{subtitle}</p> : null}
          </div>
          {actions ? <div className="card-actions">{actions}</div> : null}
        </header>
      ) : null}
      <div className={`card-body ${bodyClassName}`.trim()}>{children}</div>
    </Tag>
  );
}

export function StatCard({
  label,
  value,
  sub,
  icon,
  tone = 'neutral',
  loading = false,
  money = false,
  className = '',
}) {
  return (
    <div className={`stat-card stat-${tone} ${className}`.trim()}>
      <div className="stat-top">
        <span className="stat-label">{label}</span>
        {icon ? (
          <span className="stat-icon" aria-hidden="true">
            <Icon name={icon} size={19} />
          </span>
        ) : null}
      </div>
      {loading ? (
        <span className="skeleton skeleton-value" />
      ) : (
        <div className={`stat-value ${money ? 'stat-money' : ''}`.trim()}>{value}</div>
      )}
      {loading ? (
        <span className="skeleton skeleton-line" />
      ) : sub ? (
        <div className="stat-sub">{sub}</div>
      ) : null}
    </div>
  );
}
