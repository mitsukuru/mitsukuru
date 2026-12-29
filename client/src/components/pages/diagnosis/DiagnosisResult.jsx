import { useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';
import { fetchDiagnosis } from '@/api/diagnosisApi';
import DiagnosisReport from '@/components/features/DiagnosisReport';
import DiagnosisShare from '@/components/features/DiagnosisShare';
import useAuth from '@/hooks/useAuth';
import styles from './Diagnosis.module.scss';

const POLL_INTERVAL_MS = 2000;
const MAX_POLLS = 60; // 約2分

// 診断結果ページ。診断が終わるまで数秒ごとに状態を確認する。
const DiagnosisResult = () => {
  const { token } = useParams();
  const [diagnosis, setDiagnosis] = useState(null);
  const [error, setError] = useState('');
  const [timedOut, setTimedOut] = useState(false);
  const { isAuthenticated } = useAuth();

  // 公開していない結果は検索エンジンに載せない
  const isPublic = diagnosis?.visibility === 'public';
  useEffect(() => {
    if (isPublic) return undefined;
    const meta = document.createElement('meta');
    meta.name = 'robots';
    meta.content = 'noindex';
    document.head.appendChild(meta);
    return () => meta.remove();
  }, [isPublic]);

  useEffect(() => {
    let cancelled = false;
    let timer = null;
    let polls = 0;

    const load = async () => {
      try {
        const data = await fetchDiagnosis(token);
        if (cancelled) return;
        setDiagnosis(data);
        if (data.status === 'pending' || data.status === 'running') {
          polls += 1;
          if (polls >= MAX_POLLS) {
            setTimedOut(true);
          } else {
            timer = setTimeout(load, POLL_INTERVAL_MS);
          }
        }
      } catch (err) {
        if (!cancelled) setError(err.message);
      }
    };

    load();
    return () => {
      cancelled = true;
      if (timer) clearTimeout(timer);
    };
  }, [token]);

  if (error) {
    return (
      <div className={styles.container}>
        <p className={styles.error} role="alert">{error}</p>
        <Link to="/diagnosis" className={styles.textLink}>別のURLを診断する</Link>
      </div>
    );
  }

  if (!diagnosis || diagnosis.status === 'pending' || diagnosis.status === 'running') {
    return (
      <div className={styles.container}>
        <div className={styles.progress} role="status" aria-live="polite">
          <div className={styles.spinner} />
          <h2>{timedOut ? '診断に時間がかかっています' : '診断しています…'}</h2>
          <p>
            {timedOut
              ? 'しばらくしてからこのページを開き直してください。'
              : '公開データを集めて、改善点を探しています。通常は数十秒ほどで終わります。'}
          </p>
        </div>
      </div>
    );
  }

  if (diagnosis.status === 'failed') {
    return (
      <div className={styles.container}>
        <div className={styles.failed} role="alert">
          <h2>診断できませんでした</h2>
          <p>{diagnosis.error_message}</p>
        </div>
        <Link to="/diagnosis" className={styles.textLink}>URLを確認してもう一度診断する</Link>
      </div>
    );
  }

  return (
    <div className={styles.container}>
      <DiagnosisReport diagnosis={diagnosis} />
      <DiagnosisShare diagnosis={diagnosis} isAuthenticated={isAuthenticated} onUpdated={setDiagnosis} />
      <Link to="/diagnosis" className={styles.textLink}>別のURLを診断する</Link>
    </div>
  );
};

export default DiagnosisResult;
