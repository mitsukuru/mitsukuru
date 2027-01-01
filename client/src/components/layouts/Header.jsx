import '@/App.css';
import styles from './Header.module.scss';
import logo from '@/assets/mitsukuru-removebg-preview.png';
import { useEffect, useRef, useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { Home, Stethoscope, SquarePen, User } from 'lucide-react';
import Notification from '@/components/features/Notification';
import useAuth from '@/hooks/useAuth';

// 上部メニュー（ホーム・AI診断）。通知は最後に並べる。相談はユーザーアイコンのメニューにある。
const NAV_ITEMS = [
  { key: 'home', label: 'ホーム', to: '/home', Icon: Home },
  { key: 'diagnosis', label: 'AI診断', to: '/diagnosis', Icon: Stethoscope },
];

// 今いるページに当たるメニュー
const currentNavKey = ({ pathname }) => {
  if (pathname.startsWith('/diagnosis')) return 'diagnosis';
  if (pathname === '/home') return 'home';
  return null;
};

// ユーザーアイコンを押すと開くメニュー。外側のクリックか Esc で閉じる。
const useDropdown = () => {
  const [open, setOpen] = useState(false);
  const containerRef = useRef(null);
  const buttonRef = useRef(null);

  useEffect(() => {
    if (!open) return undefined;
    const onPointerDown = (event) => {
      if (containerRef.current && !containerRef.current.contains(event.target)) setOpen(false);
    };
    const onKeyDown = (event) => {
      if (event.key === 'Escape') {
        setOpen(false);
        buttonRef.current?.focus();
      }
    };
    document.addEventListener('mousedown', onPointerDown);
    document.addEventListener('keydown', onKeyDown);
    return () => {
      document.removeEventListener('mousedown', onPointerDown);
      document.removeEventListener('keydown', onKeyDown);
    };
  }, [open]);

  return { open, setOpen, containerRef, buttonRef };
};

const Header = () => {
  const { user, isAuthenticated, loading, logout } = useAuth();
  const location = useLocation();
  const current = currentNavKey(location);
  const userMenu = useDropdown();
  const { setOpen: setUserMenuOpen } = userMenu;

  // ページを移ったらメニューを閉じる
  useEffect(() => {
    setUserMenuOpen(false);
  }, [location.pathname, location.search, setUserMenuOpen]);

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
              <li className={styles.userProfile} ref={userMenu.containerRef}>
                <button
                  ref={userMenu.buttonRef}
                  type="button"
                  className={styles.avatarButton}
                  aria-label={`${user.name}のメニュー`}
                  aria-expanded={userMenu.open}
                  aria-controls="header-user-menu"
                  onClick={() => userMenu.setOpen((prev) => !prev)}
                >
                  {user.remote_avatar_url ? (
                    <img src={user.remote_avatar_url} alt="" className={styles.avatarIcon} />
                  ) : (
                    <User className={styles.avatarIcon} aria-hidden="true" />
                  )}
                </button>
                <div
                  id="header-user-menu"
                  className={`${styles.userDropdown} ${userMenu.open ? styles.userDropdownOpen : ''}`}
                >
                  <Link to={`/dashboard/${user.id}`}>ダッシュボード</Link>
                  <Link to="/home?tab=consultations">相談</Link>
                  <Link to="/settings">設定</Link>
                  <button type="button" onClick={logout} className={styles.logoutButton}>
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
