import React, { useRef, useState } from 'react';
import { Minus, Plus } from 'lucide-react';

export function QuantityControl({
  quantity,
  stock,
  subject,
  onUpdate,
  className = '',
  iconSize = 17,
  busy = false,
  live = false,
  allowRemoval = false,
}) {
  const [draft, setDraft] = useState(null);
  const input = useRef(null);
  const limit = Math.max(0, Number(stock) || 0);

  const bounded = (value) => Math.min(limit, Math.max(1, Number(value)));
  const editedQuantity = draft ? bounded(draft) : quantity;

  function change(event) {
    const value = event.target.value;
    if (!/^\d*$/.test(value)) return;
    setDraft(value);
    if (live && value !== '') onUpdate(bounded(value));
  }

  function commit() {
    setDraft(null);
    if (!busy && limit > 0 && editedQuantity !== quantity) onUpdate(editedQuantity);
  }

  function step(delta) {
    const minimum = allowRemoval ? 0 : 1;
    const next = Math.min(limit, Math.max(minimum, editedQuantity + delta));
    setDraft(null);
    if (next !== quantity) onUpdate(next);
  }

  function keepInputFocus(event) {
    if (document.activeElement === input.current) event.preventDefault();
  }

  return (
    <div className={`quantity ${className}`.trim()}>
      <button
        type="button"
        aria-label={`Giảm số lượng ${subject}`}
        disabled={
          busy || (allowRemoval ? limit === 0 && quantity > 1 : editedQuantity <= 1 || limit === 0)
        }
        onMouseDown={keepInputFocus}
        onClick={() => step(-1)}
      >
        <Minus size={iconSize} />
      </button>
      <input
        ref={input}
        className="quantity-input"
        aria-label={`Số lượng ${subject}`}
        type="text"
        inputMode="numeric"
        autoComplete="off"
        value={draft ?? quantity}
        disabled={busy || limit === 0}
        onFocus={(event) => event.currentTarget.select()}
        onChange={change}
        onBlur={commit}
        onKeyDown={(event) => {
          if (event.key !== 'Enter') return;
          event.preventDefault();
          event.currentTarget.blur();
        }}
      />
      <button
        type="button"
        aria-label={`Tăng số lượng ${subject}`}
        disabled={busy || editedQuantity >= limit}
        onMouseDown={keepInputFocus}
        onClick={() => step(1)}
      >
        <Plus size={iconSize} />
      </button>
    </div>
  );
}
