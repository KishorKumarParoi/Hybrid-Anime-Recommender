#!/usr/bin/env python3
"""
High-Performance Neon PostgreSQL Seeding Engine (Strict UUID Primary Keys)
Populates 17,367+ master anime records, normalized genres, animation studios,
22 character profiles, and newsroom entries into Neon Cloud.
"""

import os
import sys
import json
import time
import re
import logging
from typing import List, Dict, Any
from dotenv import load_dotenv
import psycopg2
from psycopg2.extras import execute_values, RealDictCursor

load_dotenv()

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
logger = logging.getLogger(__name__)

NEON_URL = (
    os.environ.get("DATABASE_URL")
    or os.environ.get("NEON_POSTGRESQL")
    or "postgresql://neondb_owner:npg_JKYCdFefmx62@ep-fragrant-cell-bc8thn5j-pooler.c-16.us-east-1.aws.neon.tech/neondb?sslmode=require"
)

if "channel_binding=require" in NEON_URL:
    NEON_URL = NEON_URL.replace("&channel_binding=require", "").replace("channel_binding=require&", "").replace("?channel_binding=require", "")


def slugify(text: str) -> str:
    text = re.sub(r"[^\w\s-]", "", text).strip().lower()
    return re.sub(r"[-\s]+", "-", text)


def populate_genres(conn, catalog: List[Dict[str, Any]]) -> Dict[str, str]:
    logger.info("Extracting and seeding genres with UUIDs...")
    all_genres = set()
    for a in catalog:
        for g in a.get("genres", []):
            g_clean = g.strip()
            if g_clean:
                all_genres.add(g_clean)

    records = [(g, slugify(g)) for g in sorted(all_genres)]
    insert_sql = """
        INSERT INTO public.genres (name, slug)
        VALUES %s
        ON CONFLICT (slug) DO UPDATE SET name = EXCLUDED.name
        RETURNING id::text, name;
    """
    with conn.cursor() as cur:
        execute_values(cur, insert_sql, records)
        rows = cur.fetchall()
    conn.commit()

    genre_map = {name.lower(): gid for gid, name in rows}
    logger.info(f"[✓] Seeded {len(genre_map)} genres with UUIDs.")
    return genre_map


def populate_studios(conn, catalog: List[Dict[str, Any]]) -> Dict[str, str]:
    logger.info("Extracting and seeding studios with UUIDs...")
    all_studios = set()
    for a in catalog:
        s = a.get("studio", "Independent Animation")
        if s and s.strip():
            all_studios.add(s.strip())

    records = [(s, slugify(s), "Japan") for s in sorted(all_studios)]
    insert_sql = """
        INSERT INTO public.studios (name, slug, country)
        VALUES %s
        ON CONFLICT (slug) DO UPDATE SET name = EXCLUDED.name
        RETURNING id::text, name;
    """
    with conn.cursor() as cur:
        execute_values(cur, insert_sql, records)
        rows = cur.fetchall()
    conn.commit()

    studio_map = {name: sid for sid, name in rows}
    logger.info(f"[✓] Seeded {len(studio_map)} studios with UUIDs.")
    return studio_map


def populate_animes_and_genres(conn, catalog: List[Dict[str, Any]], studio_map: Dict[str, str], genre_map: Dict[str, str]):
    total = len(catalog)
    logger.info(f"Batch-inserting {total:,} master anime records with UUIDs into Neon PostgreSQL...")

    BATCH_SIZE = 1500
    mal_to_uuid = {}

    insert_anime_sql = """
        INSERT INTO public.animes (
            mal_id, title, eng_title, synopsis, score, episodes, year, season,
            anime_type, status, members, ranked, popularity, studio_id, studio_name,
            embedding, likes, metadata
        )
        VALUES %s
        RETURNING id::text, mal_id;
    """

    for i in range(0, total, BATCH_SIZE):
        batch = catalog[i:i + BATCH_SIZE]
        records = []
        for a in batch:
            mal_id = int(a["id"])
            title = a.get("title", f"Anime #{mal_id}")
            eng_title = a.get("eng_title") or title
            synopsis = a.get("synopsis", "")
            score = float(a.get("score", 0.0))
            episodes = int(a.get("episodes", 1))
            year = int(a.get("year", 2024))
            season = a.get("season", "Spring 2024")
            atype = a.get("type", "TV")
            status = a.get("status", "Finished Airing")
            members = int(a.get("members", 0))
            ranked = int(a.get("ranked", mal_id))
            popularity = int(a.get("popularity", mal_id))
            studio_name = a.get("studio", "Independent Animation")
            studio_id = studio_map.get(studio_name)
            likes = int(a.get("likes", 0))

            vec = a.get("vector", [0.5, 0.5, 0.5, 0.5])
            vec_str = f"[{','.join(str(round(v, 4)) for v in vec)}]"

            metadata_json = json.dumps({
                "premiered": a.get("premiered", ""),
                "season": season,
                "status": status,
                "genres_list": a.get("genres", [])
            })

            records.append((
                mal_id, title, eng_title, synopsis, score, episodes, year, season,
                atype, status, members, ranked, popularity, studio_id, studio_name,
                vec_str, likes, metadata_json
            ))

        with conn.cursor() as cur:
            execute_values(cur, insert_anime_sql, records)
            returned = cur.fetchall()
            for uid, mid in returned:
                mal_to_uuid[mid] = uid
        conn.commit()
        logger.info(f"  Inserted {min(i + BATCH_SIZE, total):,}/{total:,} anime records...")

    logger.info(f"[✓] Completed insertion of {len(mal_to_uuid):,} animes with strict UUID primary keys!")

    # Now populate anime_genres junction table
    logger.info("Building and inserting anime_genres relationships with UUIDs...")
    junction_records = []
    for a in catalog:
        mid = int(a["id"])
        anime_uuid = mal_to_uuid.get(mid)
        if not anime_uuid:
            continue
        for g in a.get("genres", []):
            gid = genre_map.get(g.strip().lower())
            if gid:
                junction_records.append((anime_uuid, gid))

    junction_sql = """
        INSERT INTO public.anime_genres (anime_id, genre_id)
        VALUES %s
        ON CONFLICT (anime_id, genre_id) DO NOTHING;
    """

    for i in range(0, len(junction_records), 3000):
        chunk = junction_records[i:i + 3000]
        with conn.cursor() as cur:
            execute_values(cur, junction_sql, chunk)
        conn.commit()

    logger.info(f"[✓] Seeded {len(junction_records):,} anime_genres normalized UUID relationships.")
    return mal_to_uuid


def populate_characters(conn, char_file: str, mal_to_uuid: Dict[int, str]):
    logger.info("Seeding rich anime character profiles with UUIDs...")
    with open(char_file, "r", encoding="utf-8") as f:
        characters = json.load(f)

    char_records = []
    traits_records = []
    cathartic_records = []

    insert_char_sql = """
        INSERT INTO public.characters (
            slug, name, title, anime_title, mbti, quote, archetype,
            bio, struggle, struggle_keywords, healing_philosophy,
            vector, avatar_gradient, badge_color, recommended_genres
        )
        VALUES %s
        RETURNING id::text, slug;
    """

    for ch in characters:
        slug = ch["id"]
        name = ch["name"]
        title = ch.get("title", "")
        anime = ch.get("anime", "")
        mbti = ch.get("mbti", "")
        quote = ch.get("quote", "")
        archetype = ch.get("archetype", "")
        bio = ch.get("bio", "")
        struggle = ch.get("struggle", "")
        struggle_keywords = ch.get("struggle_keywords", [])
        healing_philosophy = ch.get("healing_philosophy", "")
        vec = ch.get("vector", [0.5, 0.5, 0.5, 0.5])
        vec_str = f"[{','.join(str(round(v, 4)) for v in vec)}]"
        avatar_gradient = ch.get("avatar_gradient", "")
        badge_color = ch.get("badge_color", "")
        recommended_genres = ch.get("recommended_genres", [])

        char_records.append((
            slug, name, title, anime, mbti, quote, archetype,
            bio, struggle, struggle_keywords, healing_philosophy,
            vec_str, avatar_gradient, badge_color, recommended_genres
        ))

    with conn.cursor() as cur:
        execute_values(cur, insert_char_sql, char_records)
        rows = cur.fetchall()
        char_slug_to_uuid = {slug: uid for uid, slug in rows}
    conn.commit()

    # Insert traits and cathartic prescriptions
    for ch in characters:
        char_uuid = char_slug_to_uuid.get(ch["id"])
        if not char_uuid:
            continue

        for trait in ch.get("traits", []):
            traits_records.append((char_uuid, trait))

        for ca in ch.get("cathartic_anime", []):
            title = ca.get("title", "")
            reason = ca.get("reason", "")
            score = float(ca.get("score", 0.0))
            episodes = int(ca.get("episodes", 1))
            cathartic_records.append((char_uuid, None, title, reason, score, episodes))

    if traits_records:
        with conn.cursor() as cur:
            execute_values(cur, "INSERT INTO public.character_traits (character_id, trait) VALUES %s;", traits_records)
        conn.commit()

    if cathartic_records:
        with conn.cursor() as cur:
            execute_values(cur, "INSERT INTO public.character_cathartic_anime (character_id, anime_id, title, reason, score, episodes) VALUES %s;", cathartic_records)
        conn.commit()

    logger.info(f"[✓] Seeded {len(char_records)} character profiles with UUIDs, {len(traits_records)} traits, and {len(cathartic_records)} cathartic prescriptions.")


def main():
    t0 = time.time()
    logger.info("Starting complete Neon PostgreSQL UUID repopulation from scratch...")

    conn = psycopg2.connect(NEON_URL)

    # 1. Load full anime catalog
    catalog_path = os.path.join(os.path.dirname(__file__), "..", "data", "anime_catalog_full.json")
    with open(catalog_path, "r", encoding="utf-8") as f:
        catalog = json.load(f)
    logger.info(f"Loaded {len(catalog):,} anime catalog records from {catalog_path}")

    # 2. Seed genres
    genre_map = populate_genres(conn, catalog)

    # 3. Seed studios
    studio_map = populate_studios(conn, catalog)

    # 4. Seed animes and junction
    mal_to_uuid = populate_animes_and_genres(conn, catalog, studio_map, genre_map)

    # 5. Seed character profiles
    char_file = os.path.join(os.path.dirname(__file__), "..", "data", "anime_characters.json")
    populate_characters(conn, char_file, mal_to_uuid)

    conn.close()

    # 6. Seed anime news crawler with UUIDs
    try:
        from src.crawler.news_crawler import crawl_and_sync_all_news
        crawled_count = crawl_and_sync_all_news()
        logger.info(f"[✓] Synced {crawled_count} news articles into Neon DB with UUIDs.")
    except Exception as e:
        logger.error(f"Error crawling news: {e}")

    t1 = time.time()
    logger.info(f"[✓] ALL DATA REPOPULATED SUCCESSFULLY IN {t1 - t0:.2f} SECONDS!")


if __name__ == "__main__":
    main()
