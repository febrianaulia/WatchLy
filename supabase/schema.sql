-- WatchLy Cross-Device Sync Schema for Supabase Postgres
-- Links each user's email account to their TMDB Read Access Token, Continue Watching, My List, and Likes.

create table if not exists public.watchly_profiles (
    user_id uuid primary key references auth.users (id) on delete cascade,
    email text,
    tmdb_token text,
    updated_at timestamptz not null default now()
);

create table if not exists public.watchly_progress (
    user_id uuid not null references auth.users (id) on delete cascade,
    media_key text not null,
    item_json jsonb,
    season integer not null default 1,
    episode integer not null default 1,
    episode_title text,
    progress double precision not null default 0.12,
    watched_seconds double precision,
    duration_seconds double precision,
    last_watched timestamptz not null default now(),
    is_deleted boolean not null default false,
    primary key (user_id, media_key)
);

create index if not exists watchly_progress_user_recent_idx
    on public.watchly_progress (user_id, last_watched desc);

create table if not exists public.watchly_library (
    user_id uuid not null references auth.users (id) on delete cascade,
    media_key text not null,
    list_type text not null check (list_type in ('my_list', 'liked')),
    item_json jsonb,
    updated_at timestamptz not null default now(),
    is_deleted boolean not null default false,
    primary key (user_id, media_key, list_type)
);

create index if not exists watchly_library_user_list_idx
    on public.watchly_library (user_id, list_type, updated_at desc);

-- Explicit Data API privileges: authenticated users only, no anon/public access.
revoke all on table public.watchly_profiles from anon, public;
revoke all on table public.watchly_progress from anon, public;
revoke all on table public.watchly_library from anon, public;

grant select, insert, update, delete on table public.watchly_profiles to authenticated;
grant select, insert, update, delete on table public.watchly_progress to authenticated;
grant select, insert, update, delete on table public.watchly_library to authenticated;

-- Strict Row-Level Security with InitPlan caching: each authenticated user accesses only their own rows.
alter table public.watchly_profiles enable row level security;
alter table public.watchly_progress enable row level security;
alter table public.watchly_library enable row level security;

drop policy if exists "Users manage own WatchLy profile" on public.watchly_profiles;
create policy "Users manage own WatchLy profile"
    on public.watchly_profiles
    for all
    to authenticated
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own WatchLy watch progress" on public.watchly_progress;
create policy "Users manage own WatchLy watch progress"
    on public.watchly_progress
    for all
    to authenticated
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own WatchLy library" on public.watchly_library;
create policy "Users manage own WatchLy library"
    on public.watchly_library
    for all
    to authenticated
    using ((select auth.uid()) = user_id)
    with check ((select auth.uid()) = user_id);
