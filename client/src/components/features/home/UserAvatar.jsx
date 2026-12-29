import PropTypes from 'prop-types';
import styles from './UserAvatar.module.scss';

const UserAvatar = ({ user }) =>
  user?.remote_avatar_url ? (
    <img src={user.remote_avatar_url} alt="" className={styles.avatar} loading="lazy" />
  ) : (
    <span aria-hidden="true" className={`${styles.avatar} ${styles.empty}`}>
      {(user?.name || '?').charAt(0)}
    </span>
  );

UserAvatar.propTypes = {
  user: PropTypes.shape({ name: PropTypes.string, remote_avatar_url: PropTypes.string }),
};

export default UserAvatar;
