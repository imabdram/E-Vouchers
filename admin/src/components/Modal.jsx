import { useEffect, useId, useRef } from 'react';
import { createPortal } from 'react-dom';
import Icon from './Icon';

const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]):not([type="hidden"]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

export default function Modal({
  title,
  subtitle,
  onClose,
  children,
  footer,
  size = 'md',
  closeDisabled = false,
  closeLabel = 'Close dialog',
}) {
  const titleId = useId();
  const subtitleId = useId();
  const panelRef = useRef(null);

  useEffect(() => {
    const previousFocus = document.activeElement;
    document.body.classList.add('modal-open');

    const panel = panelRef.current;
    const firstInput = panel?.querySelector(
      'input:not([type="hidden"]):not([disabled]), select:not([disabled]), textarea:not([disabled])',
    );
    const focusTarget = firstInput || panel;
    focusTarget?.focus?.({ preventScroll: true });

    const handleKeyDown = (event) => {
      if (event.key === 'Escape' && !closeDisabled) {
        event.preventDefault();
        onClose?.();
        return;
      }
      if (event.key !== 'Tab' || !panel) return;
      const focusable = Array.from(panel.querySelectorAll(FOCUSABLE)).filter(
        (element) => element.offsetParent !== null,
      );
      if (focusable.length === 0) {
        event.preventDefault();
        panel.focus();
        return;
      }
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (event.shiftKey && document.activeElement === first) {
        event.preventDefault();
        last.focus();
      } else if (!event.shiftKey && document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    };

    document.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('keydown', handleKeyDown);
      document.body.classList.remove('modal-open');
      if (previousFocus instanceof HTMLElement) {
        previousFocus.focus?.({ preventScroll: true });
      }
    };
  }, [onClose, closeDisabled]);

  function handleBackdrop(event) {
    if (event.target !== event.currentTarget || closeDisabled) return;
    onClose?.();
  }

  return createPortal(
    <div className="modal-overlay" onMouseDown={handleBackdrop}>
      <div
        ref={panelRef}
        className={`modal modal-${size}`}
        role="dialog"
        aria-modal="true"
        aria-labelledby={title ? titleId : undefined}
        aria-describedby={subtitle ? subtitleId : undefined}
        tabIndex={-1}
      >
        <header className="modal-head">
          <div>
            {title ? <h2 id={titleId}>{title}</h2> : null}
            {subtitle ? <p id={subtitleId}>{subtitle}</p> : null}
          </div>
          <button
            type="button"
            className="modal-close"
            onClick={onClose}
            disabled={closeDisabled}
            aria-label={closeLabel}
          >
            <Icon name="close" size={19} />
          </button>
        </header>
        <div className="modal-body">{children}</div>
        {footer ? <footer className="modal-footer">{footer}</footer> : null}
      </div>
    </div>,
    document.body,
  );
}
