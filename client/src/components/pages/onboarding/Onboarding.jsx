import { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import axios from '@/utils/axiosConfig';
import API_CONFIG from '@/config/api';
import { exchangeLoginCode, removeCodeFromUrl } from '@/api/authApi';
import styles from './Onboarding.module.scss';

const Onboarding = () => {
  const [repositories, setRepositories] = useState([]);
  const [selectedRepo, setSelectedRepo] = useState(null);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState('');
  const navigate = useNavigate();
  // ログインコードは一度しか使えないので、StrictModeで効果が2回走っても処理は1回だけにする
  const started = useRef(false);

  useEffect(() => {
    if (started.current) return;
    started.current = true;

    const init = async () => {
      // OAuthコールバックから来た場合は、一度きりのコードをユーザー情報と交換する
      const code = new URLSearchParams(window.location.search).get('code');
      removeCodeFromUrl();

      if (code) {
        try {
          await exchangeLoginCode(code);
        } catch {
          navigate('/sign_in', { replace: true });
          return;
        }
      }

      if (!localStorage.getItem('mitsukuru_user')) {
        navigate('/sign_in', { replace: true });
        return;
      }

      await fetchRepositories();
    };

    init();
  }, [navigate]);

  const fetchRepositories = async () => {
    try {
      setLoading(true);
      setError('');
      const res = await axios.get(`${API_CONFIG.baseURL}/api/v1/onboarding/repositories`);
      setRepositories(res.data.repositories || []);
    } catch (err) {
      setError(err.response?.data?.error || 'リポジトリの取得に失敗しました');
    } finally {
      setLoading(false);
    }
  };

  const completeOnboarding = async () => {
    if (!selectedRepo) {
      setError('リポジトリを選択してください');
      return;
    }

    try {
      setSubmitting(true);
      setError('');
      // サーバーはIDだけを見て、GitHubから取り直した情報で投稿を作る
      await axios.post(`${API_CONFIG.baseURL}/api/v1/onboarding/complete`, {
        repository: { id: selectedRepo.id }
      });

      // ローカルに保存したユーザー情報のオンボーディング状態も更新する
      const stored = JSON.parse(localStorage.getItem('mitsukuru_user') || '{}');
      localStorage.setItem('mitsukuru_user', JSON.stringify({ ...stored, onboarding_completed: true }));
      navigate('/home');
    } catch (err) {
      setError(err.response?.data?.error || 'オンボーディングの完了に失敗しました');
    } finally {
      setSubmitting(false);
    }
  };

  if (loading) {
    return (
      <div className={styles.container}>
        <div className={styles.loadingContainer}>
          <div className={styles.spinner}></div>
          <p>リポジトリを読み込み中...</p>
        </div>
      </div>
    );
  }

  return (
    <div className={styles.container}>
      <div className={styles.onboardingCard}>
        <div className={styles.header}>
          <h1 className={styles.title}>ミツクルへようこそ！</h1>
          <p className={styles.subtitle}>
            最初の投稿として、あなたのGitHubリポジトリから1つを選択してください
          </p>
        </div>

        {error && (
          <div className={styles.errorMessage}>
            {error}
          </div>
        )}

        {repositories.length > 0 ? (
          <div className={styles.repositoriesContainer}>
            <h2 className={styles.sectionTitle}>あなたのリポジトリ</h2>
            
            <div className={styles.repositoryGrid}>
              {repositories.map((repo) => (
                <div
                  key={repo.id}
                  className={`${styles.repositoryCard} ${
                    selectedRepo?.id === repo.id ? styles.selected : ''
                  }`}
                  onClick={() => setSelectedRepo(repo)}
                >
                  <div className={styles.repoHeader}>
                    <h3 className={styles.repoName}>{repo.name}</h3>
                    {repo.language && (
                      <span className={styles.language}>{repo.language}</span>
                    )}
                  </div>
                  
                  {repo.description && (
                    <p className={styles.repoDescription}>{repo.description}</p>
                  )}
                  
                  <div className={styles.repoMeta}>
                    <span className={styles.stars}>⭐ {repo.stargazers_count}</span>
                    <span className={styles.updatedAt}>
                      更新: {new Date(repo.updated_at).toLocaleDateString('ja-JP')}
                    </span>
                  </div>
                </div>
              ))}
            </div>

            <div className={styles.footer}>
              <button
                onClick={completeOnboarding}
                disabled={!selectedRepo || submitting}
                className={styles.completeButton}
              >
                {submitting ? '投稿作成中...' : '選択したリポジトリで投稿する'}
              </button>
            </div>
          </div>
        ) : (
          <div className={styles.noRepositories}>
            <p>公開リポジトリが見つかりませんでした。</p>
            <p>GitHubで公開リポジトリを作成してから再度お試しください。</p>
            <button 
              onClick={fetchRepositories}
              className={styles.retryButton}
            >
              再読み込み
            </button>
          </div>
        )}
      </div>
    </div>
  );
};

export default Onboarding;