import { expect, it } from 'vitest';
import { createResampler } from '../web-a/util/speech/speechAudio';

it('keeps resampling continuous across microphone worklet chunks', () => {
  for (const rate of [16000, 44100, 48000]) {
    const input=Float32Array.from({length:rate},(_,i)=>Math.sin(i/15));
    const whole=createResampler(rate)(input);
    expect(whole).toHaveLength(16000);
    const convert=createResampler(rate);
    const parts:number[]=[];
    for (let i=0;i<rate;i+=2048) parts.push(...convert(input.subarray(i,i+2048)));
    expect(Float32Array.from(parts)).toEqual(whole);
  }
});
