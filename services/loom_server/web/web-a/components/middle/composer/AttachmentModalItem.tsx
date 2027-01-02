// Adapted from Ajaxy/telegram-tt@205684b AttachmentModalItem and AttachmentModal.
// File references stay local until Loom encrypts each message.
import { useEffect, useState } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { mediaType } from '../../../../src/lib/loom/media';

function AttachmentModalItem({file, index, active, select, thumbnail, onDelete}: {
  file: File; thumbnail?: string; index: number; active: boolean; select(file: File): void; onDelete?: (index: number) => void;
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
    <button className="studio-select" type="button" aria-label={'Edit ' + file.name} aria-pressed={active} onClick={() => select(file)}>
    {url ? type.startsWith('video/') ? <video src={url} muted playsInline preload="metadata" />
      : <img alt={file.name} src={thumbnail ?? url} loading="lazy" /> : <Icon name="document" />}
    </button>
    {onDelete && <button type="button" aria-label={'Remove ' + file.name} onClick={() => onDelete(index)}>
      <Icon name="close" size={16} />
    </button>}
  </div>;
}

export function AttachmentStrip({files, update, active, select, thumbnailFor}: {
  thumbnailFor?(file: File): string | undefined;
  active: File; select(file: File): void; files: File[]; update: (files: File[]) => void;
}) {
  const handleDelete = (index: number) => update(files.filter((_, i) => i !== index));
  return <div className="attachment-strip" aria-label="Attachments">
    {files.map((file, i) => <AttachmentModalItem key={i + file.name} file={file} thumbnail={thumbnailFor?.(file)} index={i} active={active === file} select={select} onDelete={handleDelete} />)}
  </div>;
}
