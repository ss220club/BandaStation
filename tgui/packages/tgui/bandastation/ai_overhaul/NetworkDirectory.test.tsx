import { describe, it } from 'bun:test';
import assert from 'node:assert/strict';
import { act, fireEvent, render, within } from '@testing-library/react';
import { type DirectoryNode, NetworkDirectory } from './NetworkDirectory';

const nodes: DirectoryNode[] = [
  {
    ref: 'core',
    name: 'Ядро А',
    kind: 'Ядро',
    subnet: 'subnet',
    area: 'Отсек ИИ',
    status: 'На связи',
    attention: false,
    previewable: true,
  },
  {
    ref: 'server',
    name: 'Сервер Б',
    kind: 'Сервер',
    subnet: 'subnet',
    area: null,
    status: 'Нет ответа',
    attention: true,
    previewable: false,
  },
];
const subnets = [{ ref: 'subnet', name: 'Основной сегмент' }];

describe('Список узлов сети', () => {
  it('запрашивает схему после задержки и отбрасывает ответ другого узла', async () => {
    const requests: string[] = [];
    const onPreview = (ref: string) => requests.push(ref);
    const view = render(
      <NetworkDirectory
        nodes={nodes}
        subnets={subnets}
        onPreview={onPreview}
        onJump={() => {}}
      />,
    );
    const core = view.getByRole('button', { name: /Ядро А/ });
    fireEvent.pointerEnter(core);
    fireEvent.pointerLeave(core);
    await act(() => new Promise((resolve) => window.setTimeout(resolve, 370)));
    assert.deepEqual(requests, []);
    fireEvent.pointerEnter(core);
    await act(() => new Promise((resolve) => window.setTimeout(resolve, 370)));
    assert.deepEqual(requests, ['core']);
    fireEvent.click(core);
    assert.deepEqual(requests, ['core']);
    const preview = { network: 'net', revision: 1, image: 'cG5n' };
    view.rerender(
      <NetworkDirectory
        nodes={nodes}
        subnets={subnets}
        onPreview={onPreview}
        onJump={() => {}}
        preview={{ ...preview, node: 'server' }}
      />,
    );
    assert.equal(view.queryByRole('img'), null);
    view.rerender(
      <NetworkDirectory
        nodes={nodes}
        subnets={subnets}
        onPreview={onPreview}
        onJump={() => {}}
        preview={{ ...preview, node: 'core' }}
      />,
    );
    assert.ok(view.getByRole('img', { name: /Участок 3×3/ }));
  });

  it('показывает проблемные узлы и сохраняет выбор без запроса неизвестной схемы', () => {
    const requests: string[] = [];
    const view = render(
      <NetworkDirectory
        nodes={nodes}
        subnets={subnets}
        onPreview={(ref) => requests.push(ref)}
        onJump={() => {}}
      />,
    );
    assert.ok(view.getByText('Основной сегмент · 2'));
    const filter = view.getByRole('button', { name: /Требуют внимания/ });
    fireEvent.click(view.getByRole('button', { name: /Ядро А/ }));
    fireEvent.click(filter);
    assert.equal(view.queryByRole('button', { name: /Ядро А/ }), null);
    fireEvent.click(filter);
    assert.equal(
      view.getByRole('button', { name: /Ядро А/ }).getAttribute('aria-pressed'),
      'true',
    );
    assert.ok(view.getByRole('complementary', { name: 'Схема узла' }));
    assert.deepEqual(requests, ['core']);
    fireEvent.click(view.getByRole('button', { name: /Сервер Б/ }));
    const inspector = within(
      view.getByRole('complementary', { name: 'Схема узла' }),
    );
    assert.ok(inspector.getByText('Схема недоступна'));
    assert.deepEqual(requests, ['core']);
  });

  it('предлагает повторить ограниченный запрос и показывает полученную схему', () => {
    const requests: string[] = [];
    const props = {
      nodes,
      subnets,
      onPreview: (ref: string) => requests.push(ref),
      onJump: () => {},
    };
    const response = { node: 'core', network: 'net', revision: 1 };
    const view = render(
      <NetworkDirectory
        {...props}
        preview={{ ...response, rate_limited: 1 }}
      />,
    );
    fireEvent.click(view.getByRole('button', { name: /Ядро А/ }));
    assert.equal(view.queryByText('Схема недоступна'), null);
    fireEvent.click(
      view.getByRole('button', { name: 'Повторить запрос схемы' }),
    );
    assert.deepEqual(requests, ['core', 'core']);
    view.rerender(
      <NetworkDirectory {...props} preview={{ ...response, image: 'cG5n' }} />,
    );
    assert.ok(view.getByRole('img', { name: /Участок 3×3/ }));
  });

  it('открывает камеру только по схеме выбранного узла с доступным обзором', () => {
    const jumps: string[] = [];
    const props = {
      nodes,
      subnets,
      onPreview: () => {},
      onJump: (ref: string) => jumps.push(ref),
    };
    const preview = {
      node: 'core',
      network: 'net',
      revision: 1,
      image: 'cG5n',
    };
    const view = render(
      <NetworkDirectory {...props} preview={{ ...preview, camera_jump: 0 }} />,
    );
    assert.equal(view.queryByRole('complementary'), null);
    const row = view.getByRole('button', { name: /Ядро А/ });
    fireEvent.click(row);
    assert.ok(within(row.closest('li')!).getByText('Нет покрытия камер'));
    assert.equal(
      view.queryByRole('button', { name: /Перевести камеру/ }),
      null,
    );
    view.rerender(
      <NetworkDirectory {...props} preview={{ ...preview, camera_jump: 1 }} />,
    );
    fireEvent.click(
      view.getByRole('button', { name: 'Перевести камеру к узлу «Ядро А»' }),
    );
    assert.deepEqual(jumps, ['core']);
  });
});
