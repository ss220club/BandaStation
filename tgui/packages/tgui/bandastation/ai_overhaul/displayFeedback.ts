export type FeedbackLevel = 0 | 1 | 2 | 3;

export type DisplayTelemetry = {
  cpuReserved?: number;
  cpuScope?: 'projects' | 'network';
  memoryUsed?: number;
  memoryCapacity?: number;
  integrityPercent?: number;
  temperatures?: { value: number; limit: number }[];
};

export type DisplayFeedback = { level: FeedbackLevel; reason: string };

const finite = (value: number | undefined): value is number =>
  typeof value === 'number' && Number.isFinite(value);

export function displayFeedback(data: DisplayTelemetry = {}): DisplayFeedback {
  let result: DisplayFeedback = { level: 0, reason: 'ЛОКАЛЬНЫЙ ЭКРАН' };
  const observe = (level: FeedbackLevel, reason: string) => {
    if (level > 0 && level >= result.level) result = { level, reason };
  };
  if (finite(data.cpuReserved) && data.cpuReserved > 1.001) {
    observe(
      2,
      `${data.cpuScope === 'projects' ? 'ПРОЕКТЫ:' : 'СЕТЬ:'} ПРЕВЫШЕН БЮДЖЕТ CPU`,
    );
  }
  if (
    finite(data.memoryUsed) &&
    finite(data.memoryCapacity) &&
    data.memoryCapacity >= 0 &&
    data.memoryUsed > data.memoryCapacity + 0.001
  ) {
    observe(2, 'ПРЕВЫШЕН БЮДЖЕТ RAM');
  }
  for (const { value, limit } of data.temperatures || []) {
    if (!finite(value) || !finite(limit) || value <= 0 || limit <= 0) continue;
    const margin = limit - value;
    observe(
      margin <= 0 ? 3 : margin <= 3 ? 2 : margin <= 10 ? 1 : 0,
      'ТЕМПЕРАТУРА ЯДРА',
    );
  }
  if (finite(data.integrityPercent)) {
    observe(
      data.integrityPercent <= 35
        ? 3
        : data.integrityPercent < 70
          ? 2
          : data.integrityPercent < 90
            ? 1
            : 0,
      'ЦЕЛОСТНОСТЬ ЯДРА',
    );
  }
  return result;
}
