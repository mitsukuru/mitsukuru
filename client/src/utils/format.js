// 数字と日時の表示
const number = new Intl.NumberFormat('ja-JP');

export const formatNumber = (value) => number.format(value);

export const formatYen = (value) => `¥${number.format(value)}`;

// 「+20%」「-5%」
export const formatChange = (percent) => `${percent > 0 ? '+' : ''}${percent}%`;

// 「5分前」「3時間前」「昨日」「4日前」、1か月より前は日付
export const formatRelativeTime = (value, now = new Date()) => {
  if (!value) return '';
  const date = new Date(value);
  const minutes = Math.floor((now - date) / 60000);
  if (minutes < 1) return 'たった今';
  if (minutes < 60) return `${minutes}分前`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}時間前`;
  const days = Math.floor(hours / 24);
  if (days === 1) return '昨日';
  if (days < 30) return `${days}日前`;
  return `${date.getFullYear()}年${date.getMonth() + 1}月${date.getDate()}日`;
};
