// Adapted from telegram-tt 205684bc EmojiCategoryPill.tsx (GPL-3.0-or-later).
import { useEffect, useRef } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';

export function EmojiCategoryPill({
  categories,
  activeCategoryIndex,
  onCategorySelect,
}: {
  categories: { name: string; icon: string }[];
  activeCategoryIndex: number;
  onCategorySelect: (index: number) => void;
}) {
  const stripRef = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const strip = stripRef.current;
    const current = strip?.children[activeCategoryIndex] as HTMLElement | undefined;
    if (!strip || !current) return;
    const left = current.offsetLeft - strip.offsetWidth / 2 + current.offsetWidth / 2;
    strip.scrollTo({
      left,
      behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth',
    });
  }, [activeCategoryIndex]);
  return (
    <div ref={stripRef} className="EmojiPicker-header no-scrollbar">
      {categories.map((category, index) => (
        <button
          type="button"
          className="symbol-set-button ui-icon-btn"
          key={category.name}
          aria-pressed={index === activeCategoryIndex}
          aria-label={category.name}
          onClick={() => onCategorySelect(index)}
        >
          <Icon name={category.icon} size={20} />
        </button>
      ))}
    </div>
  );
}
