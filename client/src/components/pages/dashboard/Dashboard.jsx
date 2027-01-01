import { useCallback, useEffect, useState } from 'react';
import PropTypes from 'prop-types';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { Check, JapaneseYen, Pencil, RefreshCw, Search, Star, Users } from 'lucide-react';
import useAuth from '@/hooks/useAuth';
import AppIcon from '@/components/features/home/AppIcon';
import { fetchDashboard } from '@/api/dashboardApi';
import { createDiagnosis } from '@/api/diagnosisApi';
import { genreLabel } from '@/constants/appGenres';
import { formatYen, formatNumber, formatChange, formatRelativeTime } from '@/utils/format';
import styles from './Dashboard.module.scss';

const TYPE_LABELS = { ios_app: 'iOS', web_service: 'Webサービス', other: 'その他' };

const monthNumber = (value) => (value ? Number(String(value).slice(5, 7)) : null);
const editMetricsPath = (postId) => `/post/${postId}?edit=product`;

const Change = ({ value }) =>
  value === null || value === undefined ? null : (
    <span className={value > 0 ? styles.good : undefined}>先月比 {formatChange(value)}</span>
  );

Change.propTypes = { value: PropTypes.number };

// 合計の数字。ひと目で何の数字か分かるように、アイコンと太字の項目名を付ける
const SummaryTile = ({ Icon, label, value, sub }) => (
  <div className={styles.tile}>
    <div className={styles.tileHead}>
      <span className={styles.tileIcon} aria-hidden="true">
        <Icon size={18} />
      </span>
      <span className={styles.tileLabel}>{label}</span>
      <span className={styles.tileNote}>合計</span>
    </div>
    <div className={`${styles.tileValue} ${value === '—' ? styles.tileEmpty : ''}`}>{value}</div>
    <div className={styles.tileSub}>{sub || '\u00a0'}</div>
  </div>
);

SummaryTile.propTypes = {
  Icon: PropTypes.elementType.isRequired,
  label: PropTypes.string.isRequired,
  value: PropTypes.string.isRequired,
  sub: PropTypes.node,
};

// 売上の推移（6か月）。今月を濃い色で出す
const RevenueBars = ({ history }) => {
  const max = Math.max(...history.map((h) => h.revenue || 0), 1);
  const label = history
    .map((h) => `${monthNumber(h.month)}月 ${h.revenue === null ? '未入力' : formatYen(h.revenue)}`)
    .join('、');
  return (
    <div className={styles.bars} role="img" aria-label={`売上の推移：${label}`}>
      {history.map((h, i) => (
        <div key={h.month} className={styles.barCol}>
          <div className={styles.barTrack}>
            <span
              className={`${styles.bar} ${i === history.length - 1 ? styles.barCurrent : ''}`}
              style={{ height: h.revenue ? `${Math.max((h.revenue / max) * 100, 5)}%` : '2px' }}
            />
          </div>
          <span className={styles.barMonth}>{monthNumber(h.month)}月</span>
        </div>
      ))}
    </div>
  );
};

RevenueBars.propTypes = { history: PropTypes.arrayOf(PropTypes.object).isRequired };

const Stat = ({ label, value, sub }) => (
  <div className={styles.stat}>
    <div className={styles.statLabel}>{label}</div>
    <div className={`${styles.statValue} ${value === '—' || value === '未入力' ? styles.statEmpty : ''}`}>{value}</div>
    <div className={styles.statSub}>{sub || '\u00a0'}</div>
  </div>
);

Stat.propTypes = { label: PropTypes.string.isRequired, value: PropTypes.string.isRequired, sub: PropTypes.node };

const ProductRow = ({ product, currentMonth, missing, diagnosing, onDiagnose }) => {
  const m = product.metrics;
  const oldMonth = m && m.month !== currentMonth ? `${monthNumber(m.month)}月の数字` : null;
  const reviews = (() => {
    if (product.product_type !== 'ios_app') return <Stat label="レビュー" value="—" sub="App Storeのみ" />;
    if (!product.reviews) return <Stat label="レビュー" value="—" sub="診断すると表示" />;
    return (
      <Stat
        label="レビュー"
        value={`${formatNumber(product.reviews.count)}件`}
        sub={product.reviews.average ? `★${product.reviews.average}` : null}
      />
    );
  })();
  const diagnosis = product.diagnosis;
  const meta = [TYPE_LABELS[product.product_type], genreLabel(product.genre)].filter(Boolean).join('・');

  return (
    <div className={styles.row}>
      <div className={styles.product}>
        <AppIcon name={product.title || ''} iconUrl={product.icon_url} seed={product.id} size={40} />
        <div className={styles.productName}>
          <Link to={`/post/${product.id}`}>{product.title}</Link>
          <div className={styles.meta}>{meta}</div>
        </div>
      </div>

      <RevenueBars history={product.revenue_history} />

      <div className={styles.stats}>
        <Stat
          label="月の売上"
          value={m?.revenue !== null && m?.revenue !== undefined ? formatYen(m.revenue) : '未入力'}
          sub={oldMonth || <Change value={m?.revenue_change} />}
        />
        <Stat
          label="ユーザー"
          value={m?.users_count !== null && m?.users_count !== undefined ? `${formatNumber(m.users_count)}人` : '未入力'}
          sub={oldMonth || <Change value={m?.users_change} />}
        />
        {reviews}
      </div>

      <div className={styles.next}>
        <div className={styles.nextLabel}>
          次にやること
          {diagnosis && <span>{formatRelativeTime(diagnosis.completed_at)}に診断</span>}
        </div>
        <p className={styles.nextText}>
          {!diagnosis && 'まだAI診断していません。診断すると、似たアプリと比べた改善点が分かります。'}
          {diagnosis?.stale && '前回の診断から1か月以上たっています。再診断で今の状態を確かめましょう。'}
          {diagnosis && !diagnosis.stale && (diagnosis.next_action || '大きな問題は見つかっていません。')}
        </p>
        <div className={styles.actions}>
          {product.can_diagnose ? (
            <button type="button" className={styles.action} onClick={() => onDiagnose(product.id)} disabled={diagnosing}>
              {diagnosis ? <RefreshCw size={14} aria-hidden="true" /> : <Search size={14} aria-hidden="true" />}
              {diagnosing ? '受付中...' : diagnosis ? '再診断' : 'AI診断する'}
            </button>
          ) : (
            <Link to={editMetricsPath(product.id)} className={styles.action}>
              <Search size={14} aria-hidden="true" />
              URLを登録して診断
            </Link>
          )}
          <Link to={editMetricsPath(product.id)} className={`${styles.action} ${missing ? styles.actionAttention : ''}`}>
            <Pencil size={14} aria-hidden="true" />
            今月の数字
          </Link>
        </div>
      </div>
    </div>
  );
};

ProductRow.propTypes = {
  product: PropTypes.object.isRequired,
  currentMonth: PropTypes.string.isRequired,
  missing: PropTypes.bool.isRequired,
  diagnosing: PropTypes.bool.isRequired,
  onDiagnose: PropTypes.func.isRequired,
};

const STATUS = {
  waiting: { label: '回答待ち', className: 'chipWaiting' },
  answered: { label: null, className: 'chipAnswered' },
  solved: { label: '解決済み', className: 'chipSolved' },
};

const ConsultationRow = ({ consultation }) => {
  const status = STATUS[consultation.status] || STATUS.waiting;
  return (
    <Link to={`/consultations/${consultation.id}`} className={styles.consultation}>
      <span className={`${styles.chip} ${styles[status.className]}`}>
        {consultation.status === 'solved' && <Check size={12} strokeWidth={3} aria-hidden="true" />}
        {status.label || `回答 ${consultation.answers_count}件`}
      </span>
      <span className={styles.consultationBody}>
        <span className={styles.consultationTitle}>{consultation.title}</span>
        {consultation.app_name && <span className={styles.meta}>{consultation.app_name}のAI診断結果について</span>}
      </span>
      <span className={styles.meta}>{formatRelativeTime(consultation.created_at)}</span>
    </Link>
  );
};

ConsultationRow.propTypes = { consultation: PropTypes.object.isRequired };

const Dashboard = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const { user } = useAuth();
  const [state, setState] = useState({ loading: true, data: null, error: null });
  const [diagnosingId, setDiagnosingId] = useState(null);
  const [actionError, setActionError] = useState('');

  // ダッシュボードは本人だけのページ。ほかの人のIDで開いたら自分のページに移る
  useEffect(() => {
    if (user?.id && id && String(user.id) !== String(id)) navigate(`/dashboard/${user.id}`, { replace: true });
  }, [user?.id, id, navigate]);

  const load = useCallback(async () => {
    setState((prev) => ({ ...prev, loading: true, error: null }));
    try {
      setState({ loading: false, data: await fetchDashboard(), error: null });
    } catch (error) {
      setState({ loading: false, data: null, error: error.message });
    }
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  const diagnose = async (postId) => {
    setDiagnosingId(postId);
    setActionError('');
    try {
      const diagnosis = await createDiagnosis({ postId });
      navigate(`/diagnosis/${diagnosis.token}`);
    } catch (error) {
      setActionError(error.message);
      setDiagnosingId(null);
    }
  };

  if (state.loading) {
    return (
      <div className={styles.page}>
        <div className={styles.skeleton} aria-hidden="true" />
        <p className={styles.visuallyHidden} role="status">読み込み中</p>
      </div>
    );
  }

  if (state.error) {
    return (
      <div className={styles.page}>
        <div className={styles.empty} role="alert">
          <p>{state.error}</p>
          <button type="button" className={styles.primary} onClick={load}>もう一度読み込む</button>
        </div>
      </div>
    );
  }

  const { month, totals, products, missing_metrics: missing, consultations } = state.data;
  const missingIds = new Set(missing.map((p) => p.id));
  // 今月分が入っていなければ、前の月の合計を出しているので「12月の売上」のように書く
  const totalsLabel = (name) => (totals.month === month ? `今月の${name}` : `${monthNumber(totals.month)}月の${name}`);
  const currentYear = String(month).slice(0, 4);

  return (
    <div className={styles.page}>
      <div className={styles.titleRow}>
        <h1 className={styles.title}>ダッシュボード</h1>
        <span className={styles.meta}>{currentYear}年{monthNumber(month)}月</span>
      </div>

      {missing.length > 0 && (
        <div className={styles.banner} role="status">
          <p>
            <strong>{missing.slice(0, 2).map((p) => p.title).join('、')}</strong>
            {missing.length > 2 && ` ほか${missing.length - 2}件`}
            の{monthNumber(month)}月の売上・ユーザー数がまだ入力されていません
          </p>
          <Link to={editMetricsPath(missing[0].id)} className={styles.primary}>入力する</Link>
        </div>
      )}

      <div className={styles.tiles}>
        <SummaryTile
          Icon={JapaneseYen}
          label={totalsLabel('売上')}
          value={totals.revenue === null ? '—' : formatYen(totals.revenue)}
          sub={<Change value={totals.revenue_change} />}
        />
        <SummaryTile
          Icon={Users}
          label={totalsLabel('ユーザー')}
          value={totals.users_count === null ? '—' : `${formatNumber(totals.users_count)}人`}
          sub={<Change value={totals.users_change} />}
        />
        <SummaryTile
          Icon={Star}
          label="レビュー"
          value={totals.reviews_count === null ? '—' : `${formatNumber(totals.reviews_count)}件`}
          sub={totals.rating_average ? `平均 ★${totals.rating_average}` : null}
        />
      </div>

      {actionError && <p className={styles.error} role="alert">{actionError}</p>}

      <section className={styles.card} aria-labelledby="my-products">
        <div className={styles.cardHead}>
          <h2 id="my-products" className={styles.cardTitle}>マイプロダクト</h2>
          <Link to="/posts/new" className={styles.textLink}>＋ プロダクトを投稿</Link>
        </div>
        {products.length === 0 ? (
          <div className={styles.emptyInCard}>
            <p>まだプロダクトを投稿していません</p>
            <Link to="/posts/new" className={styles.primary}>プロダクトを投稿する</Link>
          </div>
        ) : (
          <>
            <div className={styles.columns} aria-hidden="true">
              <span>プロダクト</span>
              <span>売上（6か月）</span>
              <span>いちばん新しい月の数字</span>
              <span>AI診断</span>
            </div>
            {products.map((product) => (
              <ProductRow
                key={product.id}
                product={product}
                currentMonth={month}
                missing={missingIds.has(product.id)}
                diagnosing={diagnosingId === product.id}
                onDiagnose={diagnose}
              />
            ))}
          </>
        )}
      </section>

      <section className={styles.card} aria-labelledby="my-consultations">
        <div className={`${styles.cardHead} ${styles.cardHeadBorder}`}>
          <h2 id="my-consultations" className={styles.cardTitle}>自分の相談</h2>
          <Link to="/home?tab=consultations" className={styles.textLink}>みんなの相談を見る</Link>
        </div>
        {consultations.length === 0 ? (
          <div className={styles.emptyInCard}>
            <p>まだ相談していません</p>
          </div>
        ) : (
          consultations.map((c) => <ConsultationRow key={c.id} consultation={c} />)
        )}
      </section>
    </div>
  );
};

export default Dashboard;
