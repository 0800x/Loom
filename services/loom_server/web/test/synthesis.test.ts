import { describe, expect, it } from 'vitest';
import { speechChunks } from '../src/speech/synthesis';

describe('on-device synthesis', () => {
  it('switches scripts at sentence boundaries and respects a manual language', () => {
    expect(speechChunks('سلام! Good morning.', 'auto').map(x => x.language)).toEqual(['fa','en-us']);
    expect(speechChunks('Loom', 'fa')[0].language).toBe('fa');
  });
  it('normalizes Persian keyboard variants and percentages before reading', () => {
    expect(speechChunks('يك، ۲٥٪؟', 'auto')).toEqual([{language:'fa', text:'یک, 25 درصد?'}]);
  });
  it('bounds unbroken Unicode input without splitting surrogate pairs', () => {
    const input = '🌱'.repeat(520);
    const chunks = speechChunks(input, 'auto');
    expect(chunks.map(x => x.text).join('')).toBe(input);
    expect(chunks.map(x => [...x.text].length)).toEqual([200,200,120]);
    expect(speechChunks(' \0 ', 'auto')).toEqual([]);
  });
});
