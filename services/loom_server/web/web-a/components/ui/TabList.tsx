/** @jsxImportSource ../../lib/teact */
export type TabWithProperties = { id: string; title: string; badgeCount?: number; isBadgeActive?: boolean };
import type { TeactNode } from '../../lib/teact/teact';
import { memo, useEffect, useRef, useState } from '../../lib/teact/teact';

import buildClassName from '../../util/buildClassName';
import useHorizontalScroll from '../../hooks/useHorizontalScroll';
import useLastCallback from '../../hooks/useLastCallback';
import useResizeObserver from '../../hooks/useResizeObserver';
import useScrollToActiveTab from '../../hooks/useScrollToActiveTab';

import styles from './TabList.module.scss';
type OwnProps = {
  tabs: readonly TabWithProperties[];
  activeTab: number;
  className?: string;
  tabClassName?: string;
  indicatorClassName?: string;
  centered?: boolean;
  stretched?: boolean;
  itemAlignment?: 'vertical' | 'horizontal';
  withFadeMask?: boolean;
  fadeMaskClassName?: string;
  withKeyboardNavigation?: boolean;
  onSwitchTab: (index: number) => void;
  renderExtra?: (tab: TabWithProperties, index: number) => TeactNode;
};

const TabList = ({
  tabs,
  activeTab,
  className,
  tabClassName,
  indicatorClassName,
  centered,
  stretched,
  itemAlignment,
  withFadeMask,
  fadeMaskClassName,
  withKeyboardNavigation,
  renderExtra,
  onSwitchTab,
}: OwnProps) => {
  const containerRef = useRef<HTMLDivElement>();
  const clipPathContainerRef = useRef<HTMLDivElement>();
  const [clipPath, setClipPath] = useState<string>('');

  useHorizontalScroll(containerRef, !tabs.length, true);

  const updateClipPath = useLastCallback(() => {
    const clipPathContainer = clipPathContainerRef.current;
    const activeTabEl = activeTab >= 0 && clipPathContainer?.childNodes[activeTab] as HTMLElement | undefined;

    if (clipPathContainer && activeTabEl && clipPathContainer.offsetWidth > 0) {
      const { offsetLeft, offsetWidth } = activeTabEl;
      const containerWidth = clipPathContainer.offsetWidth;
      const left = (offsetLeft / containerWidth * 100).toFixed(1);
      const right = ((containerWidth - (offsetLeft + offsetWidth)) / containerWidth * 100).toFixed(1);

      setClipPath(`inset(0.25rem ${right}% 0.25rem ${left}% round var(--tab-radius))`);
    } else if (activeTab < 0) {
      setClipPath('inset(0 100% 0 100%)');
    }
  });

  useEffect(() => {
    updateClipPath();
  }, [activeTab, tabs]);

  useResizeObserver(clipPathContainerRef, updateClipPath);

  useScrollToActiveTab(containerRef, activeTab);

  const handleTabClick = useLastCallback((index: number) => {
    onSwitchTab(index);
  });

  const handleTabKeyDown = useLastCallback((index: number, e: React.KeyboardEvent<HTMLDivElement>) => {
    if (e.key !== 'Enter' && e.key !== ' ') return;

    e.preventDefault();
    handleTabClick(index);
  });

  if (!tabs.length) return undefined;
  // The active indicator repeats the tabs, so only the main row gets test ids
  const renderTab = (tab: TabWithProperties, index: number, isIndicator?: boolean) => {
    const isFocusable = withKeyboardNavigation && !isIndicator;

    return (
      <div
        key={tab.id ?? index}
        className={buildClassName(
          styles.tab,
          tabClassName,
          itemAlignment === 'vertical' && styles.vertical,
          stretched && styles.stretched,
        )}
        role={isFocusable ? 'tab' : undefined}
        aria-selected={isFocusable ? index === activeTab : undefined}
        tabIndex={isFocusable ? 0 : undefined}
        onClick={() => handleTabClick(index)}
        onKeyDown={isFocusable ? (e) => handleTabKeyDown(index, e) : undefined}
      >
        {tab.title}
        {renderExtra?.(tab, index)}
      </div>
    );
  };

  const tabListElement = (
    <div
      ref={containerRef}
      role={withKeyboardNavigation ? 'tablist' : undefined}
      className={buildClassName(
        'TabList',
        styles.container,
        withFadeMask && styles.withFadeMask,
        centered && styles.centered,
        itemAlignment === 'vertical' && styles.vertical,
        className,
        clipPath && styles.ready,
      )}
    >
      {tabs.map((tab, index) => renderTab(tab, index))}

      <div
        ref={clipPathContainerRef}
        className={buildClassName(styles.activeIndicator,
          centered && styles.centered,
          stretched && styles.stretched,
          indicatorClassName)}
        style={clipPath ? `clip-path: ${clipPath}` : undefined}
        aria-hidden
      >
        {tabs.map((tab, index) => renderTab(tab, index, true))}
      </div>
    </div>
  );
  return tabListElement;
};
export default memo(TabList);
