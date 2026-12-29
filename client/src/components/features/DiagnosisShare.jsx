import { useState } from 'react';
import PropTypes from 'prop-types';
import { Link } from 'react-router-dom';
import { Lock, Globe, Copy, Check, Share2, Stethoscope } from 'lucide-react';
import { updateDiagnosisVisibility } from '@/api/diagnosisApi';
import styles from './DiagnosisShare.module.scss';

const OPTIONS = [
  { value: 'private', label: '非公開', note: '自分だけが見られます', Icon: Lock },
  { value: 'public', label: '公開', note: 'URLを知っている人は誰でも見られ、SNSでシェアできます', Icon: Globe },
];

// 診断結果の公開設定と共有。公開するかは本人が選ぶ。
const DiagnosisShare = ({ diagnosis, isAuthenticated, onUpdated }) => {
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const [copied, setCopied] = useState(false);

  const isPublic = diagnosis.visibility === 'public';

  // 他人の公開された結果を見ている人には、自分のアプリの診断をすすめる
  if (!diagnosis.editable) {
    if (isPublic) {
      return (
        <section className={styles.panel}>
          <p className={styles.cta}>
            <Stethoscope size={18} aria-hidden="true" />
            あなたのアプリも、同じジャンルと比べて診断できます。
          </p>
          <Link to="/diagnosis" className={styles.primaryLink}>無料で診断する</Link>
        </section>
      );
    }
    if (!isAuthenticated) {
      return (
        <section className={styles.panel}>
          <p className={styles.note}>ログインすると、この結果を公開してシェアできます。</p>
          <Link to="/sign_in" className={styles.textLink}>ログインする</Link>
        </section>
      );
    }
    return null;
  }

  const change = async (visibility) => {
    if (visibility === diagnosis.visibility || saving) return;
    setSaving(true);
    setError('');
    try {
      onUpdated(await updateDiagnosisVisibility(diagnosis.token, visibility));
    } catch (err) {
      setError(err.message);
    } finally {
      setSaving(false);
    }
  };

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(diagnosis.share_url);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setError('コピーできませんでした。URLを選択してコピーしてください。');
    }
  };

  const shareText = `${diagnosis.result?.subject?.name || 'アプリ'}をMitsukuruでAI診断しました`;
  const xUrl = `https://twitter.com/intent/tweet?text=${encodeURIComponent(shareText)}&url=${encodeURIComponent(diagnosis.share_url || '')}`;

  return (
    <section className={styles.panel} aria-labelledby="share-title">
      <h2 id="share-title" className={styles.title}>
        <Share2 size={18} aria-hidden="true" />
        公開設定
      </h2>
      <div className={styles.options} role="radiogroup" aria-label="公開設定">
        {OPTIONS.map(({ value, label, note, Icon }) => (
          <button
            key={value}
            type="button"
            role="radio"
            aria-checked={diagnosis.visibility === value}
            className={`${styles.option} ${diagnosis.visibility === value ? styles.selected : ''}`}
            onClick={() => change(value)}
            disabled={saving}
          >
            <Icon size={18} aria-hidden="true" />
            <span>
              <strong>{label}</strong>
              <small>{note}</small>
            </span>
          </button>
        ))}
      </div>

      {isPublic && diagnosis.share_url && (
        <div className={styles.share}>
          <label className={styles.label} htmlFor="share-url">共有用のURL</label>
          <div className={styles.urlRow}>
            <input id="share-url" className={styles.url} value={diagnosis.share_url} readOnly onFocus={(e) => e.target.select()} />
            <button type="button" className={styles.copyButton} onClick={copy}>
              {copied ? <Check size={16} aria-hidden="true" /> : <Copy size={16} aria-hidden="true" />}
              {copied ? 'コピーしました' : 'コピー'}
            </button>
          </div>
          <a className={styles.xLink} href={xUrl} target="_blank" rel="noopener noreferrer">Xでシェアする</a>
        </div>
      )}

      {error && <p className={styles.error} role="alert">{error}</p>}
    </section>
  );
};

DiagnosisShare.propTypes = {
  diagnosis: PropTypes.shape({
    token: PropTypes.string.isRequired,
    visibility: PropTypes.string,
    editable: PropTypes.bool,
    share_url: PropTypes.string,
    result: PropTypes.object,
  }).isRequired,
  isAuthenticated: PropTypes.bool.isRequired,
  onUpdated: PropTypes.func.isRequired,
};

export default DiagnosisShare;
