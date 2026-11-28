-- =============================================================================
-- Schéma SQL Supabase Personnel (Bring Your Own Cloud — 100% Gratuit)
-- Chaque utilisateur qui souhaite le mode "Cloud 24h/24" (pour que sa partenaire
-- puisse lui écrire à distance même quand son PC KDE est éteint) peut coller ce
-- script dans l'éditeur SQL de son propre projet Supabase (https://supabase.com),
-- puis renseigner son Project URL et sa clé Anon dans "Relier nos appareils".
-- =============================================================================

create extension if not exists "pgcrypto";

create table if not exists public.morning_messages (
    id uuid primary key default gen_random_uuid(),
    pairing_code text not null,
    body text not null,
    sender_note text not null default 'Un message d''elle, rien que pour toi.',
    scheduled_time text not null default '07:30',
    deliver_immediately boolean not null default true,
    created_at timestamptz not null default now()
);

create table if not exists public.album_photos (
    id uuid primary key default gen_random_uuid(),
    pairing_code text not null,
    caption text not null default 'Notre petit coin à nous.',
    image_url text not null,
    is_favorite boolean not null default false,
    created_at timestamptz not null default now()
);

create index if not exists idx_morning_messages_code on public.morning_messages(pairing_code, created_at desc);
create index if not exists idx_album_photos_code on public.album_photos(pairing_code, created_at desc);

alter table public.morning_messages enable row level security;
alter table public.album_photos enable row level security;

drop policy if exists "Accès public par code couple messages" on public.morning_messages;
create policy "Accès public par code couple messages"
    on public.morning_messages for all
    using (true)
    with check (true);

drop policy if exists "Accès public par code couple photos" on public.album_photos;
create policy "Accès public par code couple photos"
    on public.album_photos for all
    using (true)
    with check (true);
