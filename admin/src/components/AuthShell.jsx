import Brand from './Brand';

export default function AuthShell({ children, footer = 'E-Vouchers · Authorized personnel only' }) {
  return (
    <div className="auth-page">
      <main className="auth-wrap">
        <div className="auth-brand">
          <Brand linked={false} />
        </div>
        {children}
        {footer ? <p className="auth-footer">{footer}</p> : null}
      </main>
    </div>
  );
}
