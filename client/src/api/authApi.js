import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';

const STORAGE_KEY = 'mitsukuru_user';

// OAuthコールバックで受け取った一度きりのコードを、ユーザー情報と API トークンに交換して保存する
export const exchangeLoginCode = async (code) => {
  const res = await axios.post(`${API_CONFIG.baseURL}/api/v1/auth/exchange`, { code });
  const { user } = res.data;
  localStorage.setItem(STORAGE_KEY, JSON.stringify(user));
  return user;
};

// URLに残ったコードを履歴から消す（ブラウザ履歴やRefererに残さないため）
export const removeCodeFromUrl = () => {
  const url = new URL(window.location.href);
  url.searchParams.delete('code');
  window.history.replaceState(window.history.state, '', `${url.pathname}${url.search}${url.hash}`);
};

// サーバー側でトークンを無効にしてからローカルの情報を消す
export const logoutFromServer = async () => {
  try {
    await axios.post(`${API_CONFIG.baseURL}/api/v1/auth/logout`);
  } catch {
    // サーバーに届かなくてもローカルのログアウトは続ける
  }
  localStorage.removeItem(STORAGE_KEY);
};
