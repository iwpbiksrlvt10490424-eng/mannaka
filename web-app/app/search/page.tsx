'use client';

import { useState } from 'react';
import Link from 'next/link';
import StationPicker from '@/components/StationPicker';
import RestaurantCard from '@/components/RestaurantCard';
import { searchMidpoint } from '@/lib/api';
import type { Station, SearchResponse } from '@/lib/types';

const CATEGORIES = [
  null,
  '居酒屋',
  'カフェ',
  '焼肉',
  'イタリアン',
  '和食',
  '韓国料理',
];

export default function SearchPage() {
  const [stations, setStations] = useState<(Station | null)[]>([null, null]);
  const [category, setCategory] = useState<string | null>(null);
  const [privateRoom, setPrivateRoom] = useState(false);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<SearchResponse | null>(null);
  const [error, setError] = useState<string | null>(null);

  const setStationAt = (idx: number, s: Station | null) => {
    setStations((prev) => prev.map((v, i) => (i === idx ? s : v)));
  };

  const addParticipant = () => {
    if (stations.length >= 10) return;
    setStations((prev) => [...prev, null]);
  };

  const removeParticipant = (idx: number) => {
    if (stations.length <= 2) return;
    setStations((prev) => prev.filter((_, i) => i !== idx));
  };

  const canSearch = stations.filter((s) => s !== null).length >= 2;

  const onSearch = async () => {
    setLoading(true);
    setError(null);
    setResult(null);
    try {
      const participants = stations
        .filter((s): s is Station => s !== null)
        .map((s) => ({ lat: s.lat, lng: s.lng }));
      const res = await searchMidpoint({
        participants,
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

  return (
    <main className="min-h-screen bg-gray-50 pb-16">
      <header className="bg-white border-b border-gray-100">
        <div className="max-w-3xl mx-auto px-6 py-4 flex items-center justify-between">
          <Link href="/" className="font-extrabold text-primary text-lg">
            Aimachi
          </Link>
          <span className="text-xs text-muted">
            中間地点 + 食事のお店を探す
          </span>
        </div>
      </header>

      <div className="max-w-3xl mx-auto px-6 py-6">
        <h1 className="text-2xl font-bold text-ink mb-6">
          みんなの出発駅を入れてください
        </h1>

        <div className="bg-white border border-gray-100 rounded-xl p-6 shadow-sm space-y-3">
          {stations.map((s, i) => (
            <div key={i} className="flex items-center gap-2">
              <span className="text-sm font-bold text-muted w-12 flex-shrink-0">
                {i + 1}人目
              </span>
              <div className="flex-1">
                <StationPicker
                  value={s}
                  onChange={(v) => setStationAt(i, v)}
                  placeholder="最寄り駅を入力"
                />
              </div>
              {stations.length > 2 && (
                <button
                  type="button"
                  onClick={() => removeParticipant(i)}
                  className="text-muted text-sm px-2"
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
            disabled={stations.length >= 10}
            className="w-full py-2 text-sm text-primary border border-dashed border-primary/50 rounded-lg hover:bg-primary-light disabled:opacity-50"
          >
            + 参加者を追加
          </button>
        </div>

        <div className="mt-6 bg-white border border-gray-100 rounded-xl p-6 shadow-sm">
          <h2 className="text-sm font-bold text-ink mb-3">お店の条件</h2>
          <div className="flex flex-wrap gap-2 mb-3">
            {CATEGORIES.map((c) => (
              <button
                key={c ?? 'all'}
                type="button"
                onClick={() => setCategory(c)}
                className={`px-3 py-1.5 rounded-full text-sm font-semibold border ${
                  category === c
                    ? 'bg-primary text-white border-primary'
                    : 'bg-white text-ink border-gray-200'
                }`}
              >
                {c ?? 'すべて'}
              </button>
            ))}
          </div>
          <label className="inline-flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={privateRoom}
              onChange={(e) => setPrivateRoom(e.target.checked)}
            />
            個室あり
          </label>
        </div>

        <button
          type="button"
          onClick={onSearch}
          disabled={!canSearch || loading}
          className="w-full mt-6 py-4 bg-primary text-white font-bold rounded-full shadow-lg disabled:opacity-50 disabled:shadow-none"
        >
          {loading ? '計算中…' : '真ん中のお店を探す →'}
        </button>

        {error && (
          <div className="mt-4 p-4 bg-red-50 border border-red-200 rounded-lg text-sm text-red-700">
            {error}
          </div>
        )}

        {result && (
          <section className="mt-8">
            {/* 集合場所カード */}
            <div className="bg-gradient-to-br from-primary-light to-white border border-primary/20 rounded-2xl p-6 mb-6">
              <p className="text-xs text-muted font-semibold">
                みんなの中間地点
              </p>
              <p className="mt-1 text-2xl font-extrabold text-ink">
                緯度 {result.centroid.lat.toFixed(4)} / 経度{' '}
                {result.centroid.lng.toFixed(4)} 付近
              </p>
              <p className="mt-2 text-sm text-muted">
                ここを中心に、半径 500m のお店を Hotpepper +
                Google で探しました
              </p>
            </div>

            <h2 className="text-lg font-bold text-ink mb-3">
              中間地点の食事のお店（{result.shops.length}件）
            </h2>
            <div className="space-y-3">
              {result.shops.map((s) => (
                <RestaurantCard key={s.id} shop={s} />
              ))}
            </div>
          </section>
        )}
      </div>
    </main>
  );
}
