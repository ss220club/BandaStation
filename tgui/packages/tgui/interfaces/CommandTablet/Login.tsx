import { useEffect, useRef, useState } from 'react';
import { Icon } from 'tgui-core/components';
import { useBackend } from '../../backend';
import type { CommandData } from './data';

const screens = {
  tablet: {
    icon: 'id-card',
    title: 'Командный доступ',
    hint: 'Наденьте личную ID-карту или возьмите её в руку. Подойдёт и карта в вашем КПК.',
  },
  pda: {
    icon: 'id-card',
    title: 'Служебный вход',
    hint: 'Вставьте личную ID-карту в КПК, наденьте её или возьмите в руку.',
  },
  acting: {
    icon: 'key',
    title: 'Вход ИО капитана',
    hint: 'Предъявите личную ID-карту и введите одноразовый код.',
  },
  frozen: {
    icon: 'lock',
    title: 'Планшет заблокирован',
    hint: 'Обратитесь к капитану. Он может снять блокировку с другого командного планшета.',
  },
};

export function Login() {
  const { act, data } = useBackend<CommandData>();
  const [acting, setActing] = useState(false);
  const [code, setCode] = useState('');
  const [showNotice, setShowNotice] = useState(true);
  const inputRef = useRef<HTMLInputElement>(null);
  const modeButton = useRef<HTMLButtonElement>(null);
  const frozen = !!data.frozen;
  const showModeButton = !data.pda && !!data.canUseActingCode;
  const badCharacter = /[^a-f\d]/i.test(code);
  const validCode = code.length === 12 && !badCharacter;
  const screen = frozen
    ? screens.frozen
    : acting
      ? screens.acting
      : data.pda
        ? screens.pda
        : screens.tablet;

  useEffect(() => {
    if (acting) inputRef.current?.focus();
  }, [acting]);

  function switchMode() {
    if (acting) modeButton.current?.focus();
    setCode('');
    setShowNotice(false);
    setActing(!acting);
  }

  return (
    <form
      className={`CommandTabletLogin${frozen ? ' CommandTabletLogin--frozen' : ''}`}
      aria-labelledby="tablet-login-title"
      onSubmit={(event) => {
        event.preventDefault();
        if (frozen) return;
        if (!acting) {
          setShowNotice(true);
          act('sign_in');
        } else if (showModeButton && validCode) {
          setShowNotice(true);
          act('sign_in', { actingCode: code });
          setCode('');
          inputRef.current?.focus();
        }
      }}
    >
      <div className="CommandTabletLogin__stage">
        <div className="CommandTabletLogin__mark" aria-hidden="true">
          <Icon name={screen.icon} />
        </div>
        <h1 id="tablet-login-title">{screen.title}</h1>
        <p className="CommandTabletLogin__hint">{screen.hint}</p>
        {acting && (
          <div className="CommandTabletLogin__field">
            <label htmlFor="acting-captain-code">
              Код из сейфа с запасной ID
            </label>
            <input
              ref={inputRef}
              id="acting-captain-code"
              type="password"
              autoComplete="off"
              spellCheck={false}
              maxLength={12}
              aria-describedby="tablet-code-format"
              aria-invalid={badCharacter}
              value={code}
              onChange={(event) => setCode(event.currentTarget.value)}
              onKeyDown={(event) => {
                if (event.key === 'Escape') {
                  event.preventDefault();
                  event.stopPropagation();
                  switchMode();
                }
              }}
            />
            <small id="tablet-code-format" aria-live="polite">
              {badCharacter
                ? 'Используйте только цифры 0–9 и латинские буквы A–F.'
                : '12 символов · цифры 0–9 и буквы A–F'}
            </small>
          </div>
        )}
      </div>
      <div className="CommandTabletLogin__controls">
        {!frozen && showNotice && !!data.notice && (
          <div className="CommandTabletLogin__notice" role="alert">
            <Icon name="circle-exclamation" />
            {data.notice}
          </div>
        )}
        <div className="CommandTabletLogin__bar">
          {!!data.deviceId && (
            <span className="CommandTabletLogin__serial">
              Планшет №{data.deviceId}
            </span>
          )}
          {!frozen && (
            <div className="CommandTabletLogin__actions">
              {showModeButton && (
                <button
                  type="button"
                  ref={modeButton}
                  className="CommandTabletLogin__secondary"
                  onClick={switchMode}
                >
                  <Icon name={acting ? 'arrow-left' : 'key'} />
                  {acting ? 'К входу по ID' : 'Войти как ИО капитана'}
                </button>
              )}
              <button
                type="submit"
                className="CommandTabletLogin__primary"
                disabled={acting && !validCode}
              >
                <Icon name={acting ? 'check' : 'right-to-bracket'} />
                {acting ? 'Активировать код' : 'Войти по ID-карте'}
              </button>
            </div>
          )}
        </div>
      </div>
    </form>
  );
}
