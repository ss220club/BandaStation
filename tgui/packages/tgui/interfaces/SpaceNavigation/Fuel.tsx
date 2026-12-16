import { Icon } from 'tgui-core/components';

import { type FuelGauge, fuelLow, fuelShare } from './types';

/** A centred scale for signed telemetry, independent of the pilot's input. */
export function AxisBar({ fraction }: { fraction: number }) {
  const width = Math.min(1, Math.abs(fraction)) * 50;
  return (
    <div className="SpaceNavigation__axis-bar" aria-hidden="true">
      <span
        style={{
          left: `${fraction < 0 ? 50 - width : 50}%`,
          width: `${width}%`,
        }}
      />
    </div>
  );
}

export function ThrustMeter({
  label,
  value,
  rating,
}: {
  label: string;
  value: number;
  rating: number;
}) {
  const readout = `${value < 0 ? '−' : value > 0 ? '+' : ''}${Math.abs(value)}%`;
  return (
    <div
      className="SpaceNavigation__thrust-meter"
      data-negative={value < 0}
      role="meter"
      aria-label={label}
      aria-valuemin={-rating}
      aria-valuemax={rating}
      aria-valuenow={Math.min(rating, Math.max(-rating, value))}
      aria-valuetext={readout}
      title={`${label} · ${readout} · шкала ±${rating}%`}
    >
      <span>{label}</span>
      <strong>{readout}</strong>
      <AxisBar fraction={value / rating} />
    </div>
  );
}

export function FuelGauges({ gauges }: { gauges: FuelGauge[] }) {
  return (
    <div className="SpaceNavigation__fuel">
      {gauges.map((gauge) => {
        const level = Math.round(fuelShare(gauge) * 100);
        const description = `${gauge.name} · ${level}%, ${gauge.amount} ${gauge.unit || 'моль'}`;
        return (
          <div
            key={gauge.name}
            role="meter"
            aria-label={
              gauges.length === 1
                ? 'Запас топлива'
                : `Запас топлива · ${gauge.name}`
            }
            aria-valuemin={0}
            aria-valuemax={100}
            aria-valuenow={level}
            aria-valuetext={description}
            title={description}
            data-low={fuelLow(gauge)}
          >
            <Icon name="gas-pump" />
            <span>{gauge.name}</span>
            <strong>{level}%</strong>
            <div className="SpaceNavigation__fuel-bar" aria-hidden="true">
              <span style={{ width: `${level}%` }} />
            </div>
          </div>
        );
      })}
    </div>
  );
}
