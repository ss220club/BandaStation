import type { ReactNode } from 'react';

type Props = {
  code: string;
  title: string;
  status?: ReactNode;
};

export function ShipConsoleHeader({ code, title, status }: Props) {
  return (
    <header className="ShipConsole__header">
      <div>
        <span>{code}</span>
        <strong>{title}</strong>
      </div>
      {status != null && <div className="ShipConsole__status">{status}</div>}
    </header>
  );
}
