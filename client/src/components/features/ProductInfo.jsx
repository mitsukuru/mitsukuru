import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import PropTypes from 'prop-types';
import { Smartphone, Globe, ExternalLink, Pencil, Stethoscope } from 'lucide-react';
import ProductFields from '@/components/features/ProductFields';
import ProductMetricsFields from '@/components/features/ProductMetricsFields';
import { PRODUCT_TYPES } from '@/constants/productTypes';
import { updatePost } from '@/api/postApi';
import { safeExternalUrl } from '@/utils/safeUrl';
import { createDiagnosis } from '@/api/diagnosisApi';
import styles from './ProductInfo.module.scss';

// プロダクトの種類とリンクを表示し、投稿者本人には編集フォームを出す
const ProductInfo = ({ post, isOwner, onUpdated, initialEditing = false }) => {
  const navigate = useNavigate();
  // ダッシュボードの「今月の数字」から来たときは、最初から編集を開く
  const [editing, setEditing] = useState(initialEditing && isOwner);
  const [diagnosing, setDiagnosing] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const [form, setForm] = useState({
    product_type: post.product_type || 'other',
    app_store_url: post.app_store_url || '',
    web_url: post.web_url || '',
    revenue: post.current_metrics?.revenue ?? '',
    users_count: post.current_metrics?.users_count ?? '',
    revenue_public: post.revenue_public !== false,
  });

  const typeLabel = PRODUCT_TYPES.find((t) => t.value === post.product_type)?.label;

  const save = async () => {
    setSaving(true);
    setError('');
    try {
      const attributes = { product_type: form.product_type };
      attributes.app_store_url = form.product_type === 'ios_app' ? form.app_store_url : '';
      attributes.web_url = form.product_type === 'web_service' ? form.web_url : '';
      attributes.metrics = { revenue: String(form.revenue), users_count: String(form.users_count) };
      attributes.revenue_public = form.revenue_public;
      const data = await updatePost(post.id, attributes);
      onUpdated(data.post);
      setEditing(false);
    } catch (err) {
      setError(err.message || '保存に失敗しました');
    } finally {
      setSaving(false);
    }
  };

  const canDiagnose = (post.product_type === 'ios_app' && post.app_store_url) ||
    (post.product_type === 'web_service' && post.web_url);

  const diagnose = async () => {
    setDiagnosing(true);
    setError('');
    try {
      const diagnosis = await createDiagnosis({ postId: post.id });
      navigate(`/diagnosis/${diagnosis.token}`);
    } catch (err) {
      setError(err.message);
      setDiagnosing(false);
    }
  };

  if (editing) {
    return (
      <div className={styles.editor}>
        <ProductFields
          productType={form.product_type}
          appStoreUrl={form.app_store_url}
          webUrl={form.web_url}
          onChange={(name, value) => setForm((prev) => ({ ...prev, [name]: value }))}
        />
        <ProductMetricsFields
          revenue={form.revenue}
          usersCount={form.users_count}
          revenuePublic={form.revenue_public}
          onChange={(name, value) => setForm((prev) => ({ ...prev, [name]: value }))}
        />
        {error && <p className={styles.error} role="alert">{error}</p>}
        <div className={styles.actions}>
          <button type="button" className={styles.primary} onClick={save} disabled={saving}>
            {saving ? '保存中...' : '保存する'}
          </button>
          <button type="button" className={styles.secondary} onClick={() => setEditing(false)} disabled={saving}>
            キャンセル
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className={styles.info}>
      {post.product_type === 'ios_app' && safeExternalUrl(post.app_store_url) && (
        <a href={safeExternalUrl(post.app_store_url)} target="_blank" rel="noopener noreferrer" className={styles.link}>
          <Smartphone size={18} />
          <span>App Storeで見る</span>
          <ExternalLink size={14} />
        </a>
      )}
      {post.product_type === 'web_service' && safeExternalUrl(post.web_url) && (
        <a href={safeExternalUrl(post.web_url)} target="_blank" rel="noopener noreferrer" className={styles.link}>
          <Globe size={18} />
          <span>Webサービスを開く</span>
          <ExternalLink size={14} />
        </a>
      )}
      {typeLabel && post.product_type !== 'other' && <span className={styles.badge}>{typeLabel}</span>}
      {isOwner && canDiagnose && (
        <button type="button" className={styles.diagnoseButton} onClick={diagnose} disabled={diagnosing}>
          <Stethoscope size={16} />
          {diagnosing ? '受付中...' : 'AI診断する'}
        </button>
      )}
      {isOwner && (
        <button type="button" className={styles.editButton} onClick={() => setEditing(true)}>
          <Pencil size={14} />
          {post.product_type === 'other' ? 'URLや今月の数字を登録する' : 'プロダクト情報・今月の数字を編集'}
        </button>
      )}
      {error && <p className={styles.error} role="alert">{error}</p>}
    </div>
  );
};

ProductInfo.propTypes = {
  post: PropTypes.shape({
    id: PropTypes.number.isRequired,
    product_type: PropTypes.string,
    app_store_url: PropTypes.string,
    web_url: PropTypes.string,
    revenue_public: PropTypes.bool,
    current_metrics: PropTypes.shape({ revenue: PropTypes.number, users_count: PropTypes.number }),
  }).isRequired,
  isOwner: PropTypes.bool.isRequired,
  onUpdated: PropTypes.func.isRequired,
  initialEditing: PropTypes.bool,
};

export default ProductInfo;
