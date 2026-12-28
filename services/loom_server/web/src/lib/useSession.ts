import { useEffect, useState } from 'react';
import type { LoomSession } from './loom/session';

export function useSession(session: LoomSession): LoomSession {
  const [, setTick] = useState(0);
  useEffect(() => session.subscribe(() => setTick((tick) => tick + 1)), [session]);
  return session;
}
