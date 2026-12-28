# Loom envelope

The white thread folds into an envelope on solid aqua (#00B4CB). The launcher master is loom-launcher-color.svg with its raster export in png/loom-app-icon-1024.png. Run `node scripts/generate-client-icons.cjs` with ImageMagick 6 to regenerate the platform assets. The Android adaptive layers include extra space for launcher masks.

The welcome and lock screens trace the two paths once in loom_envelope.dart. Reduced motion uses the static mark. The animated SVG also honors prefers-reduced-motion. Older loom-original exports are retained for reference.
