import '@/App.css';
import styles from './Header.module.scss';
import logo from '@/assets/mitsukuru-removebg-preview.png';
import { Link, useLocation } from 'react-router-dom';
import { Home, Search, MessageSquare, SquarePen, User } from 'lucide-react';
import Notification from '@/components/features/Notification';
import useAuth from '@/hooks/useAuth';

// 上部メニュー（ホーム・AI診断・相談）。通知は最後に並べる。
const NAV_ITEMS = [
  { key: 'home', label: 'ホーム', to: '/home', Icon: Home },
  { key: 'diagnosis', label: 'AI診断', to: '/diagnosis', Icon: Search },
  { key: 'consultations', label: '相談', to: '/home?tab=consultations', Icon: MessageSquare },
];

// 今いるページに当たるメニュー
const currentNavKey = ({ pathname, search }) => {
  if (pathname.startsWith('/diagnosis')) return 'diagnosis';
  if (pathname === '/home') {
    return new URLSearchParams(search).get('tab') === 'consultations' ? 'consultations' : 'home';
  }
  return null;
};

const Header = () => {
  const { user, isAuthenticated, loading, logout } = useAuth();
  const location = useLocation();
  const current = currentNavKey(location);

  if (loading) {
    return (
      <div className="header">
        <a href='/'><img src={logo} alt="ミツクルロゴ" className='logo' /></a>
        <div className='menu'>
          <ul>
            <li>読み込み中...</li>
          </ul>
        </div>
      </div>
    );
  }

  const loggedIn = isAuthenticated && user;

  return (
    <div className="header">
      <div className={styles.left}>
        <Link to={loggedIn ? '/home' : '/'}><img src={logo} alt="ミツクル" className='logo' /></Link>
        {loggedIn && (
          <nav aria-label="メインメニュー" className={styles.nav}>
            {NAV_ITEMS.map(({ key, label, to, Icon }) => (
              <Link
                key={key}
                to={to}
                className={`${styles.navItem} ${current === key ? styles.navItemCurrent : ''}`}
                aria-current={current === key ? 'page' : undefined}
              >
                <Icon size={18} aria-hidden="true" />
                <span className={styles.navLabel}>{label}</span>
              </Link>
            ))}
            <Notification
              triggerClassName={styles.navItem}
              labelClassName={styles.navLabel}
            />
          </nav>
        )}
      </div>

      <div className='menu'>
        <ul>
          {loggedIn ? (
            <>
              <li>
                <Link to='/posts/new' className={styles.postButton}>
                  <SquarePen size={16} aria-hidden="true" />
                  <span className={styles.postLabel}>投稿する</span>
                </Link>
              </li>
              <li className={styles.userProfile}>
                {user.remote_avatar_url ? (
                  <img
                    src={user.remote_avatar_url}
                    alt={`${user.name}のアバター`}
                    className={styles.avatarIcon}
                    title={user.name}
                  />
                ) : (
                  <User className={styles.avatarIcon} title={user.name} />
                )}
                <div className={styles.userDropdown}>
                  <Link to={`/dashboard/${user.id}`}>ダッシュボード</Link>
                  <Link to="/settings">設定</Link>
                  <button onClick={logout} className={styles.logoutButton}>
                    ログアウト
                  </button>
                </div>
              </li>
            </>
          ) : (
            <>
              <li><Link to="/diagnosis">AI診断</Link></li>
              <li><Link to="/sign_in">ログイン</Link></li>
            </>
          )}
        </ul>
      </div>
    </div>
  );
};

export default Header;
