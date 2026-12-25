import {
  type PropsWithChildren,
  type ReactNode,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from 'react';

type CatalogItem = {
  name: string;
  label?: string;
  summary?: string | null;
  status?: string;
  tone: 'active' | 'ready' | 'locked';
  memory: number;
  memoryAfterResearch?: boolean;
  cpu: number;
  progress?: number;
};

export function NeuralCatalog({
  children,
  tools,
  items,
  selected,
  onSelect,
  filterKey,
  title = 'КАТАЛОГ ПРОЕКТОВ',
}: PropsWithChildren<{
  items: CatalogItem[];
  selected?: string;
  onSelect: (name: string) => void;
  filterKey: string;
  title?: string;
  tools?: ReactNode;
}>) {
  const [pageSize, setPageSize] = useState(6);
  const [position, setPosition] = useState({ key: '', index: 0 });
  const [activeOnly, setActiveOnly] = useState(false);
  const [opened, setOpened] = useState({ key: '', name: '' });
  const viewKey = `${filterKey}:${activeOnly}`;
  useEffect(() => {
    setPosition({ key: viewKey, index: 0 });
  }, [viewKey]);
  const visible = activeOnly
    ? items.filter((item) => item.tone === 'active')
    : items;
  const pages = Math.max(1, Math.ceil(visible.length / pageSize));
  const page = Math.min(
    position.key === viewKey ? Math.floor(position.index / pageSize) : 0,
    pages - 1,
  );
  const focusedName =
    opened.key === viewKey &&
    opened.name === selected &&
    visible.some((item) => item.name === opened.name)
      ? opened.name
      : '';
  const catalog = useRef<HTMLDivElement>(null);
  const header = useRef<HTMLDivElement>(null);
  const grid = useRef<HTMLDivElement>(null);
  const detail = useRef<HTMLDivElement>(null);
  const returnTo = useRef('');
  useLayoutEffect(() => {
    const workspace = catalog.current?.closest<HTMLElement>('.AiOS__workspace');
    const cards = grid.current;
    if (!workspace || !cards) {
      return;
    }

    const measure = () => {
      const styles = getComputedStyle(cards);
      const columns = Number(styles.getPropertyValue('--catalog-columns'));
      const rowHeight = Number.parseFloat(styles.gridAutoRows);
      const gap = Number.parseFloat(styles.rowGap);
      if (!columns || !rowHeight || !Number.isFinite(gap)) {
        return;
      }

      // Положение сетки считаем от начала области, даже если окно прокручено.
      const top =
        cards.getBoundingClientRect().top -
        workspace.getBoundingClientRect().top +
        workspace.scrollTop;
      const bottomPadding =
        Number.parseFloat(getComputedStyle(workspace).paddingBottom) || 0;
      const rows = Math.floor(
        (workspace.clientHeight - top - bottomPadding + gap) /
          (rowHeight + gap),
      );
      setPageSize(Math.max(1, rows) * columns);
    };

    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(workspace);
    observer.observe(cards);
    if (header.current) {
      observer.observe(header.current);
    }
    if (workspace.firstElementChild) {
      observer.observe(workspace.firstElementChild);
    }
    return () => observer.disconnect();
  }, [focusedName]);

  useEffect(() => {
    if (focusedName) {
      detail.current?.focus({ preventScroll: true });
      catalog.current?.closest('.AiOS__workspace')?.scrollTo(0, 0);
    } else if (returnTo.current) {
      const button = Array.from(
        catalog.current?.querySelectorAll<HTMLButtonElement>(
          'button[data-project]',
        ) || [],
      ).find((node) => node.dataset.project === returnTo.current);
      button?.focus();
      returnTo.current = '';
    }
  }, [focusedName]);
  const activeCount = items.filter((item) => item.tone === 'active').length;
  return (
    <div className="AiOS__catalogBrowser" ref={catalog}>
      <div ref={header}>
        {!focusedName && tools}
        <div className="AiOS__catalogToolbar">
          {focusedName ? (
            <button
              type="button"
              className="Button Button--color--transparent"
              onClick={() => {
                returnTo.current = focusedName;
                setOpened({ key: '', name: '' });
              }}
            >
              К каталогу
            </button>
          ) : (
            <div className="AiOS__catalogModes" aria-label="Режим каталога">
              <button
                type="button"
                className={`Button Button--color--transparent${!activeOnly ? ' Button--selected' : ''}`}
                aria-pressed={!activeOnly}
                onClick={() => setActiveOnly(false)}
              >
                Все проекты · {items.length}
              </button>
              <button
                type="button"
                className={`Button Button--color--transparent${activeOnly ? ' Button--selected' : ''}`}
                aria-pressed={activeOnly}
                onClick={() => setActiveOnly(true)}
              >
                В работе · {activeCount}
              </button>
            </div>
          )}
          {focusedName || pages === 1 ? (
            <span className="AiOS__catalogCaption">
              {focusedName ? 'ДОСЬЕ ПРОЕКТА' : title}
            </span>
          ) : (
            <nav className="AiOS__catalogPager" aria-label="Страницы каталога">
              <button
                type="button"
                className="Button Button--color--transparent"
                disabled={page === 0}
                onClick={() =>
                  setPosition({ key: viewKey, index: (page - 1) * pageSize })
                }
              >
                Назад
              </button>
              <span className="AiOS__catalogCaption" aria-live="polite">
                {page + 1} / {pages}
              </span>
              <button
                type="button"
                className="Button Button--color--transparent"
                disabled={page + 1 === pages}
                onClick={() =>
                  setPosition({ key: viewKey, index: (page + 1) * pageSize })
                }
              >
                Далее
              </button>
            </nav>
          )}
        </div>
      </div>
      {focusedName ? (
        <div
          className="AiOS__projectDetail"
          role="region"
          ref={detail}
          tabIndex={-1}
          aria-label="Досье выбранного проекта"
        >
          {children}
        </div>
      ) : (
        <>
          <div
            className="AiOS__projectGrid"
            aria-label="Каталог проектов"
            ref={grid}
          >
            {visible
              .slice(page * pageSize, (page + 1) * pageSize)
              .map((item, index) => (
                <button
                  type="button"
                  key={item.name}
                  data-project={item.name}
                  className={`AiOS__projectCard AiOS__projectCard--${item.tone}`}
                  onClick={() => {
                    onSelect(item.name);
                    setPosition({
                      key: viewKey,
                      index: page * pageSize + index,
                    });
                    setOpened({ key: viewKey, name: item.name });
                  }}
                >
                  <span className="AiOS__projectName">
                    {item.label || item.name}
                  </span>
                  {!!item.summary && (
                    <span className="AiOS__projectPreview">{item.summary}</span>
                  )}
                  {(item.status ||
                    !!item.progress ||
                    item.cpu > 0 ||
                    item.memory > 0) && (
                    <span className="AiOS__projectCardFoot">
                      {item.status && (
                        <span className="AiOS__projectCardStatus">
                          {item.status}
                        </span>
                      )}
                      {!!item.progress && (
                        <span>{Math.round(item.progress * 100)}%</span>
                      )}
                      {item.memory > 0 && (
                        <span className="AiOS__projectMemory">
                          {item.memory} ТБ RAM
                          {item.memoryAfterResearch ? ' для запуска' : ''}
                        </span>
                      )}
                      {item.cpu > 0 && (
                        <span>{(item.cpu * 100).toFixed(0)}% CPU</span>
                      )}
                    </span>
                  )}
                </button>
              ))}
          </div>
          {!visible.length && (
            <div className="AiOS__catalogEmpty">
              {activeOnly
                ? 'В этой категории нет проектов в работе.'
                : 'Нет проектов. Измените категорию или поисковый запрос.'}
            </div>
          )}
        </>
      )}
    </div>
  );
}
