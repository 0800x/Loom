export type Pack = 'auto' | 'fa' | 'en-us';
export function speechChunks(text: string, mode: Pack) {
  // Bound CLI input and split at sentence or word boundaries, including Persian punctuation.
  const chunks: { text: string; language: string }[] = [];
  for (const sentence of text.replaceAll('\0', ' ').match(/[^.!?؟\n]+[.!?؟]*/gu) || []) {
    const language = mode === 'auto' ? (/\p{Script=Arabic}/u.test(sentence) ? 'fa' : 'en-us') : mode;
    // Normalize Arabic keyboard variants only for spoken output.
    const normalized = language === 'fa' ? sentence
      .replace(/[يى]/g, 'ی').replace(/ك/g, 'ک')
      .replace(/[۰-۹٠-٩]/g, digit => String(digit.charCodeAt(0) & 15))
      .replace(/٪/g, ' درصد').replace(/،/g, ',').replace(/؛/g, ';')
      .replace(/؟/g, '?').replace(/ـ/g, '') : sentence;
    const points = Array.from(normalized.trim());
    while (points.length) {
      let count = Math.min(points.length, 200);
      if (points.length > count) {
        const space = points.lastIndexOf(' ', count - 1);
        if (space > 80) count = space + 1;
      }
      const part = points.splice(0, count).join('').trim();
      if (part) chunks.push({text: part, language});
    }
  }
  return chunks;
}
