import PropTypes from 'prop-types';
import { Link } from 'react-router-dom';
import { Check } from 'lucide-react';
import AppIcon from './AppIcon';
import UserAvatar from './UserAvatar';
import { genreLabel } from '@/constants/appGenres';
import { formatNumber, formatRelativeTime } from '@/utils/format';
import styles from './ConsultationCard.module.scss';

// 「同じジャンル・同じ規模より」→「似たアプリより」。カードでは比べる相手をひと言で言う。
const plainHeadline = (headline) => (headline || '').replace(/同じジャンル(・同じ規模)?/, '似たアプリ');

const formatValue = ({ key, unit }, value) => {
  const rounded = Number.isInteger(value) ? value : Math.round(value * 10) / 10;
  if (key === 'days_since_update') return `${formatNumber(Math.round(rounded))}日前`;
  return `${formatNumber(rounded)}${unit || ''}`;
};

const peersNote = ({ genre, scope, peer_count: count }) => {
  const label = genreLabel(genre) || '同じジャンル';
  const group = scope === 'same_genre_and_scale' ? `${label}で規模が近い${count}件` : `${label}の${count}件`;
  return `似たアプリ＝${group}の真ん中の値`;
};

const Comparison = ({ appName, comparison }) => {
  const max = Math.max(comparison.mine, comparison.median, 1);
  const width = (value) => `${Math.max((value / max) * 100, 4)}%`;
  return (
    <div className={styles.bars}>
      <div className={styles.barRow}>
        <span className={`${styles.barLabel} ${styles.barLabelMine}`}>{appName}</span>
        <span className={styles.barTrack}>
          <span className={styles.barMine} style={{ width: width(comparison.mine) }} />
        </span>
        <strong className={styles.barValue}>{formatValue(comparison, comparison.mine)}</strong>
      </div>
      <div className={styles.barRow}>
        <span className={styles.barLabel}>似たアプリ</span>
        <span className={styles.barTrack}>
          <span className={styles.barPeer} style={{ width: width(comparison.median) }} />
        </span>
        <span className={styles.barValue}>{formatValue(comparison, comparison.median)}</span>
      </div>
    </div>
  );
};

Comparison.propTypes = { appName: PropTypes.string.isRequired, comparison: PropTypes.object.isRequired };

const Status = ({ consultation }) => {
  if (consultation.status === 'solved') {
    return (
      <span className={`${styles.chip} ${styles.chipSolved}`}>
        <Check size={12} strokeWidth={3} aria-hidden="true" />
        解決済み
      </span>
    );
  }
  if (consultation.status === 'waiting') return <span className={`${styles.chip} ${styles.chipWaiting}`}>回答待ち</span>;
  return <span>回答 {consultation.answers_count}</span>;
};

Status.propTypes = { consultation: PropTypes.object.isRequired };

const ConsultationCard = ({ consultation }) => {
  const context = consultation.context || {};
  const appName = context.app_name || 'アプリ';
  const comparison = context.comparison;
  const href = `/consultations/${consultation.id}`;
  const label = comparison
    ? `${appName}のAI診断結果：${plainHeadline(context.headline)}。${appName}は${formatValue(comparison, comparison.mine)}、似たアプリは${formatValue(comparison, comparison.median)}`
    : undefined;

  return (
    <article className={styles.card}>
      <div className={styles.result} role={label ? 'img' : undefined} aria-label={label}>
        <div className={styles.resultHead}>
          <AppIcon name={appName} iconUrl={context.icon_url} seed={consultation.id} size={18} />
          <span>
            <strong className={styles.appName}>{appName}</strong>のAI診断結果
          </span>
        </div>
        {context.headline && <p className={styles.headline}>{plainHeadline(context.headline)}</p>}
        {comparison && (
          <>
            <Comparison appName={appName} comparison={comparison} />
            <p className={styles.note}>{peersNote(comparison)}</p>
          </>
        )}
      </div>

      <div className={styles.body}>
        <span className={styles.label}>この結果についての相談</span>
        <Link to={href} className={styles.title}>
          {consultation.title}
        </Link>
      </div>

      <footer className={styles.footer}>
        <UserAvatar user={consultation.user} />
        <span className={styles.author}>
          {consultation.user?.name}・{formatRelativeTime(consultation.created_at)}
        </span>
        <Status consultation={consultation} />
        <Link to={href} className={styles.action} tabIndex={-1} aria-hidden="true">
          {consultation.status === 'solved' ? '回答を見る' : '回答する'}
        </Link>
      </footer>
    </article>
  );
};

ConsultationCard.propTypes = {
  consultation: PropTypes.shape({
    id: PropTypes.number.isRequired,
    title: PropTypes.string,
    status: PropTypes.oneOf(['waiting', 'answered', 'solved']),
    answers_count: PropTypes.number,
    created_at: PropTypes.string,
    user: PropTypes.object,
    context: PropTypes.object,
  }).isRequired,
};

export default ConsultationCard;
