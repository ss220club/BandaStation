import {
  type KeyboardEvent as ReactKeyboardEvent,
  type PointerEvent as ReactPointerEvent,
  useEffect,
  useLayoutEffect,
  useRef,
} from 'react';

import { useBackend } from '../../backend';
import type { NavigationData } from './types';

const flightKeys = {
  KeyW: 'forward',
  ArrowUp: 'forward',
  KeyS: 'reverse',
  ArrowDown: 'reverse',
  KeyA: 'left',
  ArrowLeft: 'left',
  KeyD: 'right',
  ArrowRight: 'right',
  KeyQ: 'yawLeft',
  KeyE: 'yawRight',
} as const;

type Order = (typeof flightKeys)[keyof typeof flightKeys];

function stopBlocked(state: NavigationData) {
  return !!(state.relocating || (state.jumping && !state.can_cancel_jump));
}

function isManualBlocked(data: NavigationData) {
  return !!(
    data.docked ||
    data.coupled ||
    data.preparing ||
    data.relocating ||
    data.jumping ||
    data.cruise?.phase === 3
  );
}

function axisBlocked(data: NavigationData, axis: Order) {
  return (
    isManualBlocked(data) ||
    (data.cruise?.phase === 2 && (axis === 'forward' || axis === 'reverse')) ||
    (axis === 'forward' && !data.engines_running)
  );
}

export function useHelm(data: NavigationData) {
  const { act } = useBackend();
  const current = useRef(data);
  current.current = data;
  const phase = data.cruise?.phase ?? 0;
  const previousPhase = useRef(phase);
  const manualBlocked = isManualBlocked(data);
  const held = useRef(new Map<string, Order>());
  const send = useRef<(button?: boolean) => void>(() => {});
  const brake = useRef<() => void>(() => {});

  useEffect(() => {
    let order = { forward: 0, side: 0, yaw: 0 };
    const transmit = (button = false) => {
      const active = new Set(held.current.values());
      const next = {
        forward: Number(active.has('forward')) - Number(active.has('reverse')),
        side: Number(active.has('right')) - Number(active.has('left')),
        yaw: Number(active.has('yawRight')) - Number(active.has('yawLeft')),
      };
      if (
        next.forward === order.forward &&
        next.side === order.side &&
        next.yaw === order.yaw
      )
        return;
      order = next;
      act('manual_helm', { ...order, button });
    };
    send.current = transmit;
    brake.current = () => {
      if (stopBlocked(current.current)) return;
      for (const [source, axis] of held.current) {
        if (
          current.current.cruise?.phase === 2 ||
          (axis !== 'yawLeft' && axis !== 'yawRight')
        )
          held.current.delete(source);
      }
      transmit();
      act('stop');
    };

    const release = () => {
      held.current.clear();
      transmit();
    };
    const down = (event: KeyboardEvent) => {
      const target = event.target as HTMLElement | null;
      if (
        event.defaultPrevented ||
        event.altKey ||
        event.ctrlKey ||
        event.metaKey ||
        target?.isContentEditable ||
        target?.closest('input, textarea, select')
      )
        return;

      if (
        event.key === ' ' &&
        !target?.closest('button, [role="button"], .Button, a')
      ) {
        event.preventDefault();
        if (!event.repeat) brake.current();
        return;
      }

      const key = event.code || event.key;
      if (!Object.hasOwn(flightKeys, key)) return;
      const axis = flightKeys[key as keyof typeof flightKeys];
      if (axisBlocked(current.current, axis)) return;
      event.preventDefault();
      if (event.repeat || held.current.has(key)) return;
      held.current.set(key, axis);
      transmit();
    };
    const up = (event: KeyboardEvent) => {
      const key = event.code || event.key;
      const released = held.current.delete(key);
      const focusedButton = held.current.delete(`button:${event.key}`);
      if (released || focusedButton) transmit();
    };
    const pointerEnd = (event: PointerEvent) => {
      if (held.current.delete(`pointer:${event.pointerId}`)) transmit();
    };
    const visibility = () => {
      if (document.hidden) release();
    };
    const interval = window.setInterval(() => {
      if (order.forward || order.side || order.yaw) {
        if (isManualBlocked(current.current) || document.hidden) release();
        else act('manual_helm', { renew: true });
      }
    }, 250);
    document.addEventListener('keydown', down);
    document.addEventListener('keyup', up);
    document.addEventListener('pointerup', pointerEnd);
    document.addEventListener('pointercancel', pointerEnd);
    document.addEventListener('visibilitychange', visibility);
    window.addEventListener('blur', release);
    return () => {
      window.clearInterval(interval);
      document.removeEventListener('keydown', down);
      document.removeEventListener('keyup', up);
      document.removeEventListener('pointerup', pointerEnd);
      document.removeEventListener('pointercancel', pointerEnd);
      document.removeEventListener('visibilitychange', visibility);
      window.removeEventListener('blur', release);
      release();
    };
  }, [act]);

  // DM releases the helm on cruise preparation and on exit from active cruise.
  // Drop unavailable inputs before the next renewal, keeping steering during entry.
  useLayoutEffect(() => {
    if (
      previousPhase.current !== phase &&
      (phase === 1 || previousPhase.current === 2)
    ) {
      held.current.clear();
    } else {
      for (const [source, axis] of held.current) {
        if (axisBlocked(data, axis)) held.current.delete(source);
      }
    }
    previousPhase.current = phase;
    send.current();
  }, [phase, manualBlocked, data.engines_running]);

  return {
    blocked: !!(
      !data.engines_running ||
      data.coupled ||
      data.preparing ||
      data.relocating ||
      data.jumping
    ),
    manualBlocked,
    stopBlocked: stopBlocked(data),
    brake: () => brake.current(),
    hold: (axis: Order) => ({
      role: 'button',
      captureKeys: false,
      disabled: axisBlocked(data, axis),
      // The tooltip injects its own bubbling pointer and keyboard handlers.
      onPointerDownCapture: (event: ReactPointerEvent) => {
        if (axisBlocked(data, axis) || event.button !== 0) return;
        held.current.set(`pointer:${event.pointerId}`, axis);
        send.current(true);
      },
      onKeyDownCapture: (event: ReactKeyboardEvent) => {
        if (
          axisBlocked(data, axis) ||
          (event.key !== ' ' && event.key !== 'Enter')
        )
          return;
        event.preventDefault();
        if (event.repeat) return;
        held.current.set(`button:${event.key}`, axis);
        send.current(true);
      },
      onBlur: () => {
        const space = held.current.delete('button: ');
        const enter = held.current.delete('button:Enter');
        if (space || enter) send.current();
      },
    }),
  };
}
