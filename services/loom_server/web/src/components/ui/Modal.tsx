import useHistoryBack from "../../../web-a/hooks/useHistoryBack";
import { useEffect, useRef, type ReactNode } from 'react';
import { Icon } from './Icon';

export function Modal({ title, subtitle, children, onClose, width = '30rem', footer }: {
  title: string; subtitle?: string; children: ReactNode; onClose: () => void; width?: string; footer?: ReactNode;
}) {
  const ref = useRef<HTMLDivElement>(null);
  useHistoryBack({ isActive: true, onBack: onClose });
  const close=useRef(onClose);close.current=onClose;
  useEffect(() => {
    const previous = document.activeElement as HTMLElement | null;
    const timer = setTimeout(() => {
      if(ref.current?.contains(document.activeElement))return;
      const first = ref.current?.querySelector<HTMLElement>('input:not([disabled]), textarea:not([disabled])');
      (first ?? ref.current?.querySelector('button') ?? ref.current)?.focus();
    }, 20);
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') { event.stopPropagation(); close.current(); }
      if (event.key === 'Tab' && ref.current) {
        const focusables = Array.from(ref.current.querySelectorAll<HTMLElement>('button:not([disabled]), input:not([disabled]), textarea:not([disabled]), select:not([disabled]), a[href]'));
        if (!focusables.length) return;
        const first = focusables[0], last = focusables[focusables.length - 1];
        if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
        else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
      }
    };
    document.addEventListener('keydown', onKey, true);
    return () => {
      clearTimeout(timer);
      document.removeEventListener('keydown', onKey, true);
      previous?.focus?.();
    };
  }, []);

  return (
    <div className="modal-backdrop" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose(); }}>
      <div className="modal-card" ref={ref} role="dialog" aria-modal="true" aria-label={title} tabIndex={-1} style={{ maxWidth: width }}>
        <div className="modal-header">
          <div className="modal-title-block">
            <h2>{title}</h2>
            {subtitle && <p>{subtitle}</p>}
          </div>
          <button type="button" className="ui-icon-btn" onClick={onClose} aria-label="Close dialog" title="Close">
            <Icon name="close" />
          </button>
        </div>
        <div className="modal-body">{children}</div>
        {footer && <div className="modal-footer">{footer}</div>}
      </div>
    </div>
  );
}

export function ConfirmDialog({ title, body, confirmLabel, danger = false, busy = false, onConfirm, onCancel }: {
  title: string; body: string; confirmLabel: string; danger?: boolean; busy?: boolean;
  onConfirm: () => void; onCancel: () => void;
}) {
  return (
    <Modal title={title} onClose={onCancel} width="26rem" footer={
      <>
        <button type="button" className="btn btn-text" onClick={onCancel}>Cancel</button>
        <button type="button" className={`btn btn-primary ${danger ? 'btn-danger' : ''}`} disabled={busy} onClick={onConfirm}>
          {busy ? 'Working…' : confirmLabel}
        </button>
      </>
    }>
      <p className="confirm-copy">{body}</p>
    </Modal>
  );
}
