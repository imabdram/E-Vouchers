import { useEffect, useRef, useState } from 'react';
import { copyText } from '../format';
import Icon from './Icon';

export default function CopyButton({
  value,
  label = 'Copy',
  className = 'btn btn-secondary btn-sm',
  disabled = false,
}) {
  const [copied, setCopied] = useState(false);
  const [failed, setFailed] = useState(false);
  const timer = useRef(null);

  useEffect(() => () => clearTimeout(timer.current), []);

  async function handleCopy() {
    const ok = await copyText(value);
    setCopied(ok);
    setFailed(!ok);
    clearTimeout(timer.current);
    timer.current = setTimeout(() => {
      setCopied(false);
      setFailed(false);
    }, 2200);
  }

  return (
    <button
      type="button"
      className={className}
      onClick={handleCopy}
      disabled={disabled || !value}
      aria-live="polite"
    >
      <Icon name={copied ? 'check' : 'copy'} size={15} />
      {copied ? 'Copied' : failed ? 'Copy failed' : label}
    </button>
  );
}
