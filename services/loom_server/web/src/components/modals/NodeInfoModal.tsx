import type { LoomSession } from '../../lib/loom/session';
import { copyTextToClipboard } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Modal } from '../ui/Modal';

export function NodeInfoModal({ session, onClose }: { session: LoomSession; onClose: () => void }) {
  const info = session.serverInfo;
  return (
    <Modal title="Loom Node information" subtitle="This web client communicates exclusively with the Loom Node serving it." onClose={onClose} width="30rem" footer={
      <button type="button" className="btn btn-primary" onClick={onClose}>Close</button>
    }>
      {info ? (
        <>
          <div className="modal-section">
            <h4>Trust & verification</h4>
            <div className="info-rows">
              <div className="info-row"><span className="label">Challenge signature</span><span className={`status-pill ${session.nodeVerified ? '' : 'danger'}`}>{session.nodeVerified ? 'Verified (Ed25519)' : 'Unverified'}</span></div>
              <div className="info-row"><span className="label">Domain</span><span className="value">{info.domain}</span></div>
              <div className="info-row"><span className="label">Version</span><span className="value">{info.serverVersion}</span></div>
              <div className="info-row"><span className="label">Protocol</span><span className="value">{info.protocolVersion}</span></div>
              <div className="info-row"><span className="label">Registration</span><span className="value">{info.registration}</span></div>
              <div className="info-row"><span className="label">Federation</span><span className="value">{info.federationMode}</span></div>
            </div>
          </div>
          <div className="modal-section">
            <h4>Node identity</h4>
            <p style={{ fontSize: '0.8rem' }}>Node ID: {info.nodeId}</p>
            <div className="code-box">{info.fingerprint}</div>
            <button type="button" className="btn btn-secondary" onClick={() => void copyTextToClipboard(info.fingerprint)}><Icon name="copy" size={16} /> Copy fingerprint</button>
          </div>
          <div className="modal-section">
            <h4>Advertised capabilities</h4>
            <div className="capability-chips">
              {(info.capabilities ?? []).map((cap) => <span className="capability-chip" key={cap}>{cap}</span>)}
            </div>
          </div>
        </>
      ) : <p>Server information is unavailable. The Node may still be starting.</p>}
    </Modal>
  );
}
