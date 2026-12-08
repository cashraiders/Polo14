import assert from "node:assert/strict";
import { test } from "node:test";
import { mapPowerRows } from "../src/rtl-power.mjs";

test("reads adjacent rtl_power slices without using each duplicated final value", () => {
  const rows = [
    "2026-11-27, 12:00:00, 100, 160, 20, 100, -95, -75, -89, -89",
    "2026-11-27, 12:00:00, 160, 220, 20, 100, -inf, -55, -84, -84"
  ].join("\n");
  assert.deepEqual(mapPowerRows(rows, { low: 100, high: 200 }), [-95, -75, -89, -180, -55, -84]);
});

test("rejects absent and incomplete SDR sweeps", () => {
  assert.throws(() => mapPowerRows("", { low: 100, high: 120 }), /no valid power/);
  assert.throws(() => mapPowerRows("date, time, 100, 160, 20, 100, -99, -82, -93, -93",
    { low: 100, high: 350 }), /incomplete band/);
});
