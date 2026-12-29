import { currentSlot, slots, registered, selectSlot } from '../../lib/loom/accounts';
import { Icon } from '../ui/Icon';
export function Accounts({ ready = false, remembered = true }) {
  const active = currentSlot();
  const others = slots.filter((s) => s !== active && registered(s));
  const next = slots.find((s) => s !== active && !registered(s));
  if (!ready && !others.length) return null;
  return (
    <div className={ready ? 'accounts' : 'accounts auth-accounts'}>
      {others.map((s) => (
        <button type="button" className="menu-item" key={s} onClick={() => selectSlot(s)}>
          <Icon name="user" />
          Switch to account {s + 1}
        </button>
      ))}
      {ready && remembered && next !== undefined && (
        <button type="button" className="menu-item" onClick={() => selectSlot(next)}>
          <Icon name="add" />
          Add account
        </button>
      )}
    </div>
  );
}
