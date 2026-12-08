import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { bands } from "./bands.mjs";

const execute = promisify(execFile);

export async function readSweep(band, { program = "rtl_power", device = "0", gain, signal } = {}) {
  const { low, high, step } = bands[band];
  const args = ["-f", `${low}:${high}:${step}`, "-i", "2", "-1", "-d", device, "-w", "hamming"];
  if (Number.isFinite(gain)) args.push("-g", String(gain));
  const { stdout } = await execute(program, args, {
    signal,
    timeout: 18_000,
    killSignal: "SIGKILL",
    maxBuffer: 1_000_000,
    env: { ...process.env, LC_ALL: "C" }
  });
  return mapPowerRows(stdout, { low, high });
}

export function mapPowerRows(csv, { low, high }) {
  const points = [];
  for (const row of csv.split(/\r?\n/)) {
    const fields = row.split(",").map((field) => field.trim());
    if (fields.length < 8) continue;
    const start = Number(fields[2]);
    const stop = Number(fields[3]);
    const spacing = Number(fields[4]);
    const samples = Number(fields[5]);
    if (![start, stop, spacing, samples].every(Number.isFinite) || stop <= start || spacing <= 0 || samples <= 0) continue;
    for (let index = 6; index < fields.length; index += 1) {
      const frequency = start + (index - 6) * spacing;
      if (frequency >= stop - spacing / 8 || !fields[index]) break;
      const level = fields[index] === "-inf" ? -180 : Number(fields[index]);
      if (Number.isFinite(level)) points.push({ frequency, spacing, level });
    }
  }
  points.sort((a, b) => a.frequency - b.frequency);
  if (points.length < 3) throw new Error("The receiver returned no valid power bins.");
  const count = Math.min(401, points.length);
  const delta = (high - low) / (count - 1);
  const bins = [];
  let index = 0;
  for (let bin = 0; bin < count; bin += 1) {
    const center = low + bin * delta;
    while (index + 1 < points.length && Math.abs(points[index + 1].frequency - center) <= Math.abs(points[index].frequency - center)) {
      index += 1;
    }
    const nearest = points[index];
    if (Math.abs(nearest.frequency - center) > nearest.spacing * 2.5) {
      throw new Error("The receiver returned an incomplete band sweep.");
    }
    let peak = nearest.level;
    for (let previous = index - 1; previous >= 0 && points[previous].frequency >= center - delta / 2; previous -= 1) {
      peak = Math.max(peak, points[previous].level);
    }
    for (let next = index + 1; next < points.length && points[next].frequency <= center + delta / 2; next += 1) {
      peak = Math.max(peak, points[next].level);
    }
    bins.push(Math.min(Math.max(peak, -200), 100));
  }
  return bins;
}
