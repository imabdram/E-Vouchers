import { useState } from 'react';
import Icon from './Icon';

export function Field({
  label,
  htmlFor,
  hint,
  error,
  children,
  className = '',
  required = false,
}) {
  return (
    <div className={`field ${error ? 'field-error' : ''} ${className}`.trim()}>
      {label ? (
        <label className="field-label" htmlFor={htmlFor}>
          {label}
          {required ? <span className="field-required" aria-hidden="true"> *</span> : null}
        </label>
      ) : null}
      {children}
      {error ? <p className="field-message field-message-error">{error}</p> : null}
      {!error && hint ? <p className="field-message">{hint}</p> : null}
    </div>
  );
}

export function PasswordField({
  id,
  label,
  value,
  onChange,
  autoComplete = 'current-password',
  placeholder = 'Enter your password',
  hint,
  disabled = false,
  required = false,
  autoFocus = false,
}) {
  const [visible, setVisible] = useState(false);
  return (
    <Field label={label} htmlFor={id} hint={hint} required={required}>
      <div className="input-with-action">
        <input
          id={id}
          name={id}
          className="input"
          type={visible ? 'text' : 'password'}
          value={value}
          onChange={(event) => onChange(event.target.value)}
          autoComplete={autoComplete}
          placeholder={placeholder}
          disabled={disabled}
          required={required}
          autoFocus={autoFocus}
          spellCheck="false"
        />
        <button
          type="button"
          className="input-action"
          onClick={() => setVisible((current) => !current)}
          aria-label={visible ? 'Hide password' : 'Show password'}
          aria-pressed={visible}
        >
          <Icon name={visible ? 'eyeOff' : 'eye'} size={19} />
        </button>
      </div>
    </Field>
  );
}
