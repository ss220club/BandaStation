import { useEffect, useState } from 'react';

import { SegmentedProgress } from './SegmentedProgress';
import type { NavigationData } from './types';

/** Whole seconds as a short clock for the jump or approach ETA. */
export function formatSeconds(seconds: number) {
  const total = Math.max(0, Math.ceil(seconds));
  const minutes = Math.floor(total / 60);
  return minutes
    ? `${minutes}:${String(total % 60).padStart(2, '0')}`
    : `${total} с`;
}

/** Extrapolate the countdown between server updates; a fresh value resets it. */
function useCountdown(initial: number | null | undefined) {
  const [seconds, setSeconds] = useState(initial ?? null);
  useEffect(() => {
    setSeconds(initial ?? null);
  }, [initial]);
  useEffect(() => {
    if (initial == null) {
      return;
    }
    const timer = setInterval(() => {
      setSeconds((value) => (value == null ? value : Math.max(0, value - 1)));
    }, 1000);
    return () => clearInterval(timer);
  }, [initial]);
  return seconds;
}

/** Full-screen transit display: the hull has no chart, position or speed until arrival. */
export function BluespaceJump({ data }: { data: NavigationData }) {
  const progress = Math.min(1, Math.max(0, data.jump_progress ?? 0));
  const percent = Math.floor(progress * 100);
  const seconds = useCountdown(data.jump_eta);
  return (
    <div className="SpaceNavigation__jump-screen">
      <div className="SpaceNavigation__jump-scan" aria-hidden="true" />
      <section className="SpaceNavigation__jump-panel">
        <span className="SpaceNavigation__jump-kicker">HYPERSPACE TRANSIT</span>
        <div className="SpaceNavigation__jump-bar">
          <SegmentedProgress
            title="БЛЮСПЕЙС-ПЕРЕХОД"
            caption={data.status}
            value={progress}
          />
        </div>
        <div className="SpaceNavigation__jump-readout">
          <strong>{percent}%</strong>
          {seconds != null && <span>{formatSeconds(seconds)}</span>}
        </div>
      </section>
    </div>
  );
}
