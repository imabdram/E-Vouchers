import { Link } from 'react-router-dom';

export function BrandMark({ size = 40 }) {
  return (
    <span
      className="brand-mark"
      style={{ width: size, height: size, borderRadius: Math.round(size * 0.3) }}
      aria-hidden="true"
    >
      <svg
        width={Math.round(size * 0.62)}
        height={Math.round(size * 0.62)}
        viewBox="0 0 24 24"
        fill="none"
      >
        <path
          d="M4 7.5A1.5 1.5 0 0 1 5.5 6h13A1.5 1.5 0 0 1 20 7.5v2a2.5 2.5 0 0 0 0 5v2a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 16.5v-2a2.5 2.5 0 0 0 0-5v-2Z"
          stroke="#fff"
          strokeWidth="1.6"
          strokeLinejoin="round"
        />
        <path
          d="M9 9.5h6M9 12h6M9 14.5h4"
          stroke="#F26A74"
          strokeWidth="1.7"
          strokeLinecap="round"
        />
      </svg>
    </span>
  );
}

export default function Brand({
  linked = true,
  subtitle = 'Admin console',
  className = '',
}) {
  const content = (
    <>
      <BrandMark />
      <span className="brand-text">
        <strong>E-Vouchers</strong>
        <small>{subtitle}</small>
      </span>
    </>
  );

  if (!linked) {
    return <div className={`brand ${className}`.trim()}>{content}</div>;
  }

  return (
    <Link className={`brand ${className}`.trim()} to="/" aria-label="E-Vouchers dashboard">
      {content}
    </Link>
  );
}
