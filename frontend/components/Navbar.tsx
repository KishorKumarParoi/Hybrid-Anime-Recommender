'use client';

import React, { useState, useEffect } from 'react';
import Link from 'next/link';

export default function Navbar() {
  const [user, setUser] = useState<{ username: string; roles: string[] } | null>(null);
  const [mounted, setMounted] = useState(false);

  useEffect(() => {
    setMounted(true);
    const checkAuth = () => {
      const storedUser = localStorage.getItem('anime_auth_user');
      if (storedUser) {
        try {
          setUser(JSON.parse(storedUser));
        } catch {
          setUser(null);
        }
      } else {
        setUser(null);
      }
    };

    checkAuth();
    window.addEventListener('storage', checkAuth);
    window.addEventListener('auth-change', checkAuth);
    return () => {
      window.removeEventListener('storage', checkAuth);
      window.removeEventListener('auth-change', checkAuth);
    };
  }, []);

  const handleSignOut = () => {
    localStorage.removeItem('anime_auth_token');
    localStorage.removeItem('anime_auth_user');
    setUser(null);
    window.dispatchEvent(new Event('auth-change'));
  };

  return (
    <header className="glass-nav sticky top-0 z-50 w-full" suppressHydrationWarning>
      <div className="max-w-7xl mx-auto px-6 py-3.5 flex items-center justify-between" suppressHydrationWarning>
        
        {/* Brand */}
        <Link href="/" className="no-underline flex items-center gap-3">
          <div className="w-[38px] h-[38px] rounded-[10px] bg-gradient-to-br from-indigo-500 to-pink-500 flex items-center justify-center text-lg font-bold text-white shadow-[0_0_15px_rgba(99,102,241,0.4)]">
            ⚡
          </div>
          <div>
            <div className="text-[1.15rem] font-extrabold tracking-[-0.02em] text-white">
              ANIME<span className="text-indigo-500">.AI</span>
            </div>
            <div className="text-[0.7rem] text-slate-400 tracking-[0.05em] uppercase">
              Polyglot Microservices
            </div>
          </div>
        </Link>

        {/* Navigation Links */}
        <nav className="hidden md:flex items-center gap-7">
          <Link href="/#recommendations" className="text-slate-300 hover:text-white no-underline text-sm font-medium transition-colors">
            Hybrid Recommender
          </Link>
          <Link href="/#dossiers" className="text-slate-300 hover:text-white no-underline text-sm font-medium transition-colors">
            Agent Research
          </Link>
          <Link href="/#community" className="text-slate-300 hover:text-white no-underline text-sm font-medium transition-colors">
            Live Stream
          </Link>
          <Link href="/#microservices" className="text-slate-300 hover:text-white no-underline text-sm font-medium transition-colors">
            Architecture
          </Link>
        </nav>

        {/* Auth State & Buttons */}
        <div className="flex items-center gap-3" suppressHydrationWarning>
          {mounted && user ? (
            <div className="flex items-center gap-3">
              <div className="flex flex-col items-end">
                <span className="text-sm font-semibold text-white">
                  {user.username}
                </span>
                <span className="text-[0.7rem] text-indigo-400 uppercase font-bold">
                  {user.roles?.[0] || 'viewer'}
                </span>
              </div>
              <button
                onClick={handleSignOut}
                className="btn-secondary px-3.5 py-1.5 text-xs font-medium"
              >
                Sign Out
              </button>
            </div>
          ) : (
            <div className="flex items-center gap-2.5">
              <Link href="/signin" className="btn-secondary px-4 py-2 text-xs font-semibold">
                Sign In
              </Link>
              <Link href="/signup" className="btn-primary px-4 py-2 text-xs font-semibold">
                Sign Up
              </Link>
            </div>
          )}
        </div>

      </div>
    </header>
  );
}
