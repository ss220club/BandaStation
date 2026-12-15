import { type ReactNode, useEffect } from 'react';
import { Box, Button, Dropdown, Input, Section } from 'tgui-core/components';
import { formatMoney } from 'tgui-core/format';
import { useBackend } from '../../backend';
import type { CrewMember, Entry } from './data';

export function LoadDetails(props: {
  page: 'orders' | 'tasks';
  reference: string;
  close: () => void;
}) {
  const { page, reference, close } = props;
  const { act } = useBackend();
  useEffect(() => {
    act('set_view', { page, reference });
  }, [act, page, reference]);

  return (
    <Section
      title={page === 'orders' ? 'Загрузка заявки…' : 'Загрузка поручения…'}
      buttons={
        <Button icon="arrow-left" onClick={close}>
          Назад
        </Button>
      }
    />
  );
}

export const crewOption = ({ id, name, rank }: CrewMember): Entry => ({
  id,
  name: rank ? `${name} · ${rank}` : name,
});

export function EntrySelect(props: {
  options: Entry[];
  value: string;
  onChange: (value: string) => void;
  placeholder: string;
  search?: boolean;
}) {
  const { options, value, onChange, placeholder, search } = props;
  const selected = options.find((entry) => entry.id === value);
  if (!search || options.length <= 8) {
    return (
      <select
        className="CommandTablet__select"
        aria-label={placeholder}
        disabled={!options.length}
        value={selected?.id ?? ''}
        onChange={(event) => onChange(event.currentTarget.value)}
      >
        {!options.some((entry) => entry.id === '') && (
          <option value="" disabled>
            {placeholder}
          </option>
        )}
        {options.map((entry) => (
          <option key={entry.id} value={entry.id}>
            {entry.name}
          </option>
        ))}
      </select>
    );
  }
  return (
    <Dropdown
      displayText={selected?.name}
      fluid
      options={options.map((entry) => ({
        value: entry.id,
        displayText: entry.name,
      }))}
      selected={value || null}
      onSelected={onChange}
      placeholder={placeholder}
      searchInput
      width="100%"
    />
  );
}

// tgui-core renders Button as a focusable div, including the confirmation step.
export function buttonState(disabled = false) {
  return { role: 'button', disabled, 'aria-disabled': disabled };
}

// The parent keeps the collapsed sections while a detail card replaces the list.
export function StatusGroups<T>(props: {
  groups: { title: string; items: T[] }[];
  collapsed: Record<string, boolean>;
  onChange: (collapsed: Record<string, boolean>) => void;
  children: (item: T) => ReactNode;
}) {
  const { groups, collapsed, onChange, children } = props;
  return groups.map(({ title, items }) => (
    <Box key={title} mb={1}>
      {title && (
        <Button
          {...buttonState()}
          fluid
          aria-expanded={!collapsed[title]}
          icon={collapsed[title] ? 'chevron-right' : 'chevron-down'}
          onClick={() => onChange({ ...collapsed, [title]: !collapsed[title] })}
        >
          <b>{title}</b> · {items.length}
        </Button>
      )}
      {!collapsed[title] && items.map(children)}
    </Box>
  ));
}

export function ReasonField(props: {
  label: string;
  placeholder: string;
  value: string;
  onChange: (value: string) => void;
  maxLength: number;
  children: ReactNode;
}) {
  const { label, placeholder, value, onChange, maxLength, children } = props;

  return (
    <Box className="CommandTablet__reason">
      <Input
        aria-label={label}
        aria-required="true"
        placeholder={placeholder}
        maxLength={maxLength}
        value={value}
        onChange={onChange}
      />
      {children}
    </Box>
  );
}

export function Credits(props: { value: number; signed?: boolean }) {
  const { value, signed } = props;
  return (
    <Box as="span" nowrap style={{ fontVariantNumeric: 'tabular-nums' }}>
      {signed && value > 0 ? '+' : ''}
      {formatMoney(value)} кр.
    </Box>
  );
}

export function PriceRange({ min, max }: { min: number; max: number }) {
  if (min === max) return <Credits value={min} />;
  return (
    <Box as="span" style={{ fontVariantNumeric: 'tabular-nums' }}>
      {formatMoney(min)}–<wbr />
      <Credits value={max} />
    </Box>
  );
}

export function Status(props: {
  value: string;
  states: Record<string, [string, string?]>;
}) {
  const { value, states } = props;
  const [label, color] = states[value] ?? [value, 'label'];
  return (
    <Box as="span" className="CommandTablet__status" color={color}>
      {label}
    </Box>
  );
}
