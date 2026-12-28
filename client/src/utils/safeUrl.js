// ユーザーが入力したURLをリンクにするときに使う。
// http(s) 以外（javascript: など）はリンクにしない。サーバー側のチェックに加えた二重の守り。
export const safeExternalUrl = (url) => {
  if (!url || typeof url !== 'string') return null;
  try {
    const parsed = new URL(url);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:' ? parsed.href : null;
  } catch {
    return null;
  }
};
