// Adapted from Ajaxy/telegram-tt@205684b AttachmentModalItem and AttachmentModal.
// File references stay local until Loom encrypts each message.
import { useEffect, useState } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { mediaType } from '../../../../src/lib/loom/media';

function AttachmentModalItem({file, index, onDelete}: {
  file: File; index: number; onDelete?: (index: number) => void;
}) {
  const [url, setUrl] = useState('');
  const type = mediaType(file);
  useEffect(() => {
    if (!type.startsWith('image/') && !type.startsWith('video/')) return;
    const source = URL.createObjectURL(file);
    setUrl(source);
    return () => URL.revokeObjectURL(source);
  }, [file, type]);
  return <div title={file.name}>
    {url ? type.startsWith('video/') ? <video src={url} muted playsInline preload="metadata" />
      : <img alt={file.name} src={url} loading="lazy" /> : <Icon name="document" />}
    {onDelete && <button type="button" aria-label={'Remove ' + file.name} onClick={() => onDelete(index)}>
      <Icon name="close" size={16} />
    </button>}
  </div>;
}

export function AttachmentStrip({files, update}: {files: File[]; update: (files: File[]) => void}) {
  const handleDelete = (index: number) => update(files.filter((_, i) => i !== index));
  return <div className="attachment-strip" aria-label="Attachments">
    {files.map((file, i) => <AttachmentModalItem key={i + file.name} file={file} index={i} onDelete={handleDelete} />)}
  </div>;
}
