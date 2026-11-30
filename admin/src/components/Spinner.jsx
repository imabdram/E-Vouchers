export default function Spinner({ label = 'Loading', size = 'md', className = '' }) {
  return (
    <span
      className={`spinner spinner-${size} ${className}`.trim()}
      role="status"
      aria-label={label}
    />
  );
}
