import { storage } from 'common/storage';
import {
  type CSSProperties,
  type PropsWithChildren,
  useEffect,
  useRef,
  useState,
} from 'react';
import { Floating, Icon } from 'tgui-core/components';
import { addScrollableNode, removeScrollableNode } from 'tgui-core/events';
import { useBackend } from '../../backend';
import type { Config } from '../../events/types';
import {
  type DisplayTelemetry,
  displayFeedback,
  type FeedbackLevel,
} from './displayFeedback';

type Effects = 'full' | 'soft' | 'off';
type Palette = NonNullable<Config['neural_palette']>['id'];

const PALETTE_LABELS: Record<Palette, string> = {
  blue: 'Синяя',
  green: 'Зелёная',
  graphite: 'Графитовая',
  amber: 'Янтарная',
  violet: 'Фиолетовая',
};

const EFFECT_LABELS: Record<Effects, string> = {
  soft: 'Мягкие',
  full: 'Полные',
  off: 'Выключены',
};
const BOOT_STEPS = [
  'ПОДГОТОВКА БУФЕРА ЭКРАНА',
  'ПОДКЛЮЧЕНИЕ РАБОЧЕЙ СРЕДЫ',
  'ОТКРЫТИЕ ПРИЛОЖЕНИЯ',
];
const seenStartups = new Set<string>();

function rememberStartup(key: string | null) {
  if (!key) return;
  seenStartups.add(key);
  try {
    sessionStorage.setItem(key, 'ready');
  } catch {}
}

function startupSeen(key: string | null) {
  if (!key) return true;
  try {
    return seenStartups.has(key) || sessionStorage.getItem(key) === 'ready';
  } catch {
    return seenStartups.has(key);
  }
}

export function NeuralShell({
  children,
  application,
  telemetry,
}: PropsWithChildren<{ application: string; telemetry?: DisplayTelemetry }>) {
  const { act, config } = useBackend();
  const appearance = config.neural_palette;
  const palette = appearance?.id ?? 'blue';
  const meterColors =
    appearance &&
    ({
      '--neural-meter-core': appearance.core,
      '--neural-meter-cpu': appearance.cpu,
      '--neural-meter-ram': appearance.ram,
    } as CSSProperties);
  const feedback = displayFeedback(telemetry);
  const [heldLevel, setHeldLevel] = useState<FeedbackLevel>(feedback.level);
  useEffect(() => {
    if (feedback.level >= heldLevel) {
      setHeldLevel(feedback.level);
      return;
    }
    const timer = window.setTimeout(() => setHeldLevel(feedback.level), 2500);
    return () => window.clearTimeout(timer);
  }, [feedback.level, heldLevel]);
  const feedbackLevel = Math.max(heldLevel, feedback.level) as FeedbackLevel;
  const preferenceKey = `aiOS-effects-v1:${config.client.ckey}`;
  const paletteKey = `aiOS-palette:${config.client.ckey}`;
  const bootKey = config.neural_startup
    ? `aiOS-session-boot:${config.neural_startup}`
    : null;
  const [effects, setEffects] = useState<Effects>('soft');
  const [loaded, setLoaded] = useState(false);
  const preferenceEdited = useRef(false);
  const paletteEdited = useRef<string | null>(null);
  const [reduced, setReduced] = useState(false);
  const [phase, setPhase] = useState(() => (startupSeen(bootKey) ? 3 : 0));
  const bootTimers = useRef<number[]>([]);
  const workspace = useRef<HTMLDivElement>(null);
  const bootScreen = useRef<HTMLDivElement>(null);
  const previousFocus = useRef<HTMLElement | null>(null);
  useEffect(() => {
    let alive = true;
    preferenceEdited.current = false;
    setLoaded(false);
    const apply = (mode: Effects) => {
      if (alive && !preferenceEdited.current) {
        setEffects(mode);
        setLoaded(true);
      }
    };
    const fallback = window.setTimeout(() => apply('soft'), 1500);
    storage
      .get(preferenceKey)
      .then((value) => {
        window.clearTimeout(fallback);
        apply(value === 'full' || value === 'off' ? value : 'soft');
      })
      .catch(() => {
        window.clearTimeout(fallback);
        apply('soft');
      });
    return () => {
      alive = false;
      window.clearTimeout(fallback);
    };
  }, [preferenceKey]);
  useEffect(() => {
    if (!appearance?.import_legacy) return;
    let alive = true;
    storage
      .get(paletteKey)
      .then((value) => {
        if (
          alive &&
          paletteEdited.current !== paletteKey &&
          value === 'graphite'
        ) {
          act('set_neural_palette', { palette: value, import_legacy: 1 });
        }
      })
      .catch(() => {});
    return () => {
      alive = false;
    };
  }, [act, appearance?.import_legacy, paletteKey]);
  useEffect(() => {
    const query = window.matchMedia('(prefers-reduced-motion: reduce)');
    const update = () => setReduced(query.matches);
    update();
    query.addEventListener('change', update);
    return () => query.removeEventListener('change', update);
  }, []);
  useEffect(() => {
    const node = workspace.current;
    if (node) {
      addScrollableNode(node);
    }
    return () => {
      if (node) {
        removeScrollableNode(node);
      }
    };
  }, []);
  useEffect(() => {
    if (!loaded) {
      return;
    }
    if (reduced || effects === 'off' || startupSeen(bootKey)) {
      setPhase(3);
      rememberStartup(bootKey);
      return;
    }
    rememberStartup(bootKey);
    setPhase(0);
    bootTimers.current = [1, 2, 3].map((step) =>
      window.setTimeout(() => setPhase(step), step * 700),
    );
    return () => bootTimers.current.forEach(window.clearTimeout);
  }, [bootKey, loaded, reduced, effects]);
  const effectiveEffects = reduced || !loaded ? 'off' : effects;
  const booting = phase < 3 && !reduced && (!loaded || effects !== 'off');
  useEffect(() => {
    if (!booting) {
      return;
    }
    previousFocus.current =
      document.activeElement instanceof HTMLElement
        ? document.activeElement
        : null;
    const screen = bootScreen.current;
    screen?.focus();
    return () => {
      if (
        document.activeElement === screen ||
        document.activeElement === document.body
      ) {
        const prior = previousFocus.current;
        if (prior?.isConnected && !prior.closest('.Floating')) {
          prior.focus();
        } else {
          workspace.current?.focus();
        }
      }
    };
  }, [booting]);
  const skipStartup = () => {
    rememberStartup(bootKey);
    bootTimers.current.forEach(window.clearTimeout);
    setPhase(3);
  };
  const chooseEffects = (mode: Effects) => {
    preferenceEdited.current = true;
    setEffects(mode);
    setLoaded(true);
    storage.set(preferenceKey, mode).catch(() => {});
  };
  const choosePalette = (next: Palette) => {
    paletteEdited.current = paletteKey;
    act('set_neural_palette', { palette: next });
  };
  return (
    <div
      className={`AiOS__shell AiOS--${palette} AiOS__shell--${effectiveEffects} AiOS__shell--load${feedbackLevel}${booting ? ' AiOS__shell--booting' : ' AiOS__shell--ready'}`}
      style={meterColors || undefined}
    >
      <div
        className="AiOS__desktop"
        inert={booting}
        aria-hidden={booting || undefined}
      >
        <div className="AiOS__systemBar">
          <span className="AiOS__wordmark">
            NT<span>/</span>OS
          </span>
          <span className="AiOS__applicationName">{application}</span>
          {!booting && (
            <Floating
              placement="bottom-end"
              contentClasses={`AiOS AiOS--${palette} AiOS__settings`}
              content={
                <>
                  {!!appearance && (
                    <label>
                      Цветовая схема
                      <select
                        value={palette}
                        onChange={(event) =>
                          choosePalette(event.currentTarget.value as Palette)
                        }
                      >
                        {Object.entries(PALETTE_LABELS).map(([id, label]) => (
                          <option key={id} value={id}>
                            {label}
                          </option>
                        ))}
                      </select>
                    </label>
                  )}
                  <label>
                    Анимации
                    <select
                      value={reduced ? 'off' : effects}
                      disabled={!loaded || reduced}
                      onChange={(event) =>
                        chooseEffects(event.currentTarget.value as Effects)
                      }
                    >
                      {Object.entries(EFFECT_LABELS).map(([mode, label]) => (
                        <option key={mode} value={mode}>
                          {label}
                        </option>
                      ))}
                    </select>
                  </label>
                  {reduced && <span>Движение ограничено в системе.</span>}
                </>
              }
            >
              <button
                type="button"
                className="AiOS__settingsTrigger"
                aria-label="Настройки экрана"
                title="Настройки экрана"
              >
                <Icon name="cog" />
              </button>
            </Floating>
          )}
        </div>
        <div className="AiOS__workspace" ref={workspace} tabIndex={-1}>
          {children}
        </div>
        {feedbackLevel > 0 && (
          <div className="AiOS__displayFeedback">
            {heldLevel > feedback.level
              ? 'Экран стабилизируется'
              : feedback.reason}
          </div>
        )}
      </div>
      <div className="AiOS__interference" aria-hidden="true">
        <i className="AiOS__interferenceBand" />
        <i className="AiOS__interferenceNoise" />
      </div>
      {booting && (
        <div
          ref={bootScreen}
          className={`AiOS__bootScreen AiOS__bootScreen--phase${phase}`}
          role="button"
          tabIndex={0}
          aria-label="Запуск NT OS. Двойной клик или Enter — пропустить."
          onDoubleClick={skipStartup}
          onKeyDown={(event) => {
            if (['Enter', ' ', 'Escape'].includes(event.key)) {
              event.preventDefault();
              skipStartup();
            }
          }}
        >
          <div className="AiOS__bootTopline">
            <span>СИСТЕМЫ НАНОТРЕЙЗЕН</span>
            <span>НЕЙРОИНТЕРФЕЙС / ЛОКАЛЬНЫЙ СЕАНС</span>
          </div>
          <div className="AiOS__bootCenter">
            <div className="AiOS__bootEmblem" aria-hidden="true">
              <svg viewBox="0 0 160 160" fill="none">
                <path className="AiOS__bootOrbit" d="M80 8a72 72 0 1 1-72 72" />
                <path
                  className="AiOS__bootOrbitInner"
                  d="M80 22a58 58 0 1 0 58 58"
                />
                <path d="M28 42V28h14M118 28h14v14M132 118v14h-14M42 132H28v-14" />
                <path
                  className="AiOS__bootTrace"
                  d="M42 99V61l30 38V61M84 61h34M101 61v38"
                />
                <path d="M56 115h48M60 46h40" />
              </svg>
            </div>
            <div className="AiOS__bootWordmark">
              NT<span>/</span>OS
            </div>
            <div className="AiOS__bootEdition">СИСТЕМНЫЙ НЕЙРОИНТЕРФЕЙС</div>
            <div className="AiOS__bootApplication">{application}</div>
            <div className="AiOS__bootConsole" aria-hidden="true">
              {['БУФЕР ЭКРАНА', 'РАБОЧАЯ СРЕДА', 'ПРИЛОЖЕНИЕ'].map(
                (label, step) => (
                  <div
                    key={label}
                    className={phase === step ? 'AiOS__bootRow--active' : ''}
                  >
                    <span>
                      {String(step + 1).padStart(2, '0')} / {label}
                    </span>
                    <span>
                      {phase > step
                        ? 'ДОСТУПНО'
                        : phase === step
                          ? 'ЗАГРУЗКА'
                          : 'ОЖИДАНИЕ'}
                    </span>
                  </div>
                ),
              )}
            </div>
            <div className="AiOS__bootProgress" aria-hidden="true">
              {[0, 1, 2].map((step) => (
                <i
                  key={step}
                  className={phase >= step ? 'AiOS__bootSegment--ready' : ''}
                />
              ))}
            </div>
            <div className="AiOS__bootPhase" aria-live="polite">
              {loaded ? BOOT_STEPS[phase] : 'ПОДГОТОВКА ЛОКАЛЬНОГО ЭКРАНА'}
            </div>
          </div>
          <div className="AiOS__bootBottomline">
            <span>ЗАПУСК ЛОКАЛЬНОГО ЭКРАНА</span>
            <span>ПРОПУСТИТЬ: ДВОЙНОЙ КЛИК · ENTER / ESC</span>
          </div>
        </div>
      )}
    </div>
  );
}
