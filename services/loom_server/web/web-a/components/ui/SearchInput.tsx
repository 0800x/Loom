// Adapted from Telegram Web A src/components/ui/SearchInput.tsx.
import { memo, useRef, useState } from 'react';
import { Icon } from '../../../src/components/ui/Icon';
import './SearchInput.scss';

type OwnProps = {
  resultsItemSelector?: string;
  value: string;
  placeholder: string;
  label?: string;
  onChange: (value: string) => void;
  onStartBackspace?: VoidFunction;
  onFocus?: VoidFunction;
  onBlur?: VoidFunction;
  onEnter?: VoidFunction;
};
export const SearchInput = memo(function SearchInput({
  resultsItemSelector, value, placeholder, label, onChange, onFocus, onBlur, onEnter, onStartBackspace,
}: OwnProps) {
  const inputRef = useRef<HTMLInputElement>(null);
  const [isInputFocused, setFocused] = useState(false);
  function handleChange(event: React.ChangeEvent<HTMLInputElement>) {
    const { currentTarget } = event;
    onChange(currentTarget.value);

    if (!isInputFocused) {
      handleFocus();
    }
  }

  function handleFocus() {
    setFocused(true);
    onFocus?.();
  }

  function handleBlur() {
    setFocused(false);
    onBlur?.();
  }

  const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.nativeEvent.isComposing || e.keyCode === 229) return;
    if (e.key === 'Enter') {
      if (onEnter) {
        e.preventDefault();
        onEnter();
        return;
      }

      if (resultsItemSelector) {
        const element = document.querySelector(resultsItemSelector) as HTMLElement;
        if (element) {
          element.focus();
        }
      }
    }

    if (resultsItemSelector && e.key === 'ArrowDown') {
      const element = document.querySelector(resultsItemSelector) as HTMLElement;
      if (element) {
        element.focus();
      }
    }

    if (e.key === 'Backspace' && e.currentTarget.selectionStart === 0 && e.currentTarget.selectionEnd === 0) {
      onStartBackspace?.();
    }
  };


  return (
    <div className={'SearchInput' + (isInputFocused ? ' has-focus' : '')}>
      <span className="icon-container-left"><Icon name="search" size={22} /></span>
      <input ref={inputRef} type="text" dir="auto" placeholder={placeholder}
        aria-label={label || placeholder} className="form-control" value={value}
        autoComplete="off" enterKeyHint="search" onChange={handleChange}
        onFocus={handleFocus} onBlur={handleBlur} onKeyDown={handleKeyDown} />
      {value && <button className="ui-icon-btn icon-container-right" type="button" aria-label="Clear search"
        onClick={() => { onChange(''); inputRef.current?.focus(); }}>
        <Icon name="close" size={18} />
      </button>}
    </div>
  );
});
