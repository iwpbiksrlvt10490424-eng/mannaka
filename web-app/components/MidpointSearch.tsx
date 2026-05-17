'use client';

import { useEffect, useRef, useState } from 'react';
import StationPicker from './StationPicker';
import RestaurantCard from './RestaurantCard';
import { searchMidpoint } from '@/lib/api';
import type { Station, SearchResponse } from '@/lib/types';

interface Participant {
  station: Station | null;
  name: string;
}

const CATEGORIES = [
  null,
  '居酒屋',
  'カフェ',
  '焼肉',
  'イタリアン',
  '和食',
  '韓国料理',
];

const AUTO_SEARCH_DEBOUNCE_MS = 800;

export default function MidpointSearch() {
  const [participants, setParticipants] = useState<Participant[]>([
    { station: null, name: '' },
    { station: null, name: '' },
  ]);
  const [category, setCategory] = useState<string | null>(null);
  const [privateRoom, setPrivateRoom] = useState(false);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<SearchResponse | null>(null);
  const [error, setError] = useState<string | null>(null);

  // 直近の検索ペイロードを覚えて重複呼出を防ぐ
  const lastKeyRef = useRef<string>('');
  const debounceRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const filledStations = participants.filter((p) => p.station !== null);
  const canSearch = filledStations.length >= 2;

  // 自動検索: 駅が 2 つ以上揃ったらデバウンスして呼ぶ。
  // ネイティブアプリの「探す」体験に近づける（明示ボタン依存にしない）。
  useEffect(() => {
    if (!canSearch) {
      if (debounceRef.current) clearTimeout(debounceRef.current);
      return;
    }
    const key = JSON.stringify({
      p: participants.map((p) => p.station?.name ?? ''),
      c: category,
      pr: privateRoom,
    });
    if (key === lastKeyRef.current) return;
    if (debounceRef.current) clearTimeout(debounceRef.current);
    debounceRef.current = setTimeout(() => {
      lastKeyRef.current = key;
      void runSearch();
    }, AUTO_SEARCH_DEBOUNCE_MS);
    return () => {
      if (debounceRef.current) clearTimeout(debounceRef.current);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [participants, category, privateRoom, canSearch]);

  const setStationAt = (idx: number, s: Station | null) => {
    setParticipants((prev) =>
      prev.map((p, i) => (i === idx ? { ...p, station: s } : p)),
    );
  };

  const setNameAt = (idx: number, name: string) => {
    setParticipants((prev) =>
      prev.map((p, i) => (i === idx ? { ...p, name } : p)),
    );
  };

  const addParticipant = () => {
    if (participants.length >= 10) return;
    setParticipants((prev) => [...prev, { station: null, name: '' }]);
  };

  const removeParticipant = (idx: number) => {
    if (participants.length <= 2) return;
    setParticipants((prev) => prev.filter((_, i) => i !== idx));
  };

  const runSearch = async () => {
    setLoading(true);
    setError(null);
    try {
      const coords = filledStations.map((p) => ({
        lat: p.station!.lat,
        lng: p.station!.lng,
      }));
      const res = await searchMidpoint({
        participants: coords,
        category: category ?? undefined,
        hasPrivateRoom: privateRoom,
      });
      setResult(res);
    } catch (e) {
      setError(e instanceof Error ? e.message : '検索に失敗しました');
    } finally {
      setLoading(false);
    }
  };

  // 集合場所の「駅名らしき表示」: 中心座標に最も近い参加者駅を仮の駅名として出す。
  // 本物の駅マッチは Cloud Functions に持たせる余地あり（Phase 3）。
  const meetingPointLabel = result
    ? nearestStationName(result.centroid.lat, result.centroid.lng, participants)
    : null;

  return (
    <div className="space-y-6">
      {/* 参加者入力カード */}
      <div className="bg-white border border-gray-100 rounded-2xl p-5 shadow-sm">
        <h2 className="text-sm font-bold text-muted mb-3">
          参加者の最寄り駅を入れてください
        </h2>
        <div className="space-y-3">
          {participants.map((p, i) => (
            <div key={i} className="flex items-center gap-2">
              <div className="flex-1">
                <StationPicker
                  value={p.station}
                  onChange={(v) => setStationAt(i, v)}
                  placeholder={i === 0 ? '自分の最寄り駅' : '友達の最寄り駅'}
                />
              </div>
              <input
                type="text"
                value={p.name}
                maxLength={12}
                placeholder="名前(任意)"
                onChange={(e) => setNameAt(i, e.target.value)}
                className="w-24 sm:w-28 px-2 py-2 text-sm border border-gray-200 rounded-lg focus:outline-none focus:border-primary"
              />
              {participants.length > 2 && (
                <button
                  type="button"
                  onClick={() => removeParticipant(i)}
                  className="text-muted hover:text-ink text-lg px-1"
                  aria-label="参加者を削除"
                >
                  ✕
                </button>
              )}
            </div>
          ))}
          <button
            type="button"
            onClick={addParticipant}
            disabled={participants.length >= 10}
            className="w-full py-2 text-sm font-bold text-primary border border-dashed border-primary/50 rounded-lg hover:bg-primary-light disabled:opacity-50"
          >
            + 参加者を追加
          </button>
        </div>

        {/* カテゴリチップ */}
        <div className="mt-5">
          <p className="text-xs font-bold text-muted mb-2">ジャンル</p>
          <div className="flex flex-wrap gap-2">
            {CATEGORIES.map((c) => {
              const selected = category === c;
              return (
                <button
                  key={c ?? 'all'}
                  type="button"
                  onClick={() => setCategory(c)}
                  className={`px-3 py-1.5 rounded-full text-xs font-semibold border ${
                    selected
                      ? 'bg-primary text-white border-primary'
                      : 'bg-white text-ink border-gray-200 hover:border-primary'
                  }`}
                >
                  {c ?? 'すべて'}
                </button>
              );
            })}
          </div>
        </div>

        <label className="mt-4 inline-flex items-center gap-2 text-sm">
          <input
            type="checkbox"
            checked={privateRoom}
            onChange={(e) => setPrivateRoom(e.target.checked)}
            className="rounded"
          />
          個室あり
        </label>

        {/* 状態表示（自動検索なので明示ボタンは置かないが、状況だけ示す） */}
        <div className="mt-4 text-xs text-muted text-center">
          {!canSearch && '駅を 2 人以上入力すると自動で検索します'}
          {canSearch && loading && '中間地点を計算中…'}
          {canSearch && !loading && !error && result && '結果は下に表示されています ↓'}
          {error && <span className="text-red-600">エラー: {error}</span>}
        </div>
      </div>

      {/* 結果セクション — ネイティブアプリの「集合場所カード + 店舗リスト」を踏襲 */}
      {result && (
        <div className="space-y-4">
          {/* 集合場所カード（spotlight） */}
          <div className="bg-gradient-to-br from-primary-light to-white border border-primary/20 rounded-2xl p-5 shadow-sm">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 rounded-full bg-primary text-white flex items-center justify-center flex-shrink-0">
                <span className="text-lg">🚉</span>
              </div>
              <div className="min-w-0">
                <p className="text-xs text-muted font-semibold">
                  みんなの中間地点
                </p>
                <p className="text-xl font-extrabold text-ink truncate">
                  {meetingPointLabel ?? '中間地点'}
                </p>
              </div>
            </div>

            {/* 参加者チップ（駅入りの人だけ） */}
            <div className="mt-3 flex flex-wrap gap-2">
              {participants.map((p, i) =>
                p.station ? (
                  <div
                    key={i}
                    className="px-3 py-1.5 bg-white border border-gray-200 rounded-full text-xs font-semibold"
                  >
                    {p.name || `${i + 1}人目`}: {p.station.name}駅
                  </div>
                ) : null,
              )}
            </div>
          </div>

          {/* 店舗一覧 */}
          <div>
            <h3 className="text-lg font-bold text-ink mb-3 px-1">
              中間地点の食事のお店（{result.shops.length}件）
            </h3>
            <div className="space-y-3">
              {result.shops.map((s) => (
                <RestaurantCard key={s.id} shop={s} />
              ))}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

function nearestStationName(
  lat: number,
  lng: number,
  participants: Participant[],
): string | null {
  // 参加者の駅のうち、中心に最も近いものの駅名を仮ラベルにする。
  // 本物の「中間地点に近い駅名」は別途 Cloud Functions で出すと正確だが、
  // 簡易には参加者の駅で十分（中心 ≈ 駅の中間という性質上）。
  let best: { name: string; d: number } | null = null;
  for (const p of participants) {
    if (!p.station) continue;
    const d =
      (p.station.lat - lat) ** 2 + (p.station.lng - lng) ** 2;
    if (best === null || d < best.d) {
      best = { name: `${p.station.name}駅 付近`, d };
    }
  }
  return best?.name ?? null;
}
