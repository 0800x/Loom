// Adapted from Ajaxy/telegram-tt 5ccf8da8192c3013ef64609d4624dc94b33a3c6a.
// Alexander Zinchuk and telegram-tt contributors, GPL-3.0-or-later.
import { useRef, useState } from 'react';

export type History<MediaEditDocument> = {
  past: MediaEditDocument[];
  present: MediaEditDocument;
  future: MediaEditDocument[];
  draft?: MediaEditDocument;
};

export default function useEditHistory<MediaEditDocument>(initialDocument: MediaEditDocument, saved?: History<MediaEditDocument>) {
  const [history, setHistory] = useState<History<MediaEditDocument>>(saved ?? { past: [], present: initialDocument, future: [] });
  const historyRef = useRef(history);

  const updateHistory = (next: History<MediaEditDocument>) => {
    historyRef.current = next;
    setHistory(next);
  };

  const getDoc = () => {
    const { draft, present } = historyRef.current;
    return draft || present;
  };

  const preview = (doc: MediaEditDocument) => {
    updateHistory({ ...historyRef.current, draft: doc });
  };

  const commit = (doc: MediaEditDocument) => {
    const { past, present } = historyRef.current;
    if (doc === present) return;

    updateHistory({ past: [...past.slice(-39), present], present: doc, future: [] });
  };

  const undo = () => {
    const { past, present, future } = historyRef.current;
    if (!past.length) return;

    updateHistory({ past: past.slice(0, -1), present: past[past.length - 1], future: [...future, present] });
  };

  const redo = () => {
    const { past, present, future } = historyRef.current;
    if (!future.length) return;

    updateHistory({ past: [...past, present], present: future[future.length - 1], future: future.slice(0, -1) });
  };

  const reset = (doc: MediaEditDocument) => {
    updateHistory({ past: [], present: doc, future: [] });
  };

  return {
    history,
    doc: history.draft || history.present,
    presentDoc: history.present,
    canUndo: history.past.length > 0,
    canRedo: history.future.length > 0,
    getDoc,
    preview,
    commit,
    undo,
    redo,
    reset,
  };
}
