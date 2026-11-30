import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
} from 'react';
import { api, UNAUTHORIZED_EVENT } from './api';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [booting, setBooting] = useState(true);
  const [bootError, setBootError] = useState('');

  const reload = useCallback(async () => {
    setBooting(true);
    setBootError('');
    try {
      const data = await api.me();
      setUser(data?.user || null);
    } catch (error) {
      if (error?.status === 401 || error?.status === 403) {
        setUser(null);
      } else {
        setBootError(error?.message || 'Could not check your session.');
      }
    } finally {
      setBooting(false);
    }
  }, []);

  useEffect(() => {
    reload();
  }, [reload]);

  useEffect(() => {
    const handleUnauthorized = () => setUser(null);
    window.addEventListener(UNAUTHORIZED_EVENT, handleUnauthorized);
    return () => window.removeEventListener(UNAUTHORIZED_EVENT, handleUnauthorized);
  }, []);

  const signIn = useCallback(async (username, password) => {
    const data = await api.login(username, password);
    setUser(data?.user || null);
    return data?.user;
  }, []);

  const signOut = useCallback(async () => {
    try {
      await api.logout();
    } catch {
      // The local session is cleared even if the server cannot be reached.
    }
    setUser(null);
  }, []);

  const refreshUser = useCallback(async () => {
    const data = await api.me();
    setUser(data?.user || null);
    return data?.user;
  }, []);

  const value = useMemo(
    () => ({ user, booting, bootError, reload, signIn, signOut, refreshUser }),
    [user, booting, bootError, reload, signIn, signOut, refreshUser],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (!context) throw new Error('useAuth must be used inside AuthProvider.');
  return context;
}
