import { describe, it } from 'bun:test';
import assert from 'node:assert/strict';
import { act, fireEvent, render, screen } from '@testing-library/react';
import { type ComponentProps, useState } from 'react';
import { NeuralCatalog } from './NeuralCatalog';

type Items = ComponentProps<typeof NeuralCatalog>['items'];

const projects: Items = Array.from({ length: 9 }, (_, index) => ({
  name: `Canonical project ${index + 1}`,
  label: `Проект ${index + 1}`,
  summary: `Краткий эффект ${index + 1}`,
  status: index === 4 ? 'Выполняется' : undefined,
  tone: index === 4 ? 'active' : 'ready',
  memory: index === 0 ? 0 : 1,
  cpu: index === 4 ? 0.5 : 0,
  progress: index === 0 ? 0 : undefined,
}));

function Catalog({
  items = projects,
  filterKey = 'all',
  onSelect,
}: {
  items?: Items;
  filterKey?: string;
  onSelect?: (name: string) => void;
}) {
  const [selected, setSelected] = useState('');
  return (
    <NeuralCatalog
      items={items}
      selected={selected}
      filterKey={filterKey}
      onSelect={(name) => {
        setSelected(name);
        onSelect?.(name);
      }}
      tools={<div>Поиск проектов</div>}
    >
      <div>Досье: {selected}</div>
      <p>Полное описание проекта и его условия.</p>
    </NeuralCatalog>
  );
}

describe('Каталог исследований ИИ', () => {
  it('показывает короткий эффект в карточке, а полное описание в досье', () => {
    render(<Catalog />);
    const card = screen.getByRole('button', { name: /Проект 1/ });
    assert.match(card.textContent || '', /Краткий эффект 1/);
    assert.doesNotMatch(card.textContent || '', /0%|0 ТБ/);
    assert.equal(
      screen.queryByText('Полное описание проекта и его условия.'),
      null,
    );
    fireEvent.click(card);
    assert.ok(screen.getByText('Полное описание проекта и его условия.'));
    assert.equal(screen.queryByText('Краткий эффект 1'), null);
  });

  it('пересчитывает полные ряды при изменении высоты и ширины', () => {
    const OriginalObserver = globalThis.ResizeObserver;
    let notifyResize = () => {};
    globalThis.ResizeObserver = class implements ResizeObserver {
      constructor(callback: ResizeObserverCallback) {
        notifyResize = () => callback([], this);
      }
      observe() {}
      unobserve() {}
      disconnect() {}
    };
    const view = render(
      <div className="AiOS__workspace" data-testid="workspace">
        <Catalog />
      </div>,
    );
    try {
      const workspace = screen.getByTestId('workspace');
      const grid = screen.getByLabelText('Каталог проектов');
      const cards = () => grid.querySelectorAll('[data-project]').length;
      let height = 316;
      Object.defineProperty(workspace, 'clientHeight', { get: () => height });
      workspace.style.paddingBottom = '10px';
      grid.getBoundingClientRect = () => new DOMRect(0, 15, 0, 0);
      grid.style.gridAutoRows = '90px';
      grid.style.rowGap = '8px';
      grid.style.setProperty('--catalog-columns', '2');
      act(notifyResize);

      assert.equal(cards(), 6);
      assert.ok(screen.getByText('1 / 2'));
      assert.equal(screen.queryByText('Проект 7'), null);
      fireEvent.click(screen.getByRole('button', { name: 'Далее' }));
      assert.equal(cards(), 3);
      assert.ok(screen.getByText('2 / 2'));
      assert.ok(screen.getByText('Проект 7'));

      height = 225;
      act(notifyResize);
      assert.equal(cards(), 4);
      assert.ok(screen.getByText('2 / 3'));
      assert.ok(screen.getByText('Проект 7'));

      grid.style.setProperty('--catalog-columns', '1');
      act(notifyResize);
      assert.equal(cards(), 2);
      assert.ok(screen.getByText('4 / 5'));
      assert.ok(screen.getByText('Проект 7'));
    } finally {
      view.unmount();
      globalThis.ResizeObserver = OriginalObserver;
    }
  });

  it('передаёт ключ проекта и возвращает фокус в его карточку после досье', () => {
    const selected: string[] = [];
    const { container } = render(
      <div className="AiOS__workspace" data-testid="workspace">
        <Catalog onSelect={(name) => selected.push(name)} />
      </div>,
    );
    const workspace = screen.getByTestId('workspace');
    fireEvent.click(screen.getByRole('button', { name: 'Далее' }));
    workspace.scrollTop = 500;
    fireEvent.click(screen.getByRole('button', { name: /Проект 8/ }));
    assert.equal(workspace.scrollTop, 0);
    assert.deepEqual(selected, ['Canonical project 8']);
    assert.equal(container.querySelectorAll('[data-project]').length, 0);
    assert.equal(screen.queryByText('Поиск проектов'), null);
    assert.equal(
      document.activeElement?.getAttribute('aria-label'),
      'Досье выбранного проекта',
    );
    assert.ok(screen.queryByText('Досье: Canonical project 8'));
    fireEvent.click(screen.getByRole('button', { name: 'К каталогу' }));
    assert.ok(screen.getByText('2 / 2'));
    assert.equal(container.querySelectorAll('[data-project]').length, 3);
    assert.equal(
      (document.activeElement as HTMLElement).dataset.project,
      'Canonical project 8',
    );
    assert.ok(screen.queryByText('Поиск проектов'));
  });

  it('закрывает досье и показывает подходящие проекты при смене фильтра', () => {
    const { rerender } = render(<Catalog />);
    fireEvent.click(screen.getByRole('button', { name: /Проект 1/ }));
    assert.ok(screen.queryByText('Досье: Canonical project 1'));
    rerender(<Catalog filterKey="category" items={projects.slice(4)} />);
    assert.equal(screen.queryByText('Досье: Canonical project 1'), null);
    assert.equal(screen.queryByText('Проект 1'), null);
    assert.ok(screen.queryByText('Проект 5'));
  });

  it('обновляет режим «В работе» при завершении выбранного проекта', () => {
    const { container, rerender } = render(<Catalog />);
    fireEvent.click(screen.getByRole('button', { name: /В работе/ }));
    assert.equal(container.querySelectorAll('[data-project]').length, 1);
    assert.ok(screen.queryByText('Проект 5'));
    fireEvent.click(screen.getByRole('button', { name: /Проект 5/ }));
    rerender(
      <Catalog
        items={projects.filter((item) => item.name !== projects[4].name)}
      />,
    );
    assert.equal(screen.queryByText('Досье: Canonical project 5'), null);
    assert.ok(screen.queryByText('В этой категории нет проектов в работе.'));
    fireEvent.click(screen.getByRole('button', { name: /Все проекты/ }));
    assert.equal(container.querySelectorAll('[data-project]').length, 6);
    assert.ok(screen.getByText('1 / 2'));
  });

  it('обрабатывает сокращение числа результатов и пустой каталог', () => {
    const { container, rerender } = render(<Catalog />);
    fireEvent.click(screen.getByRole('button', { name: 'Далее' }));
    assert.ok(screen.getByText('2 / 2'));
    rerender(<Catalog items={projects.slice(0, 2)} />);
    assert.equal(container.querySelectorAll('[data-project]').length, 2);
    assert.ok(screen.queryByText('Проект 1'));
    rerender(<Catalog items={[]} />);
    assert.equal(container.querySelectorAll('[data-project]').length, 0);
    assert.ok(
      screen.queryByText(
        'Нет проектов. Измените категорию или поисковый запрос.',
      ),
    );
  });

  it('показывает названия и описания как текст', () => {
    const { container } = render(
      <Catalog
        items={[
          {
            ...projects[0],
            label: '<b>Наблюдение</b>',
            summary: '<img src="missing" onerror="alert(1)">',
          },
        ]}
      />,
    );
    assert.ok(screen.queryByText('<b>Наблюдение</b>'));
    assert.ok(screen.queryByText('<img src="missing" onerror="alert(1)">'));
    assert.equal(container.querySelector('b, img, script'), null);
  });
});
