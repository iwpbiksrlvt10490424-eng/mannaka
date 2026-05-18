'use client';

import { Fragment, useEffect, useMemo, useRef, useState } from 'react';
import StationPicker from './StationPicker';
import RestaurantCard from './RestaurantCard';
import RestaurantDetailModal from './RestaurantDetailModal';
import AdSlot from './AdSlot';
import InListBanner from './InListBanner';
import { searchMidpoint } from '@/lib/api';
import { computeCentroid, topNearestStations } from '@/lib/midpoint';
import type { Station, SearchResponse, MergedShop } from '@/lib/types';

const PAGE_SIZE = 10;
/** AdSense の広告枠 ID（環境変数 NEXT_PUBLIC_ADSENSE_SLOT_* 経由でも上書き可） */
const AD_SLOT_RESULTS_TOP =
  process.env.NEXT_PUBLIC_ADSENSE_SLOT_RESULTS_TOP ?? 'results_top';
const AD_SLOT_IN_LIST =
  process.env.NEXT_PUBLIC_ADSENSE_SLOT_IN_LIST ?? 'in_list';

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

type Mode = 'midpoint' | 'major';
const AUTO_SEARCH_DEBOUNCE_MS = 800;

export default function MidpointSearch() {
  const [participants, setParticipants] = useState<Participant[]>([
    { station: null, name: '' },
    { station: null, name: '' },
    { station: null, name: '' },
  ]);
  const [mode, setMode] = useState<Mode>('midpoint');
  const [category, setCategory] = useState<string | null>(null);
  const [privateRoom, setPrivateRoom] = useState(false);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<SearchResponse | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [selectedCandidateIdx, setSelectedCandidateIdx] = useState(0);
  const [visibleCount, setVisibleCount] = useState(PAGE_SIZE);
  const [openedShop, setOpenedShop] = useState<MergedShop | null>(null);

  const lastKeyRef = useRef<string>('');
  const debounceRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  const filledStations = participants.filter((p) => p.station !== null);
  const canSearch = filledStations.length >= 2;

  // 中間地点候補（上位 5 駅）。アプリと同じく複数候補から選べる UX。
  const candidates = useMemo<Station[]>(() => {
    if (!canSearch) return [];
    const coords = filledStations.map((p) => ({
      lat: p.station!.lat,
      lng: p.station!.lng,
    }));
    const centroid = computeCentroid(coords);
    if (!centroid) return [];
    return topNearestStations(centroid, 5, mode === 'major');
  }, [filledStations, mode, canSearch]);

  // 選んだ候補駅が現在の検索中心
  const searchCenter = useMemo(() => {
    const s = candidates[selectedCandidateIdx] ?? candidates[0] ?? null;
    if (!s) return null;
    return { lat: s.lat, lng: s.lng, label: `${s.name}駅` };
  }, [candidates, selectedCandidateIdx]);

  // 参加者構成が変わったら候補の先頭にリセット
  useEffect(() => {
    setSelectedCandidateIdx(0);
  }, [candidates.length, mode]);

  useEffect(() => {
    if (!canSearch || !searchCenter) {
      if (debounceRef.current) clearTimeout(debounceRef.current);
      return;
    }
    const key = JSON.stringify({
      lat: searchCenter.lat.toFixed(4),
      lng: searchCenter.lng.toFixed(4),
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
  }, [searchCenter, category, privateRoom, canSearch]);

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
    if (!searchCenter) return;
    setLoading(true);
    setError(null);
    try {
      // searchCenter を「1 名参加者」として送ることで、API 側はその座標を
      // そのまま使う（API 側で centroid 計算 = 単一点なら自身）。
      // モード切替（中間/主要駅）の差はクライアントで吸収。
      const res = await searchMidpoint({
        participants: [{ lat: searchCenter.lat, lng: searchCenter.lng }],
        category: category ?? undefined,
        hasPrivateRoom: privateRoom,
      });
      setResult(res);
      setVisibleCount(PAGE_SIZE);
    } catch (e) {
      setError(e instanceof Error ? e.message : '検索に失敗しました');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="space-y-6">
      {/* 参加者入力カード */}
      <div className="bg-white border border-gray-100 rounded-2xl p-5 shadow-sm">
        <h2 className="text-sm font-bold text-muted mb-3">
          参加者の最寄り駅を入れてください（2〜10 人）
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

        {/* 集合場所の選び方（ネイティブと同じ 2 モード） */}
        <div className="mt-5">
          <p className="text-xs font-bold text-muted mb-2">集合場所の選び方</p>
          <div className="grid grid-cols-2 gap-2">
            <ModeButton
              active={mode === 'midpoint'}
              onClick={() => setMode('midpoint')}
              title="移動時間を公平にする"
              sub="全員の移動時間差が小さい場所"
            />
            <ModeButton
              active={mode === 'major'}
              onClick={() => setMode('major')}
              title="行きやすい駅を優先する"
              sub="乗換しやすい大きな駅から選ぶ"
            />
          </div>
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

        <div className="mt-4 text-xs text-muted text-center">
          {!canSearch && '駅を 2 人以上入力すると自動で検索します'}
          {canSearch && loading && '集合場所を計算中…'}
          {canSearch && !loading && !error && result && '結果は下に表示 ↓'}
          {error && <span className="text-red-600">エラー: {error}</span>}
        </div>
      </div>

      {/* 候補駅セレクタ（複数候補から選べる、アプリと同じ UX） */}
      {canSearch && candidates.length > 0 && (
        <div className="bg-white border border-gray-100 rounded-2xl p-4 shadow-sm">
          <p className="text-xs font-bold text-muted mb-2">
            集合場所の候補（上位 {candidates.length} 駅）— タップで切替
          </p>
          <div className="flex flex-wrap gap-2">
            {candidates.map((s, i) => {
              const selected = i === selectedCandidateIdx;
              return (
                <button
                  key={s.name}
                  type="button"
                  onClick={() => setSelectedCandidateIdx(i)}
                  className={`px-3 py-1.5 rounded-full text-sm font-bold border transition-colors ${
                    selected
                      ? 'bg-primary text-white border-primary'
                      : 'bg-white text-ink border-gray-200 hover:border-primary'
                  }`}
                >
                  {i === 0 ? '★ ' : ''}
                  {s.name}駅
                </button>
              );
            })}
          </div>
        </div>
      )}

      {/* 結果 */}
      {result && searchCenter && (
        <div className="space-y-4">
          <div className="bg-gradient-to-br from-primary-light to-white border border-primary/20 rounded-2xl p-5 shadow-sm">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 rounded-full bg-primary text-white flex items-center justify-center flex-shrink-0">
                <span className="text-lg">🚉</span>
              </div>
              <div className="min-w-0">
                <p className="text-xs text-muted font-semibold">
                  {mode === 'major' ? '主要駅で集合' : 'みんなの中間地点'}
                </p>
                <p className="text-xl font-extrabold text-ink truncate">
                  {searchCenter.label}
                </p>
              </div>
            </div>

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

          <div>
            <h3 className="text-lg font-bold text-ink mb-3 px-1">
              周辺の食事のお店（{result.shops.length}件）
            </h3>
            {/* 結果リスト上の広告枠 */}
            <AdSlot
              slot={AD_SLOT_RESULTS_TOP}
              className="mb-4"
              minHeight={90}
            />
            <div className="space-y-3">
              {result.shops.slice(0, visibleCount).map((s, i) => (
                <Fragment key={s.id}>
                  <RestaurantCard
                    shop={s}
                    onClick={() => setOpenedShop(s)}
                  />
                  {/* 3 件ごとに自社アフィリエイトバナー（隙間を作らない） */}
                  {(i + 1) % 3 === 0 && i + 1 < visibleCount && (
                    <>
                      <InListBanner index={Math.floor(i / 3)} />
                      <AdSlot
                        slot={AD_SLOT_IN_LIST}
                        format="fluid"
                        layout="in-article"
                        minHeight={120}
                      />
                    </>
                  )}
                </Fragment>
              ))}
            </div>
            {visibleCount < result.shops.length && (
              <button
                type="button"
                onClick={() =>
                  setVisibleCount((v) => Math.min(v + PAGE_SIZE, result.shops.length))
                }
                className="mt-4 w-full py-3 bg-white border border-primary text-primary font-bold rounded-xl hover:bg-primary-light"
              >
                さらに {Math.min(PAGE_SIZE, result.shops.length - visibleCount)} 件表示
              </button>
            )}
          </div>
        </div>
      )}

      {openedShop && (
        <RestaurantDetailModal
          shop={openedShop}
          onClose={() => setOpenedShop(null)}
        />
      )}
    </div>
  );
}

function ModeButton({
  active,
  onClick,
  title,
  sub,
}: {
  active: boolean;
  onClick: () => void;
  title: string;
  sub: string;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`text-left p-3 rounded-xl border ${
        active
          ? 'bg-primary-light border-primary'
          : 'bg-white border-gray-200 hover:border-primary/60'
      }`}
    >
      <p
        className={`text-sm font-bold ${
          active ? 'text-primary' : 'text-ink'
        }`}
      >
        {title}
      </p>
      <p className="text-[11px] text-muted mt-0.5 leading-tight">{sub}</p>
    </button>
  );
}
