import type { ReactNode } from 'react';

export function Icon({ name, className = '', size }: { name: string; className?: string; size?: number }) {
  const custom: Record<string, ReactNode> = {
    bookmark: <path d="M6 3.75A1.75 1.75 0 0 1 7.75 2h8.5A1.75 1.75 0 0 1 18 3.75V21l-6-3.8L6 21V3.75Z" />,
    'more-vertical': <path d="M12 5.5a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.6Zm0 6.8a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.6Zm0 6.8a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.6Z" transform="translate(0 1.7)" />,
    qr: <path d="M4 4h6v6H4V4Zm2 2v2h2V6H6Zm6-2h8v8h-8V4Zm2 2v4h4V6h-4ZM4 12h6v8H4v-8Zm2 2v4h2v-4H6Zm8-2h2v2h-2v-2Zm4 0h2v4h-2v-4Zm-4 4h2v4h-2v-4Zm2 2h2v2h-2v-2Zm4 0h2v2h-2v-2Z" />,
    'shield-check': <path d="M12 2 4 5.5v5.6c0 5.05 3.4 9.62 8 10.9 4.6-1.28 8-5.85 8-10.9V5.5L12 2Zm-1.1 13.4-3.2-3.2 1.4-1.4 1.8 1.8 4.2-4.2 1.4 1.4-5.6 5.6Z" />,
    moon: <path d="M20.4 14.4A8.5 8.5 0 0 1 9.6 3.6 8.5 8.5 0 1 0 20.4 14.4Z" />,
    sun: <path d="M12 7a5 5 0 1 1 0 10 5 5 0 0 1 0-10Zm0-6h2v3h-2V1Zm0 19h2v3h-2v-3ZM1 10h3v2H1v-2Zm19 0h3v2h-3v-2ZM3.5 3.5 5.4 1.6l2.1 2.1-1.9 1.9-2.1-2.1Zm13 17 1.9-1.9 2.1 2.1-1.9 1.9-2.1-2.1Zm2.1-19 1.9 1.9-2.1 2.1-1.9-1.9-1.9 1.9Zm-15 19 1.9-1.9-2.1-2.1-1.9 1.9 2.1 2.1Z" transform="translate(0 1) scale(.95)" />,
    play: <path d="M8 5.5v13l11-6.5-11-6.5Z" />,
    'lock-shield': <path d="M12 2 4 5v6.1c0 5.1 3.4 9.7 8 10.9 4.6-1.2 8-5.8 8-10.9V5l-8-3Zm-3 9V9a3 3 0 0 1 6 0v2h1v6H8v-6h1Zm2 0h2V9a1 1 0 0 0-2 0v2Z" />,
  };
  if (custom[name]) {
    return (
      <svg className={`svg-icon ${className}`} width={size ?? 22} height={size ?? 22} viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
        {custom[name]}
      </svg>
    );
  }
  return <span className={`icon icon-${name} ${className}`} style={size ? { fontSize: size } : undefined} aria-hidden="true" />;
}
