import './globals.css';
import Navbar from '@/components/Navbar';
import BreakingNewsTicker from '@/components/BreakingNewsTicker';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'Anime.AI 2027 | The AI-Native MyAnimeList Evolution & Polyglot Platform',
  description: 'Next-Gen anime intelligence platform featuring 24/7 live AI studio newsroom, Rust SIMD vector equalizer, character persona matching, and 1,250+ catalog.',
  keywords: ['MyAnimeList 2027', 'Anime Recommender', 'Next.js 16', 'vLLM', 'Rust', 'Go', 'Express', 'LangGraph'],
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en" suppressHydrationWarning>
      <body suppressHydrationWarning className="bg-[#080b11] text-slate-100 antialiased">
        <BreakingNewsTicker />
        <Navbar />
        <main>{children}</main>
        <footer className="border-t border-white/10 px-6 py-10 mt-20 bg-neutral-950/95 text-center text-slate-400 text-xs" suppressHydrationWarning>
          <div className="max-w-7xl mx-auto flex flex-col gap-3 items-center">
            <div className="flex gap-2 items-center flex-wrap justify-center">
              <span className="badge badge-nextjs">Next.js Latest (v16 Turbopack)</span>
              <span className="badge badge-go">Go 1.27</span>
              <span className="badge badge-express">Express (Node 22)</span>
              <span className="badge badge-rust">Rust 1.99</span>
              <span className="badge badge-python">Python 3.12</span>
            </div>
            <p className="text-slate-500 text-xs">
              © 2026 Hybrid Anime Intelligence Platform. Polyglot Microservices with PostgreSQL, MongoDB, Kafka & Tri-Cloud Architecture.
            </p>
          </div>
        </footer>
      </body>
    </html>
  );
}
