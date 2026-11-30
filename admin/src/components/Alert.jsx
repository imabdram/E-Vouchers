import Icon from './Icon';

const ICON_BY_KIND = {
  error: 'alert',
  info: 'info',
  success: 'check',
  warning: 'alert',
};

export default function Alert({
  kind = 'error',
  title,
  children,
  onDismiss,
  action,
  className = '',
}) {
  return (
    <div
      className={`alert alert-${kind} ${className}`.trim()}
      role={kind === 'error' ? 'alert' : 'status'}
    >
      <span className="alert-icon">
        <Icon name={ICON_BY_KIND[kind] || 'info'} size={19} />
      </span>
      <div className="alert-content">
        {title ? <strong className="alert-title">{title}</strong> : null}
        <div className="alert-message">{children}</div>
        {action ? <div className="alert-action">{action}</div> : null}
      </div>
      {onDismiss ? (
        <button
          type="button"
          className="alert-close"
          onClick={onDismiss}
          aria-label="Dismiss message"
        >
          <Icon name="close" size={17} />
        </button>
      ) : null}
    </div>
  );
}
