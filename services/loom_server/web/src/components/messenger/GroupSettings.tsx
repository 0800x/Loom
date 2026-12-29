import { useEffect, useState } from 'react';
import { copyTextToClipboard } from '../../lib/clipboard';
import type { LoomSession, GroupDetail } from '../../lib/loom/session';
import { Avatar } from '../ui/Avatar';
import { WebA } from './WebA';

type Member = GroupDetail['members'][number];
type Request = { member: Member; status: string };
export function GroupSettings({ session, id }: { session: LoomSession; id: string }) {
  const path = '/api/v1/groups/' + encodeURIComponent(id);
  const [group, show] = useState<GroupDetail>(),
    [query, search] = useState(''),
    [link, setLink] = useState(''),
    [approval, setApproval] = useState(true);
  const [requests, list] = useState<Request[]>([]),
    [busy, wait] = useState(false),
    [notice, note] = useState(''),
    [version, refresh] = useState(0);
  const [profiles, save] = useState<Record<string, string>>({}),
    [memberStart, allow] = useState<boolean>();
  const self = group?.members.find((m) => m.deviceId === session.vault?.deviceId);
  const admin = self?.role === 'owner' || self?.role === 'admin';
  useEffect(() => {
    let alive = true;
    session.api
      .getGroup(id)
      .then(async (g) => {
        if (!alive) return;
        session.groupDetails[id] = g;
        show(g);
        const canEdit = g.members.some(
          (m) => m.deviceId === session.vault?.deviceId && ['owner', 'admin'].includes(m.role || ''),
        );
        const pending = canEdit
          ? await session.api.request<{ requests: Request[] }>('GET', path + '/join-requests')
          : { requests: [] };
        if (!alive) return;
        list(pending.requests);
        const accounts = new Map(
          [...g.members, ...pending.requests.map((r) => r.member)].map((m) => [m.accountId, m]),
        );
        const names: Record<string, string> = {};
        for (const m of accounts.values()) {
          if (!alive) return;
          try {
            const p = await session.api.request<{
              identityId: string;
              accountId: string;
              displayName: string;
              username: string;
            }>('GET', '/api/v1/groups/devices/' + encodeURIComponent(m.deviceId) + '/profile');
            if (p.identityId === m.identityId && p.accountId === m.accountId)
              names[m.identityId] = p.displayName || '@' + p.username;
          } catch {
            /* Revoked devices keep their identity label. */
          }
        }
        if (alive) save(names);
      })
      .catch(() => {
        if (alive) note('Could not load group details. Refresh to retry.');
      });
    session.api
      .request<{ available: boolean; memberStart: boolean }>('GET', path + '/call')
      .then((r) => {
        if (alive && r.available) allow(r.memberStart);
      })
      .catch(() => {});
    return () => {
      alive = false;
    };
  }, [session, id, version]);
  function label(m: Member) {
    return m.accountId === session.vault?.accountId
      ? 'You'
      : session.contacts.find((c) => c.identityId === m.identityId)?.displayName ||
          profiles[m.identityId] ||
          m.identityId.slice(0, 14);
  }
  async function run(fn: () => Promise<void>) {
    wait(true);
    note('');
    try {
      await fn();
    } catch {
      note('Action failed. Refresh to check your permissions and try again.');
    } finally {
      wait(false);
    }
  }
  const members = Array.from(new Map(group?.members.map((m) => [m.accountId, m])).values());
  return (
    <div className="group-settings">
      <header>
        <h3>Group settings</h3>
        <button className="btn btn-text" disabled={busy} onClick={() => refresh((v) => v + 1)}>
          Refresh
        </button>
      </header>
      {notice && <p role="status">{notice}</p>}
      {admin && (
        <fieldset disabled={busy}>
          {memberStart !== undefined && (
            <div className="adjust">
              Members can start calls
              <WebA
                kind="switch"
                label="Members can start calls"
                checked={memberStart}
                onCheck={(v) =>
                  void run(async () => {
                    const r = await session.api.request<{ memberStart: boolean }>(
                      'POST',
                      path + '/call/preferences',
                      { memberStart: v },
                    );
                    allow(r.memberStart);
                    window.dispatchEvent(new Event('loom-room-refresh'));
                  })
                }
              />
            </div>
          )}
          <h4>Invite link</h4>
          <div className="adjust">
            Approve new members
            <WebA kind="switch" label="Approve new members" checked={approval} onCheck={setApproval} />
          </div>
          <p>Links expire in 7 days. Creating a link replaces the old link and its pending requests.</p>
          <button
            className="btn btn-primary"
            onClick={() => {
              if (confirm('Replace any existing invite link?'))
                void run(async () => {
                  const r = await session.api.request<{ token: string }>('POST', path + '/invites', {
                    mode: approval ? 'approval' : 'open',
                    expiresInHours: 168,
                  });
                  setLink(new URL('/g/' + encodeURIComponent(r.token), location.origin).href);
                  list([]);
                });
            }}
          >
            Create invite link
          </button>
          <button
            className="btn btn-text"
            onClick={() => {
              if (confirm('Revoke all active invite links?'))
                void run(async () => {
                  await session.api.request('DELETE', path + '/invites');
                  setLink('');
                  list([]);
                  note('Links revoked.');
                });
            }}
          >
            Revoke links
          </button>
          {link && (
            <>
              <input
                aria-label="Group invite link"
                readOnly
                value={link}
                onFocus={(e) => e.target.select()}
              />
              <button
                className="btn btn-text"
                onClick={() =>
                  void run(async () => {
                    await copyTextToClipboard(link);
                    note('Link copied.');
                  })
                }
              >
                Copy link
              </button>
            </>
          )}
          <h4>Join requests · {requests.length}</h4>
          {requests.map(({ member: m, status }) => (
            <div key={m.deviceId}>
              <bdi>{label(m)}</bdi> · {status}
              {[true, false].map((approve) => (
                <button
                  key={String(approve)}
                  className="btn btn-text"
                  disabled={approve && status === 'approved'}
                  onClick={() =>
                    void run(async () => {
                      await session.api.request(
                        'POST',
                        path + '/join-requests/' + encodeURIComponent(m.deviceId),
                        { approve },
                      );
                      refresh((v) => v + 1);
                    })
                  }
                >
                  {approve ? 'Approve' : 'Decline'}
                </button>
              ))}
            </div>
          ))}
          {requests.some((r) => r.status === 'approved') && (
            <p>An admin on a native client must complete the MLS invitation.</p>
          )}
        </fieldset>
      )}
      <h4>
        {members.length} members · {group?.members.length || 0} devices
      </h4>
      <input
        type="search"
        placeholder="Search members"
        value={query}
        onChange={(e) => search(e.target.value)}
      />
      {members
        .filter((m) => label(m).toLowerCase().includes(query.trim().toLowerCase()))
        .map((m) => (
          <div className="member-row" key={m.accountId}>
            <Avatar size={40} name={label(m)} seed={m.identityId} />
            <bdi>{label(m)}</bdi>
            <small>
              {m.role} · {group!.members.filter((d) => d.accountId === m.accountId).length} device(s)
            </small>
          </div>
        ))}
    </div>
  );
}
