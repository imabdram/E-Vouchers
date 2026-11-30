import test from 'node:test';
import assert from 'node:assert/strict';
import { addDays, isDateOnly, resolveRange } from '../lib/dates.js';
import { generatePassword, passwordProblem } from '../lib/passwords.js';

test('date helpers reject impossible shapes and normalise ranges', () => {
  assert.equal(isDateOnly('2026-11-29'), true);
  assert.equal(isDateOnly('29-11-2026'), false);
  assert.equal(addDays('2026-11-30', 1), '2026-12-01');
  const range = resolveRange({ from: '2026-11-01', to: '2026-11-29' }, 'Africa/Nairobi');
  assert.equal(range.from, '2026-11-01');
  assert.equal(range.to, '2026-11-29');
  assert.equal(range.nextDay, '2026-11-30');
  assert.equal(range.startUtc.toISOString(), '2026-10-31T21:00:00.000Z');
  assert.equal(range.endUtc.toISOString(), '2026-11-29T21:00:00.000Z');
});

test('generated passwords meet the policy', () => {
  for (let i = 0; i < 25; i++) {
    const value = generatePassword();
    assert.equal(passwordProblem(value), null, value);
    assert.ok(value.length >= 12);
  }
});

test('weak passwords are rejected', () => {
  assert.match(passwordProblem('short1'), /at least 8/);
  assert.match(passwordProblem('onlyletters'), /letter and one number/);
  assert.match(passwordProblem('12345678'), /letter and one number/);
});
