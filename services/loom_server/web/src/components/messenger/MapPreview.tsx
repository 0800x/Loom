import { useState } from 'react';

// Only request tiles after a deliberate choice. Even tile addresses reveal
// the approximate position to the Home Node and its upstream map provider.
export function MapPreview({
  lat,
  lon,
  choose,
}: {
  lat: number;
  lon: number;
  choose?: (a: number, b: number) => void;
}) {
  const [provider, select] = useState<'' | 'snapp' | 'node'>('');
  const [zoom, set] = useState(14);
  const [error, fail] = useState(false);
  if (!(Math.abs(lat) <= 90 && Math.abs(lon) <= 180)) return null;
  const n = 2 ** zoom;
  const x = ((lon + 180) / 360) * n;
  const y =
    ((1 - Math.asinh(Math.tan((Math.max(-85.0511, Math.min(85.0511, lat)) * Math.PI) / 180)) / Math.PI) / 2) *
    n;
  return (
    <section onClick={(e) => e.stopPropagation()} style={{ maxWidth: '100%', marginBlock: 8 }}>
      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
        {(['snapp', 'node'] as const).map((p) => (
          <button
            key={p}
            type="button"
            className="btn btn-text"
            aria-pressed={p === provider}
            onClick={() => {
              fail(false);
              select(provider === p ? '' : p);
            }}
          >
            {p === 'snapp' ? 'Snapp Maps' : 'Node / OSM'}
          </button>
        ))}
      </div>
      {!provider ? (
        <small>Loading tiles shares the map area with your node and map provider.</small>
      ) : (
        <>
          <div
            dir="ltr"
            style={{
              position: 'relative',
              overflow: 'hidden',
              height: 176,
              width: '100%',
              maxWidth: 480,
              borderRadius: 14,
              background: 'var(--wash)',
              cursor: choose ? 'crosshair' : 'default',
            }}
            onClick={(e) => {
              if (!choose) return;
              const rect = e.currentTarget.getBoundingClientRect();
              const tx = x + (e.clientX - rect.left - rect.width / 2) / 256,
                ty = y + (e.clientY - rect.top - rect.height / 2) / 256;
              choose(
                (Math.atan(Math.sinh(Math.PI * (1 - (2 * ty) / n))) * 180) / Math.PI,
                (((tx / n) * 360 + 360) % 360) - 180,
              );
            }}
          >
            {Array.from({ length: 9 }, (_, i) => {
              const a = Math.floor(x) + (i % 3) - 1,
                b = Math.floor(y) + Math.floor(i / 3) - 1;
              if (b < 0 || b >= n) return null;
              return (
                <img
                  key={i}
                  alt=""
                  draggable={false}
                  onError={() => fail(true)}
                  style={{
                    position: 'absolute',
                    width: 256,
                    height: 256,
                    maxWidth: 'none',
                    top: 'calc(50% + ' + Math.round((b - y) * 256) + 'px)',
                    left: 'calc(50% + ' + Math.round((a - x) * 256) + 'px)',
                    borderRadius: 0,
                  }}
                  src={
                    '/tiles/' +
                    (provider === 'snapp' ? 'snapp/' : '') +
                    zoom +
                    '/' +
                    ((a + n) % n) +
                    '/' +
                    b +
                    '.png'
                  }
                />
              );
            })}
            <span
              style={{
                position: 'absolute',
                top: '50%',
                left: '50%',
                transform: 'translate(-50%,-50%)',
                width: 16,
                height: 16,
                borderRadius: '50%',
                background: 'var(--color-primary)',
                border: '3px solid white',
                boxShadow: '0 0 4px #0008',
              }}
            />
          </div>
          {error && <small role="status">Tiles unavailable. Try another provider.</small>}
          <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
            {[-1, 1].map((d) => (
              <button
                type="button"
                key={d}
                className="ui-icon-btn"
                aria-label={d < 0 ? 'Zoom out' : 'Zoom in'}
                disabled={zoom + d < 2 || zoom + d > 17}
                onClick={() => {
                  fail(false);
                  set(zoom + d);
                }}
              >
                {d < 0 ? '−' : '+'}
              </button>
            ))}
            <a
              target="_blank"
              rel="noopener noreferrer"
              href={
                provider === 'snapp'
                  ? 'https://tile.snappmaps.ir/#' + zoom + '/' + lat + '/' + lon
                  : 'https://www.openstreetmap.org/?mlat=' +
                    lat +
                    '&mlon=' +
                    lon +
                    '#map=' +
                    zoom +
                    '/' +
                    lat +
                    '/' +
                    lon
              }
            >
              {provider === 'snapp' ? '© Snapp Maps · ' : ''}© OpenStreetMap contributors ↗
            </a>
          </div>
        </>
      )}
    </section>
  );
}
