import { describe, expect, it } from 'vitest';
import { createTimelineView, fitTimelineView } from '../web-a/components/ui/mediaEditor/video/TrimTimeline';

describe('Web A video timeline', () => {
  it('initially covers the full video without exceeding its duration', () => {
    expect(fitTimelineView(createTimelineView(), undefined, 4)).toEqual({start:0,duration:4});
  });
  it('keeps both handles inside a zoomed viewport', () => {
    expect(fitTimelineView({start:0,duration:10}, {start:20,end:24}, 30)).toEqual({start:14,duration:10});
    expect(fitTimelineView({start:15,duration:2}, {start:3,end:9}, 20)).toEqual({start:3,duration:6});
  });
});
