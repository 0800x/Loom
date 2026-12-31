type Member = { accountId: string; deviceId: string };
type Participant = Member & { id: string; state: string };

// The call endpoint can grant media permissions, but cannot add devices to
// this epoch. The MLS journal supplies the device/account pairs at export.
export function callRoster(members: Member[], initialRevision: number) {
  const devices = new Map(members.map(m => [m.deviceId, m.accountId]));
  if (!Number.isSafeInteger(initialRevision) || initialRevision < 1 ||
      devices.size !== members.length || !devices.size) throw Error('Invalid call roster');
  let revision = initialRevision;
  let previous = new Map<string, string>();
  return (next: number, participants: Participant[]) => {
    if (!Number.isSafeInteger(next) || next < revision || !Array.isArray(participants) ||
        participants.length > devices.size) return false;
    const accounts = new Set<string>();
    const current = new Map<string, string>();
    for (const p of participants) {
      if (!p || typeof p.id !== 'string' || !p.id || !p.accountId || !p.deviceId ||
          devices.get(p.deviceId) !== p.accountId ||
          (p.state !== 'joining' && p.state !== 'connected') ||
          accounts.has(p.accountId) || current.has(p.id) ||
          (previous.has(p.id) && previous.get(p.id) !== p.deviceId)) return false;
      accounts.add(p.accountId);
      current.set(p.id, p.deviceId);
    }
    revision = next;
    previous = current;
    return true;
  };
}
