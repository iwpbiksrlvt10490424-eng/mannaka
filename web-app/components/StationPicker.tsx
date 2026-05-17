'use client';

import { useState } from 'react';
import { STATIONS } from '@/lib/stations';
import type { Station } from '@/lib/types';

export default function StationPicker({
  value,
  onChange,
  placeholder = '駅名',
}: {
  value: Station | null;
  onChange: (s: Station | null) => void;
  placeholder?: string;
}) {
  const [query, setQuery] = useState('');
  const [open, setOpen] = useState(false);

  // 候補: 前方一致 > 部分一致 の順で並べ替え、最大 30 件
  const suggestions = query
    ? (() => {
        const q = query.trim();
        if (!q) return [];
        const prefix = STATIONS.filter((s) => s.name.startsWith(q));
        const contain = STATIONS.filter(
          (s) => !s.name.startsWith(q) && s.name.includes(q),
        );
        return [...prefix, ...contain].slice(0, 30);
      })()
    : [];

  return (
    <div className="relative">
      {value ? (
        <div className="flex items-center gap-2 px-3 py-2 bg-primary-light border border-primary rounded-lg">
          <span className="font-bold text-primary">{value.name}駅</span>
          <button
            type="button"
            onClick={() => {
              onChange(null);
              setQuery('');
            }}
            className="ml-auto text-primary text-sm"
            aria-label="駅をクリア"
          >
            ✕
          </button>
        </div>
      ) : (
        <>
          <input
            type="text"
            value={query}
            placeholder={placeholder}
            onChange={(e) => {
              setQuery(e.target.value);
              setOpen(true);
            }}
            onFocus={() => setOpen(true)}
            onBlur={() => setTimeout(() => setOpen(false), 150)}
            className="w-full px-3 py-2 border border-gray-200 rounded-lg focus:outline-none focus:border-primary"
          />
          {open && suggestions.length > 0 && (
            <ul className="absolute z-10 mt-1 w-full max-h-64 overflow-y-auto bg-white border border-gray-200 rounded-lg shadow-lg">
              {suggestions.map((s) => (
                <li key={s.name}>
                  <button
                    type="button"
                    onClick={() => {
                      onChange(s);
                      setQuery('');
                      setOpen(false);
                    }}
                    className="w-full text-left px-3 py-2 hover:bg-primary-light text-sm"
                  >
                    {s.name}駅
                  </button>
                </li>
              ))}
            </ul>
          )}
        </>
      )}
    </div>
  );
}
