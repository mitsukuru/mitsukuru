import { useState } from 'react';
import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';
import { logoutFromServer } from '@/api/authApi';

const useAuth = () => {
  // 初期状態でLocalStorageをチェックして認証状態を設定
  const getInitialAuthState = () => {
    try {
      const storedUser = localStorage.getItem('mitsukuru_user');
      if (storedUser) {
        const userData = JSON.parse(storedUser);
        return { user: userData, isAuthenticated: true };
      }
    } catch (error) {
      console.error('LocalStorage認証データの読み込みに失敗:', error);
      localStorage.removeItem('mitsukuru_user');
    }
    return { user: null, isAuthenticated: false };
  };

  const initialState = getInitialAuthState();
  const [user, setUser] = useState(initialState.user);
  const [isAuthenticated, setIsAuthenticated] = useState(initialState.isAuthenticated);
  const [loading, setLoading] = useState(false); // 初期値をfalseに変更
  const [error, setError] = useState(null);

  const checkLocalAuth = () => {
    try {
      const storedUser = localStorage.getItem('mitsukuru_user');
      if (storedUser) {
        const userData = JSON.parse(storedUser);
        setUser(userData);
        setIsAuthenticated(true);
        return true;
      }
    } catch (error) {
      console.error('LocalStorage認証データの読み込みに失敗:', error);
      localStorage.removeItem('mitsukuru_user');
    }
    return false;
  };

  const checkAuthStatus = async (force = false) => {
    try {
      setLoading(true);
      setError(null);
      
      // forceがfalseの場合、まずLocalStorageをチェック
      if (!force && checkLocalAuth()) {
        setLoading(false);
        return;
      }
      
      const response = await axios.get(API_CONFIG.endpoints.me);
      
      const { authenticated, user: userData } = response.data;

      if (authenticated && userData) {
        // サーバーが返すユーザー情報には api_token が入っていない。
        // そのまま保存すると、以後のリクエストにトークンが付かずログイン切れになるので、保存済みの情報に重ねる。
        let stored = {};
        try {
          stored = JSON.parse(localStorage.getItem('mitsukuru_user') || '{}') || {};
        } catch {
          stored = {};
        }
        const merged = { ...stored, ...userData };
        localStorage.setItem('mitsukuru_user', JSON.stringify(merged));
        setUser(merged);
        setIsAuthenticated(true);
      } else {
        // サーバー側ではログインしていない（トークンの再発行・ログアウトなど）。古いログイン情報は消す
        localStorage.removeItem('mitsukuru_user');
        setUser(null);
        setIsAuthenticated(false);
      }
    } catch (error) {
      console.error('認証状態の確認に失敗しました:', error);
      setError(error);
      setIsAuthenticated(false);
      setUser(null);
    } finally {
      setLoading(false);
    }
  };

  const logout = async () => {
    try {
      // サーバー側でAPIトークンを無効にし、LocalStorageもクリアする
      await logoutFromServer();
      
      setIsAuthenticated(false);
      setUser(null);
      setError(null);
      
      // ページをリロードしてセッションをクリア
      window.location.href = '/';
    } catch (error) {
      console.error('ログアウトに失敗しました:', error);
      setError(error);
    }
  };

  const refreshAuth = () => {
    checkAuthStatus(true); // 強制的にサーバーからチェック
  };

  return {
    user,
    isAuthenticated,
    loading,
    error,
    logout,
    refreshAuth,
    checkAuthStatus
  };
};

export default useAuth;