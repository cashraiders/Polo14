export const bands = Object.freeze({
  broadcast: { low: 88_000_000, high: 108_000_000, step: 20_000, centers: [89.3, 91.7, 95.5, 97.9, 101.1, 104.3, 107.1] },
  aviation: { low: 118_000_000, high: 137_000_000, step: 10_000, centers: [119.05, 122.8, 125.25, 128.75, 133.55, 136.1] },
  weather: { low: 162_370_000, high: 162_580_000, step: 2_000, centers: [162.4, 162.425, 162.475, 162.525, 162.55] },
  uhf: { low: 462_500_000, high: 467_770_000, step: 8_000, centers: [462.56, 462.72, 463.8, 465.4, 467.56, 467.71] },
  ism: { low: 902_000_000, high: 928_000_000, step: 28_000, centers: [903.3, 907.5, 910.7, 915.5, 919.1, 922.7, 926.3] }
});

export function isBand(value) {
  return typeof value === "string" && Object.hasOwn(bands, value);
}

export function simulate(band, now) {
  const { low, high, centers } = bands[band];
  const phase = Math.floor(now / 400) % 100_000;
  const span = (high - low) / 1_000_000;
  return Array.from({ length: 241 }, (_, index) => {
    const wave = Math.sin(index * 1.72 + phase * 0.23) * 2.3 + Math.cos(index * 0.31 - phase * 0.13) * 2.4;
    const hash = Math.sin(index * 11.9898 + phase * 3.233) * 43758.5453;
    const noise = -96 + wave + (hash - Math.floor(hash)) * 6;
    const mhz = low / 1_000_000 + span * index / 240;
    return centers.reduce((power, center, item) => {
      const width = span * (0.004 + (item % 3) * 0.0022);
      const distance = (mhz - center) / width;
      const strength = 52 - item % 4 * 8 + Math.sin(phase * 0.09 + item) * 6;
      return power + strength * Math.exp(-0.5 * distance * distance);
    }, noise);
  });
}

export function cleanPoint(value) {
  if (!value || !Number.isFinite(value.latitude) || !Number.isFinite(value.longitude)) return undefined;
  if (Math.abs(value.latitude) > 90 || Math.abs(value.longitude) > 180) return undefined;
  return { latitude: value.latitude, longitude: value.longitude };
}
