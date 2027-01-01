import { Box, Button, Collapsible, Section } from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';

type Props = {
  network: string | null;
  humanOnly: BooleanLike;
  revision: number;
  canChange: BooleanLike;
  onChange: (humanOnly: number, expected: number) => void;
};

export function ResourcePolicy(props: Props) {
  const humanOnly = !!props.humanOnly;
  return (
    <Section
      title="Доступ к управлению ресурсами"
      buttons={
        <Button.Confirm
          key={`${props.network}:${props.revision}:${humanOnly}`}
          selected={humanOnly}
          disabled={!props.network || !props.canChange}
          confirmContent={
            humanOnly
              ? 'Разрешить управление синтетикам?'
              : 'Ограничить управление людьми?'
          }
          onClick={() => props.onChange(humanOnly ? 0 : 1, humanOnly ? 1 : 0)}
        >
          {humanOnly ? 'Разрешить синтетикам' : 'Ограничить доступ'}
        </Button.Confirm>
      }
    >
      <Box bold mb={0.5}>
        {humanOnly ? 'Только операторы-люди' : 'Синтетики имеют доступ'}
      </Box>
      <Box color="label">
        Правило действует на ресурсы, подсети и фоновые задачи всей сети.
      </Box>
      <Collapsible title="Как действует ограничение" mt={1}>
        <Box color="label">
          Правило меняет оператор-человек с доступом РД или телекоммуникаций.
          Камеры, двери, законы и программы ИИ продолжают работать. Разделённые
          сегменты сохраняют ограничение. При объединении оно действует, если
          включено хотя бы в одной сети.
        </Box>
      </Collapsible>
    </Section>
  );
}
