import { calculateCentroid, haversineKm } from '../src/lib/midpoint';

describe('calculateCentroid', () => {
  test('1 人なら本人の座標を返す', () => {
    const c = calculateCentroid([{ lat: 35.6896, lng: 139.7006 }]);
    expect(c).toEqual({ lat: 35.6896, lng: 139.7006 });
  });

  test('2 人の平均を返す（新宿と渋谷の中間 ≒ 代々木）', () => {
    const shinjuku = { lat: 35.6896, lng: 139.7006 };
    const shibuya = { lat: 35.6580, lng: 139.7016 };
    const c = calculateCentroid([shinjuku, shibuya])!;
    expect(c.lat).toBeCloseTo(35.6738, 4);
    expect(c.lng).toBeCloseTo(139.7011, 4);
  });

  test('3 人の重心', () => {
    const c = calculateCentroid([
      { lat: 35.0, lng: 139.0 },
      { lat: 36.0, lng: 140.0 },
      { lat: 37.0, lng: 141.0 },
    ])!;
    expect(c.lat).toBe(36);
    expect(c.lng).toBe(140);
  });

  test('空配列は null', () => {
    expect(calculateCentroid([])).toBeNull();
  });

  test('NaN/Infinity 座標は除外', () => {
    const c = calculateCentroid([
      { lat: NaN, lng: 139 },
      { lat: 35.6, lng: 139.7 },
      { lat: 35.7, lng: 139.7 },
    ])!;
    // NaN を含む 1 件を捨てた 2 件の平均
    expect(c.lat).toBeCloseTo(35.65, 2);
  });
});

describe('haversineKm', () => {
  test('新宿〜渋谷 ≈ 3km', () => {
    const d = haversineKm(35.6896, 139.7006, 35.658, 139.7016);
    expect(d).toBeGreaterThan(3);
    expect(d).toBeLessThan(4);
  });

  test('同一座標は 0', () => {
    expect(haversineKm(35.0, 139.0, 35.0, 139.0)).toBeCloseTo(0);
  });
});
