-- ==============================================================================
-- 003_strict_uuid_and_interactivity.sql
-- COMPLETE RE-ARCHITECTURE: STRICT UUID ENFORCEMENT & INTERACTIVE DATABASE
-- Target: PostgreSQL 18.x on Neon Cloud (AWS us-east-1)
-- ==============================================================================

-- 1. Enable Required Extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";
CREATE EXTENSION IF NOT EXISTS "vector";

-- 2. Drop all previous legacy tables with CASCADE
DROP TABLE IF EXISTS public.anime_reviews CASCADE;
DROP TABLE IF EXISTS public.user_watchlists CASCADE;
DROP TABLE IF EXISTS public.anime_votes CASCADE;
DROP TABLE IF EXISTS public.user_character_matches CASCADE;
DROP TABLE IF EXISTS public.comment_votes CASCADE;
DROP TABLE IF EXISTS public.news_comments CASCADE;
DROP TABLE IF EXISTS public.news_votes CASCADE;
DROP TABLE IF EXISTS public.anime_news CASCADE;
DROP TABLE IF EXISTS public.character_cathartic_anime CASCADE;
DROP TABLE IF EXISTS public.character_traits CASCADE;
DROP TABLE IF EXISTS public.characters CASCADE;
DROP TABLE IF EXISTS public.anime_genres CASCADE;
DROP TABLE IF EXISTS public.animes CASCADE;
DROP TABLE IF EXISTS public.studios CASCADE;
DROP TABLE IF EXISTS public.genres CASCADE;

-- 3. Genres Lookup Table (UUID)
CREATE TABLE public.genres (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(64) UNIQUE NOT NULL,
    slug VARCHAR(64) UNIQUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Studios Lookup Table (UUID)
CREATE TABLE public.studios (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(128) UNIQUE NOT NULL,
    slug VARCHAR(128) UNIQUE NOT NULL,
    country VARCHAR(64) DEFAULT 'Japan',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. Master Anime Catalog (Strict UUID Primary Key + canonical mal_id)
CREATE TABLE public.animes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mal_id INT UNIQUE,
    title VARCHAR(512) NOT NULL,
    eng_title VARCHAR(512),
    synopsis TEXT,
    score NUMERIC(4, 2) DEFAULT 0.00,
    episodes INT DEFAULT 1,
    year INT,
    season VARCHAR(64),
    anime_type VARCHAR(32) DEFAULT 'TV',
    status VARCHAR(64) DEFAULT 'Finished Airing',
    members INT DEFAULT 0,
    ranked INT,
    popularity INT,
    studio_id UUID REFERENCES public.studios(id) ON DELETE SET NULL,
    studio_name VARCHAR(128),
    image_url VARCHAR(1024),
    embedding vector(4),
    likes INT DEFAULT 0,
    dislikes INT DEFAULT 0,
    search_vector tsvector GENERATED ALWAYS AS (
        to_tsvector('english', coalesce(title, '') || ' ' || coalesce(synopsis, ''))
    ) STORED,
    metadata JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. Anime-Genres Junction Table (UUID)
CREATE TABLE public.anime_genres (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anime_id UUID REFERENCES public.animes(id) ON DELETE CASCADE,
    genre_id UUID REFERENCES public.genres(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_anime_genre UNIQUE (anime_id, genre_id)
);

-- 7. Character Profiles (Strict UUID Primary Key + slug)
CREATE TABLE public.characters (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug VARCHAR(64) UNIQUE NOT NULL,
    name VARCHAR(128) NOT NULL,
    title VARCHAR(256),
    anime_title VARCHAR(256),
    mbti VARCHAR(16),
    quote TEXT,
    archetype VARCHAR(128),
    bio TEXT,
    struggle TEXT NOT NULL,
    struggle_keywords TEXT[],
    healing_philosophy TEXT NOT NULL,
    vector vector(4),
    avatar_gradient VARCHAR(128),
    badge_color VARCHAR(128),
    recommended_genres TEXT[],
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 8. Character Traits (UUID)
CREATE TABLE public.character_traits (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    character_id UUID REFERENCES public.characters(id) ON DELETE CASCADE,
    trait VARCHAR(128) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 9. Character Cathartic Prescriptions (UUID)
CREATE TABLE public.character_cathartic_anime (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    character_id UUID REFERENCES public.characters(id) ON DELETE CASCADE,
    anime_id UUID REFERENCES public.animes(id) ON DELETE SET NULL,
    title VARCHAR(256) NOT NULL,
    reason TEXT NOT NULL,
    score NUMERIC(4, 2),
    episodes INT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 10. 24/7 AI Anime Newsroom (UUID)
CREATE TABLE public.anime_news (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    source VARCHAR(128) DEFAULT 'Autonomous Studio Ingestion',
    source_url TEXT UNIQUE,
    studio_source VARCHAR(128),
    timestamp_str VARCHAR(64),
    category VARCHAR(64) DEFAULT 'Industry',
    hype_score INT DEFAULT 85,
    upvotes INT DEFAULT 0,
    downvotes INT DEFAULT 0,
    verified BOOLEAN DEFAULT TRUE,
    ai_summary_bullets JSONB DEFAULT '[]'::jsonb,
    character_reaction JSONB DEFAULT '{}'::jsonb,
    related_anime_id UUID REFERENCES public.animes(id) ON DELETE SET NULL,
    related_anime_title VARCHAR(256),
    likes INT DEFAULT 0,
    shares INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 11. Reddit-Style Threaded News Comments (UUID)
CREATE TABLE public.news_comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    news_id UUID REFERENCES public.anime_news(id) ON DELETE CASCADE,
    parent_id UUID REFERENCES public.news_comments(id) ON DELETE CASCADE,
    user_id VARCHAR(128) NOT NULL,
    user_name VARCHAR(128) NOT NULL,
    content TEXT NOT NULL,
    character_flair VARCHAR(128),
    avatar_gradient VARCHAR(128),
    upvotes INT DEFAULT 0,
    downvotes INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 12. News Voting Table (UUID)
CREATE TABLE public.news_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id VARCHAR(128) NOT NULL,
    news_id UUID REFERENCES public.anime_news(id) ON DELETE CASCADE,
    vote INT NOT NULL CHECK (vote IN (-1, 1)),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_user_news_vote UNIQUE (user_id, news_id)
);

-- 13. Comment Voting Table (UUID)
CREATE TABLE public.comment_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id VARCHAR(128) NOT NULL,
    comment_id UUID REFERENCES public.news_comments(id) ON DELETE CASCADE,
    vote INT NOT NULL CHECK (vote IN (-1, 1)),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_user_comment_vote UNIQUE (user_id, comment_id)
);

-- 14. User Character Struggle Matches (UUID)
CREATE TABLE public.user_character_matches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id VARCHAR(128) NOT NULL,
    character_id UUID REFERENCES public.characters(id) ON DELETE SET NULL,
    character_slug VARCHAR(64),
    character_name VARCHAR(128) NOT NULL,
    match_percentage NUMERIC(5, 2) NOT NULL,
    struggle_input TEXT NOT NULL,
    shared_struggles TEXT[],
    resonance_analysis TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 15. USER INTERACTIVE: Anime Votes (Likes & Dislikes) (UUID)
CREATE TABLE public.anime_votes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anime_id UUID REFERENCES public.animes(id) ON DELETE CASCADE,
    user_id VARCHAR(128) NOT NULL,
    vote INT NOT NULL CHECK (vote IN (-1, 1)),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_user_anime_vote UNIQUE (user_id, anime_id)
);

-- 16. USER INTERACTIVE: User Watchlists & Personal Scores (UUID)
CREATE TABLE public.user_watchlists (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anime_id UUID REFERENCES public.animes(id) ON DELETE CASCADE,
    user_id VARCHAR(128) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'plan_to_watch',
    user_score INT DEFAULT 0 CHECK (user_score >= 0 AND user_score <= 10),
    episodes_watched INT DEFAULT 0,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_user_anime_watchlist UNIQUE (user_id, anime_id)
);

-- 17. USER INTERACTIVE: Anime Community Reviews (UUID)
CREATE TABLE public.anime_reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    anime_id UUID REFERENCES public.animes(id) ON DELETE CASCADE,
    user_id VARCHAR(128) NOT NULL,
    user_name VARCHAR(128) NOT NULL,
    rating INT CHECK (rating >= 1 AND rating <= 10),
    review_title VARCHAR(256),
    review_body TEXT NOT NULL,
    upvotes INT DEFAULT 0,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==============================================================================
-- INDEXING FOR HIGH PERFORMANCE QUERYING
-- ==============================================================================

-- Full-Text Search GIN Index
CREATE INDEX idx_animes_search_vector ON public.animes USING GIN(search_vector);

-- Trigram Index for fuzzy title search
CREATE INDEX idx_animes_title_trgm ON public.animes USING GIN(title gin_trgm_ops);

-- pgvector HNSW Index for sub-millisecond semantic taste similarity
CREATE INDEX idx_animes_embedding_hnsw ON public.animes USING hnsw (embedding vector_cosine_ops) WITH (m = 16, ef_construction = 64);

-- B-Tree indexes for fast sorting and joins
CREATE INDEX idx_animes_mal_id ON public.animes(mal_id);
CREATE INDEX idx_animes_score ON public.animes(score DESC);
CREATE INDEX idx_animes_likes ON public.animes(likes DESC);
CREATE INDEX idx_animes_year ON public.animes(year DESC);
CREATE INDEX idx_animes_studio ON public.animes(studio_id);
CREATE INDEX idx_anime_genres_anime ON public.anime_genres(anime_id);
CREATE INDEX idx_anime_genres_genre ON public.anime_genres(genre_id);
CREATE INDEX idx_anime_votes_anime ON public.anime_votes(anime_id);
CREATE INDEX idx_anime_votes_user ON public.anime_votes(user_id);
CREATE INDEX idx_user_watchlists_user ON public.user_watchlists(user_id);
CREATE INDEX idx_user_watchlists_anime ON public.user_watchlists(anime_id);
CREATE INDEX idx_anime_reviews_anime ON public.anime_reviews(anime_id);
CREATE INDEX idx_news_created ON public.anime_news(created_at DESC);
CREATE INDEX idx_news_comments_news ON public.news_comments(news_id);
