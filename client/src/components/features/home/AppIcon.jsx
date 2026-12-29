import PropTypes from 'prop-types';
import styles from './AppIcon.module.scss';

const COLORS = ['#2f7d62', '#6d5bd0', '#d97706', '#0e7490', '#b45309', '#1d4ed8', '#be185d', '#4d7c0f'];

// App Storeのアイコンがあればそれを、なければ名前の1文字目を色つきの四角で出す
const AppIcon = ({ name = '', iconUrl = null, seed = 0, size = 36 }) => {
  const style = { width: size, height: size, borderRadius: Math.round(size / 4) };
  if (iconUrl) {
    return <img src={iconUrl} alt="" className={styles.icon} style={style} loading="lazy" />;
  }
  return (
    <span
      aria-hidden="true"
      className={styles.fallback}
      style={{ ...style, background: COLORS[Math.abs(seed) % COLORS.length], fontSize: Math.round(size * 0.45) }}
    >
      {name.trim().charAt(0)}
    </span>
  );
};

AppIcon.propTypes = {
  name: PropTypes.string,
  iconUrl: PropTypes.string,
  seed: PropTypes.number,
  size: PropTypes.number,
};

export default AppIcon;
