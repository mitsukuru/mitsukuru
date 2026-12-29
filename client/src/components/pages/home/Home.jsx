import { useCallback, useEffect, useRef, useState } from 'react';
import PropTypes from 'prop-types';
import { Link, useLocation, useSearchParams } from 'react-router-dom';
import useAuth from '@/hooks/useAuth';
import SuccessModal from '@/components/common/SuccessModal';
import ProductCard from '@/components/features/home/ProductCard';
import ConsultationCard from '@/components/features/home/ConsultationCard';
import { fetchHomeProducts, fetchConsultations } from '@/api/homeApi';
import styles from './Home.module.scss';

const TABS = [
  { key: 'products', label: 'プロダクト' },
  { key: 'consultations', label: '相談' },
];

const SkeletonGrid = () => (
  <div className={styles.grid} aria-hidden="true">
    {Array.from({ length: 6 }, (_, i) => (
      <div key={i} className={styles.skeleton} />
    ))}
  </div>
);

const LoadError = ({ message, onRetry }) => (
  <div className={styles.empty} role="alert">
    <p className={styles.emptyTitle}>{message}</p>
    <button type="button" className={styles.retry} onClick={onRetry}>
      もう一度読み込む
    </button>
  </div>
);

LoadError.propTypes = { message: PropTypes.string.isRequired, onRetry: PropTypes.func.isRequired };

const Home = () => {
  const { refreshAuth } = useAuth();
  const location = useLocation();
  const [searchParams, setSearchParams] = useSearchParams();
  const tab = searchParams.get('tab') === 'consultations' ? 'consultations' : 'products';
  const tabRefs = useRef({});
  const [showSuccessModal, setShowSuccessModal] = useState(false);
  const [products, setProducts] = useState({ loading: true, items: [], error: null });
  const [consultations, setConsultations] = useState({ loading: true, items: [], waitingCount: 0, error: null });

  const loadProducts = useCallback(async () => {
    setProducts((prev) => ({ ...prev, loading: true, error: null }));
    try {
      setProducts({ loading: false, items: await fetchHomeProducts(), error: null });
    } catch (error) {
      setProducts({ loading: false, items: [], error: error.message });
    }
  }, []);

  const loadConsultations = useCallback(async () => {
    setConsultations((prev) => ({ ...prev, loading: true, error: null }));
    try {
      const { consultations: items, waitingCount } = await fetchConsultations();
      setConsultations({ loading: false, items, waitingCount, error: null });
    } catch (error) {
      setConsultations({ loading: false, items: [], waitingCount: 0, error: error.message });
    }
  }, []);

  useEffect(() => {
    loadProducts();
    loadConsultations();
    refreshAuth();
    // 初回だけ読み込む
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // 投稿したあとに戻ってきたときは、完了のお知らせを出す
  useEffect(() => {
    if (location.state?.showSuccessModal) {
      setShowSuccessModal(true);
      window.history.replaceState({}, document.title);
    }
  }, [location.state]);

  const selectTab = (key) => {
    setSearchParams(key === 'products' ? {} : { tab: key }, { replace: true });
  };

  // 左右の矢印キーでタブを切り替える
  const onTabKeyDown = (event) => {
    const index = TABS.findIndex((t) => t.key === tab);
    let next = null;
    if (event.key === 'ArrowRight') next = TABS[(index + 1) % TABS.length];
    if (event.key === 'ArrowLeft') next = TABS[(index - 1 + TABS.length) % TABS.length];
    if (!next) return;
    event.preventDefault();
    selectTab(next.key);
    tabRefs.current[next.key]?.focus();
  };

  return (
    <div className={styles.page}>
      <SuccessModal
        isOpen={showSuccessModal}
        onClose={() => setShowSuccessModal(false)}
        message="投稿が完了しました！"
      />

      <h1 className={styles.visuallyHidden}>ホーム</h1>
      <div className={styles.tabs} role="tablist" aria-label="みんなの投稿" onKeyDown={onTabKeyDown}>
        {TABS.map(({ key, label }) => {
          const selected = tab === key;
          return (
            <button
              key={key}
              ref={(el) => { tabRefs.current[key] = el; }}
              type="button"
              role="tab"
              id={`home-tab-${key}`}
              aria-selected={selected}
              aria-controls={`home-panel-${key}`}
              tabIndex={selected ? 0 : -1}
              className={`${styles.tab} ${selected ? styles.tabSelected : ''}`}
              onClick={() => selectTab(key)}
            >
              {label}
              {key === 'consultations' && consultations.waitingCount > 0 && (
                <span className={styles.badge}>
                  {consultations.waitingCount}
                  <span className={styles.visuallyHidden}>件が回答待ち</span>
                </span>
              )}
            </button>
          );
        })}
      </div>

      {tab === 'products' ? (
        <section id="home-panel-products" role="tabpanel" aria-labelledby="home-tab-products" className={styles.panel}>
          <p className={styles.legend}>売上とユーザー数は、開発者本人が入力した数字です。</p>
          {products.loading && <SkeletonGrid />}
          {!products.loading && products.error && <LoadError message={products.error} onRetry={loadProducts} />}
          {!products.loading && !products.error && products.items.length === 0 && (
            <div className={styles.empty}>
              <p className={styles.emptyTitle}>まだプロダクトの投稿がありません</p>
              <Link to="/posts/new" className={styles.emptyLink}>プロダクトを投稿する</Link>
            </div>
          )}
          {!products.loading && products.items.length > 0 && (
            <div className={styles.grid}>
              {products.items.map((product) => (
                <ProductCard key={product.id} product={product} />
              ))}
            </div>
          )}
        </section>
      ) : (
        <section id="home-panel-consultations" role="tabpanel" aria-labelledby="home-tab-consultations" className={styles.panel}>
          {consultations.loading && <SkeletonGrid />}
          {!consultations.loading && consultations.error && (
            <LoadError message={consultations.error} onRetry={loadConsultations} />
          )}
          {!consultations.loading && !consultations.error && consultations.items.length === 0 && (
            <div className={styles.empty}>
              <p className={styles.emptyTitle}>まだ相談はありません</p>
              <Link to="/diagnosis" className={styles.emptyLink}>アプリをAI診断する</Link>
            </div>
          )}
          {!consultations.loading && consultations.items.length > 0 && (
            <div className={styles.grid}>
              {consultations.items.map((consultation) => (
                <ConsultationCard key={consultation.id} consultation={consultation} />
              ))}
            </div>
          )}
        </section>
      )}
    </div>
  );
};

export default Home;
