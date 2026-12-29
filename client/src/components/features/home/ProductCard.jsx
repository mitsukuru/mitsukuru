import PropTypes from 'prop-types';
import { Link } from 'react-router-dom';
import { Heart, MessageSquare, Check, Smartphone, Globe, Box } from 'lucide-react';
import AppIcon from './AppIcon';
import UserAvatar from './UserAvatar';
import { genreLabel } from '@/constants/appGenres';
import { formatYen, formatNumber, formatChange, formatRelativeTime } from '@/utils/format';
import styles from './ProductCard.module.scss';

const TYPE_LABELS = { ios_app: 'iOS', web_service: 'Webサービス', other: 'その他' };
const TYPE_ICONS = { ios_app: Smartphone, web_service: Globe, other: Box };

const changeSub = (change) =>
  change === null || change === undefined ? null : { text: `先月比 ${formatChange(change)}`, good: change > 0 };

// 売上・ユーザー数・レビュー数のタイルに出す中身
const statsFor = ({ product_type: type, metrics = {}, reviews }) => {
  const revenue = (() => {
    if (metrics.revenue !== null && metrics.revenue !== undefined) {
      return {
        value: formatYen(metrics.revenue),
        sub: metrics.revenue_hidden ? { text: '自分だけに表示' } : changeSub(metrics.revenue_change),
      };
    }
    if (metrics.revenue_hidden) return { value: '非公開', empty: true };
    return { value: '—', empty: true, sub: { text: '未入力' } };
  })();

  const users =
    metrics.users_count !== null && metrics.users_count !== undefined
      ? { value: `${formatNumber(metrics.users_count)}人`, sub: changeSub(metrics.users_change) }
      : { value: '—', empty: true, sub: { text: '未入力' } };

  let review;
  if (type !== 'ios_app') review = { value: '—', empty: true, sub: { text: 'App Storeのみ' } };
  else if (reviews) review = { value: `${formatNumber(reviews.count)}件`, sub: reviews.average ? { text: `★${reviews.average}` } : null };
  else review = { value: '—', empty: true, sub: { text: '診断すると表示' } };

  return [
    { label: '月の売上', ...revenue, verified: metrics.verified },
    { label: 'ユーザー', ...users, verified: metrics.verified },
    { label: 'レビュー', ...review },
  ];
};

const Thumbnail = ({ product }) => {
  const TypeIcon = TYPE_ICONS[product.product_type] || Box;
  if (product.image_url && product.image_kind === 'upload') {
    return <img src={product.image_url} alt="" className={styles.thumbCover} loading="lazy" />;
  }
  if (product.image_url) {
    return <img src={product.image_url} alt="" className={styles.thumbScreenshot} loading="lazy" />;
  }
  return <TypeIcon size={36} strokeWidth={1.5} className={styles.thumbPlaceholder} aria-hidden="true" />;
};

Thumbnail.propTypes = { product: PropTypes.object.isRequired };

const ProductCard = ({ product }) => {
  const genre = genreLabel(product.genre);
  const meta = [TYPE_LABELS[product.product_type], genre].filter(Boolean).join('・');
  const highlight = product.highlight;

  return (
    <article className={styles.card}>
      <div className={styles.thumb}>
        <Thumbnail product={product} />
      </div>

      <div className={styles.body}>
        <div className={styles.head}>
          <AppIcon name={product.title || ''} iconUrl={product.icon_url} seed={product.id} />
          <div className={styles.nameBlock}>
            <Link to={`/posts/${product.id}`} className={styles.name}>
              {product.title}
            </Link>
            {meta && <div className={styles.meta}>{meta}</div>}
          </div>
          {highlight && (
            <span className={`${styles.chip} ${highlight.kind === 'revenue_up' ? styles.chipGood : ''}`}>
              {highlight.label}
            </span>
          )}
        </div>

        {product.description && <p className={styles.description}>{product.description}</p>}

        <dl className={styles.stats}>
          {statsFor(product).map((stat) => (
            <div key={stat.label} className={styles.stat}>
              <dt className={styles.statLabel}>{stat.label}</dt>
              <dd className={`${styles.statValue} ${stat.empty ? styles.statEmpty : ''}`}>
                {stat.value}
                {stat.verified && !stat.empty && (
                  <Check size={14} strokeWidth={3} className={styles.verified} aria-label="連携で確認済み" role="img" />
                )}
              </dd>
              <dd className={`${styles.statSub} ${stat.sub?.good ? styles.statSubGood : ''}`}>
                {stat.sub?.text || '\u00a0'}
              </dd>
            </div>
          ))}
        </dl>
      </div>

      <footer className={styles.footer}>
        <UserAvatar user={product.user} />
        <span className={styles.author}>
          {product.user?.name}・{formatRelativeTime(product.published_at)}
        </span>
        <span className={styles.count} aria-label={`リアクション ${product.reactions_count}件`}>
          <Heart size={16} aria-hidden="true" />
          {product.reactions_count}
        </span>
        <span className={styles.count} aria-label={`コメント ${product.comments_count}件`}>
          <MessageSquare size={16} aria-hidden="true" />
          {product.comments_count}
        </span>
      </footer>
    </article>
  );
};

ProductCard.propTypes = {
  product: PropTypes.shape({
    id: PropTypes.number.isRequired,
    title: PropTypes.string,
    description: PropTypes.string,
    product_type: PropTypes.string,
    genre: PropTypes.string,
    icon_url: PropTypes.string,
    image_url: PropTypes.string,
    image_kind: PropTypes.string,
    published_at: PropTypes.string,
    user: PropTypes.object,
    reactions_count: PropTypes.number,
    comments_count: PropTypes.number,
    metrics: PropTypes.object,
    reviews: PropTypes.object,
    highlight: PropTypes.shape({ kind: PropTypes.string, label: PropTypes.string }),
  }).isRequired,
};

export default ProductCard;
