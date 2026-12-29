// App Store のジャンル名（英語）を日本語で表示する
const APP_GENRES = {
  Books: 'ブック',
  Business: 'ビジネス',
  Education: '教育',
  Entertainment: 'エンターテインメント',
  Finance: 'ファイナンス',
  'Food & Drink': 'フード/ドリンク',
  Games: 'ゲーム',
  'Graphics & Design': 'グラフィック/デザイン',
  'Health & Fitness': 'ヘルスケア/フィットネス',
  Lifestyle: 'ライフスタイル',
  Medical: 'メディカル',
  Music: 'ミュージック',
  Navigation: 'ナビゲーション',
  News: 'ニュース',
  'Photo & Video': '写真/ビデオ',
  Productivity: '仕事効率化',
  Reference: '辞書/辞典/その他',
  Shopping: 'ショッピング',
  'Social Networking': 'ソーシャルネットワーキング',
  Sports: 'スポーツ',
  Travel: '旅行',
  Utilities: 'ユーティリティ',
  Weather: '天気',
  'Developer Tools': 'デベロッパツール',
};

export const genreLabel = (genre) => (genre ? APP_GENRES[genre] || genre : null);
