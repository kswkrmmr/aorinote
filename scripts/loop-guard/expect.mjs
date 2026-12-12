// テスト用の小さな expect。Node 標準のテストランナー（node --test）で、追加インストールなしに動かすため。
// 仕組みのテストで使っている照合だけを用意している。
import assert from "node:assert/strict";

export function expect(actual) {
  return {
    toBe: (expected) => assert.strictEqual(actual, expected),
    toBeNull: () => assert.strictEqual(actual, null),
    toEqual: (expected) => assert.deepStrictEqual(actual, expected),
    toMatch: (pattern) => assert.match(actual, pattern),
    not: {
      toBe: (expected) => assert.notStrictEqual(actual, expected),
      toBeNull: () => assert.notStrictEqual(actual, null),
      toEqual: (expected) => assert.notDeepStrictEqual(actual, expected),
      toMatch: (pattern) => assert.doesNotMatch(actual, pattern),
    },
  };
}
