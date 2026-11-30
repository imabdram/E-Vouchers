import { useEffect, useId, useState } from 'react';
import { monthStartISO, todayISO } from '../format';
import Icon from './Icon';

const PRESETS = [
  { key: 'today', label: 'Today' },
  { key: 'week', label: 'This week' },
  { key: 'month', label: 'This month' },
  { key: 'custom', label: 'Custom' },
];

/**
 * Preset + custom date range control. Presets are resolved by the API in the
 * reporting time zone; custom ranges are sent as inclusive YYYY-MM-DD dates.
 */
export default function DateRange({
  value,
  onChange,
  label = 'Date range',
  className = '',
}) {
  const fromId = useId();
  const toId = useId();
  const [customOpen, setCustomOpen] = useState(value?.preset === 'custom');
  const [draft, setDraft] = useState({
    from: value?.from || monthStartISO(),
    to: value?.to || todayISO(),
  });

  useEffect(() => {
    if (value?.preset === 'custom' && value.from && value.to) {
      setDraft({ from: value.from, to: value.to });
      setCustomOpen(true);
    } else if (value?.preset !== 'custom') {
      setDraft({ from: monthStartISO(), to: todayISO() });
      setCustomOpen(false);
    }
  }, [value?.preset, value?.from, value?.to]);

  function choosePreset(preset) {
    if (preset === 'custom') {
      setCustomOpen(true);
      if (!draft.from || !draft.to) {
        setDraft({ from: monthStartISO(), to: todayISO() });
      }
      return;
    }
    setCustomOpen(false);
    if (value?.preset === preset && !customOpen) return;
    onChange({ preset, from: '', to: '' });
  }

  function applyCustom() {
    if (!draft.from || !draft.to || draft.from > draft.to) return;
    onChange({ preset: 'custom', from: draft.from, to: draft.to });
  }

  const invalid = !draft.from || !draft.to || draft.from > draft.to;
  const activeKey = customOpen ? 'custom' : value?.preset || 'today';

  return (
    <div className={`date-range ${className}`.trim()}>
      {label ? <span className="range-label">{label}</span> : null}
      <div className="date-range-row">
        <div className="segmented" role="group" aria-label={label || 'Date range'}>
          {PRESETS.map((preset) => (
            <button
              key={preset.key}
              type="button"
              className={`segment ${activeKey === preset.key ? 'is-active' : ''}`.trim()}
              onClick={() => choosePreset(preset.key)}
              aria-pressed={activeKey === preset.key}
            >
              {preset.label}
            </button>
          ))}
        </div>

        {customOpen ? (
          <div className="custom-range">
            <label className="range-date" htmlFor={fromId}>
              <span>From</span>
              <input
                id={fromId}
                className="input input-date"
                type="date"
                value={draft.from}
                max={draft.to || undefined}
                onChange={(event) =>
                  setDraft((current) => ({ ...current, from: event.target.value }))
                }
              />
            </label>
            <span className="range-dash" aria-hidden="true">–</span>
            <label className="range-date" htmlFor={toId}>
              <span>To</span>
              <input
                id={toId}
                className="input input-date"
                type="date"
                value={draft.to}
                min={draft.from || undefined}
                onChange={(event) =>
                  setDraft((current) => ({ ...current, to: event.target.value }))
                }
              />
            </label>
            <button
              type="button"
              className="btn btn-secondary btn-sm range-apply"
              onClick={applyCustom}
              disabled={invalid}
            >
              <Icon name="check" size={15} />
              Apply
            </button>
            {invalid ? (
              <span className="range-hint">Choose a valid start and end date.</span>
            ) : null}
          </div>
        ) : null}
      </div>
    </div>
  );
}
