type Destination = { id: string; label: string; count?: number };

export function NeuralNavigation({
  items,
  selected,
  onSelect,
  label = 'Разделы приложения',
}: {
  items: Destination[];
  selected: string;
  onSelect: (id: string) => void;
  label?: string;
}) {
  return (
    <nav className="AiOS__firmwareNav" aria-label={label}>
      {items.map((item) => (
        <button
          type="button"
          key={item.id}
          className={`Button Button--color--transparent${selected === item.id ? ' Button--selected' : ''}`}
          aria-current={selected === item.id ? 'page' : undefined}
          onClick={() => onSelect(item.id)}
        >
          <span className="Button__content">
            <span className="AiOS__navLabel">{item.label}</span>
            {item.count !== undefined && (
              <span className="AiOS__navCaption">{item.count}</span>
            )}
          </span>
        </button>
      ))}
    </nav>
  );
}
