import axios from 'axios';
import API_CONFIG from '@/config/api';

// グローバルなAxios設定
axios.defaults.baseURL = API_CONFIG.baseURL;
axios.defaults.withCredentials = true; // セッションクッキーを常に送信
axios.defaults.headers.common['Content-Type'] = 'application/json';
axios.defaults.headers.common['Accept'] = 'application/json';

// リクエストに API トークンを付ける。トークンはコンソールに出さない。
axios.interceptors.request.use(
  (config) => {
    const userData = localStorage.getItem('mitsukuru_user');
    if (userData) {
      try {
        const user = JSON.parse(userData);
        if (user.api_token) {
          config.headers = config.headers || {};
          config.headers.Authorization = `Bearer ${user.api_token}`;
        }
      } catch {
        localStorage.removeItem('mitsukuru_user');
      }
    }
    return config;
  },
  (error) => Promise.reject(error)
);

// レスポンスインターセプター
axios.interceptors.response.use(
  (response) => response,
  (error) => {
    if (import.meta.env.DEV) {
      console.error('Response Error:', error.response?.status, error.config?.url);
    }
    // 保存してあるログイン情報がサーバーで使えなくなっている（トークンの再発行など）。
    // 画面ではログイン中に見えてしまうので、情報を消してログインし直してもらう。
    if (
      error.response?.status === 401 &&
      error.response?.data?.error === 'authentication_required' &&
      localStorage.getItem('mitsukuru_user')
    ) {
      localStorage.removeItem('mitsukuru_user');
      if (window.location.pathname !== '/sign_in') {
        window.location.assign('/sign_in');
      }
    }
    return Promise.reject(error);
  }
);

export default axios;
