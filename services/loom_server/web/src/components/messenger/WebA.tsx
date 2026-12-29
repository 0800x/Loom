import { memo, useLayoutEffect, useRef } from 'react';
import { render } from '../../../web-a/Loom';
import type { View } from '../../../web-a/model';

export const WebA = memo(function WebA(view: View) {
  const ref = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const host = ref.current!;
    return () => {
      render(host);
    };
  }, []);
  useLayoutEffect(() => {
    render(ref.current!, view);
  });
  return <div ref={ref} className={'web-a web-a-' + view.kind} />;
});
