// 共通の型定義。Cloud Functions の searchMidpoint レスポンスと一致させる。

export interface Coord {
  lat: number;
  lng: number;
}

export interface Station {
  /** 駅名（例: "新宿"） */
  name: string;
  lat: number;
  lng: number;
  /** 主要駅フラグ（SEO の駅別 LP を生成する対象） */
  major?: boolean;
}

export interface MergedShop {
  id: string;
  source: 'hotpepper' | 'google_places';
  name: string;
  address: string;
  lat: number;
  lng: number;
  rating: number | null;
  reviewCount: number | null;
  photoUrl: string | null;
  photoRefs: string[];
  hotpepperUrl: string | null;
  hasPrivateRoom: boolean;
  budget: string;
}

export interface SearchResponse {
  centroid: Coord;
  shops: MergedShop[];
  counts: {
    hotpepper: number;
    googlePlaces: number;
    merged: number;
  };
}

export interface SearchRequest {
  participants: Coord[];
  category?: string;
  hasPrivateRoom?: boolean;
  hasFreeDrink?: boolean;
}

export interface PlaceReview {
  rating: number;
  text: string;
  author: string;
  authorPhotoUrl: string | null;
  publishTime: string;
}

export interface PlaceReviewsResponse {
  placeId: string | null;
  reviews: PlaceReview[];
}
