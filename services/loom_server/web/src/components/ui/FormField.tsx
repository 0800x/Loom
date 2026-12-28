import { useId, type InputHTMLAttributes, type ReactNode, type TextareaHTMLAttributes } from 'react';
import { Icon } from './Icon';

export function FormField({ label, icon, trailing, id, ...props }: InputHTMLAttributes<HTMLInputElement> & {
  label: string; icon?: string; trailing?: ReactNode;
}) {
  const generated = useId();
  const inputId = id ?? generated;
  return (
    <div className={`form-field ${icon ? 'has-icon' : ''} ${trailing ? 'has-trailing' : ''}`}>
      {icon && <span className="field-leading-icon"><Icon name={icon} size={20} /></span>}
      <input id={inputId} placeholder=" " {...props} />
      <label htmlFor={inputId}>{label}</label>
      {trailing && <div className="field-trailing">{trailing}</div>}
    </div>
  );
}

export function TextAreaField({ label, id, ...props }: TextareaHTMLAttributes<HTMLTextAreaElement> & { label: string }) {
  const generated = useId();
  const inputId = id ?? generated;
  return (
    <div className="form-field textarea-field">
      <textarea id={inputId} placeholder=" " {...props} />
      <label htmlFor={inputId}>{label}</label>
    </div>
  );
}
