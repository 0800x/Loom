export type Pack = 'auto' | 'fa' | 'en-us';
export function speechChunks(text: string, mode: Pack) {
  // Bound CLI input and split at sentence or word boundaries, including Persian punctuation.
  const chunks: { text: string; language: string }[] = [];
  for (const sentence of text.replaceAll('\0', ' ').match(/[^.!?؟\n]+[.!?؟]*/gu) || []) {
    const language = mode === 'auto' ? (/\p{Script=Arabic}/u.test(sentence) ? 'fa' : 'en-us') : mode;
    const points = Array.from(sentence.trim());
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
