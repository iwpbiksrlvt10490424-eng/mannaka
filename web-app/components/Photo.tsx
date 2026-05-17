'use client';

import { useEffect, useState } from 'react';
import { buildPhotoUrl } from '@/lib/api';

/**
 * Google Places の写真 reference を `<img>` でレンダリングする。
 * 内部で App Check token を取得して `/photo?ref=...&token=...` で読み込む。
 */
export default function Photo({
  reference,
  alt,
  className,
  maxWidth = 800,
}: {
  reference: string;
  alt: string;
  className?: string;
  maxWidth?: number;
}) {
  const [src, setSrc] = useState<string | null>(null);
  const [error, setError] = useState(false);

  useEffect(() => {
    let mounted = true;
    buildPhotoUrl(reference, maxWidth)
      .then((u) => {
        if (mounted) setSrc(u);
      })
      .catch(() => {
        if (mounted) setError(true);
      });
    return () => {
      mounted = false;
    };
  }, [reference, maxWidth]);

  if (error) {
    return (
      <div className={`${className ?? ''} bg-gray-100 flex items-center justify-center`}>
        <span className="text-xs text-muted">写真なし</span>
      </div>
    );
  }
  if (!src) {
    return <div className={`${className ?? ''} bg-gray-100 animate-pulse`} />;
  }
  return (
    // eslint-disable-next-line @next/next/no-img-element
    <img
      src={src}
      alt={alt}
      className={className}
      onError={() => setError(true)}
    />
  );
}
