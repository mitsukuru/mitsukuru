import { useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { exchangeLoginCode, removeCodeFromUrl } from '@/api/authApi';
import styles from './AuthLoading.module.scss';

const AuthLoading = () => {
  const navigate = useNavigate();
  // コードは一度しか使えないので、StrictModeで効果が2回走っても交換は1回だけにする
  const started = useRef(false);

  useEffect(() => {
    if (started.current) return;
    started.current = true;

    // OAuthコールバックで受け取った一度きりのコードをユーザー情報と交換する
    const code = new URLSearchParams(window.location.search).get('code');
    removeCodeFromUrl();

    if (!code) {
      navigate('/sign_in', { replace: true });
      return;
    }

    exchangeLoginCode(code)
      .then(() => navigate('/home', { replace: true }))
      .catch(() => navigate('/sign_in', { replace: true }));
  }, [navigate]);

  return (
    <div className={styles.loadingContainer}>
      <div className={styles.loadingContent}>
        <div className={styles.spinner}></div>
        <h2>ログイン処理中...</h2>
        <p>認証情報を確認しています</p>
      </div>
    </div>
  );
};

export default AuthLoading;
