import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Stethoscope, Smartphone, Globe } from 'lucide-react';
import { createDiagnosis } from '@/api/diagnosisApi';
import styles from './Diagnosis.module.scss';

// URLを貼るだけで使えるAI診断の入口
const DiagnosisNew = () => {
  const navigate = useNavigate();
  const [url, setUrl] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState('');

  const handleSubmit = async (e) => {
    e.preventDefault();
    setSubmitting(true);
    setError('');
    try {
      const diagnosis = await createDiagnosis({ url: url.trim() });
      navigate(`/diagnosis/${diagnosis.token}`);
    } catch (err) {
      setError(err.message);
      setSubmitting(false);
    }
  };

  return (
    <div className={styles.container}>
      <div className={styles.intro}>
        <h1 className={styles.pageTitle}>
          <Stethoscope size={28} />
          AIプロダクト診断
        </h1>
        <p className={styles.lead}>
          App StoreかWebサービスのURLを貼るだけで、公開データから「今いちばん効く改善」を3つ提案します。
        </p>
      </div>

      <form onSubmit={handleSubmit} className={styles.form}>
        <label htmlFor="diagnosis-url" className={styles.label}>診断するURL</label>
        <div className={styles.inputRow}>
          <input
            id="diagnosis-url"
            type="url"
            value={url}
            onChange={(e) => setUrl(e.target.value)}
            required
            placeholder="https://apps.apple.com/jp/app/… または https://example.com"
            className={styles.input}
          />
          <button type="submit" className={styles.primaryButton} disabled={submitting || !url.trim()}>
            {submitting ? '受付中...' : '診断する'}
          </button>
        </div>
        {error && <p className={styles.error} role="alert">{error}</p>}
      </form>

      <div className={styles.kinds}>
        <div className={styles.kindCard}>
          <Smartphone size={20} />
          <div>
            <h2>iOSアプリ</h2>
            <p>ストアの説明文、スクリーンショット、評価、更新の頻度、直近の低評価レビューを見ます。</p>
          </div>
        </div>
        <div className={styles.kindCard}>
          <Globe size={20} />
          <div>
            <h2>Webサービス</h2>
            <p>ファーストビューの伝え方、登録ボタン、料金の見せ方、表示速度、セキュリティの基本設定を見ます。</p>
          </div>
        </div>
      </div>

      <p className={styles.note}>
        ログインなしでは1時間に3回まで使えます。同じURLは24時間、前回の結果を表示します。
      </p>
    </div>
  );
};

export default DiagnosisNew;
