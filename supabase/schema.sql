-- =============================================================================
-- Schéma Supabase sécurisé pour « Toi & moi · Notre petit univers »
-- Architecture hybride Tailscale + Supabase (Boîte aux lettres Cloud 24h/24) :
--   * PC allumé  : connexion directe ultra-rapide via Tailscale Funnel HTTPS
--   * PC éteint  : bascule automatique vers l'Edge Function `companion-api`
--   * Au réveil  : le démon `babe-kde-syncd` vide la boîte aux lettres Supabase
--
-- Sécurité :
--   * RLS activé sur toutes les tables, SANS aucune policy publique
--     -> la clé publishable ne peut rien lire ni écrire directement.
--   * L'app Android / PWA passe par l'Edge Function `companion-api`
--     (vérifie le code couple + rate-limit + écrit via client admin).
--   * Le démon KDE utilise `SUPABASE_SECRET_KEY` stockée uniquement dans
--     `~/.config/babe-kde/cloud.env` (chmod 600, jamais dans Git ni l'APK).
--
-- Script idempotent : peut être relancé sans risque dans le SQL Editor Supabase.
-- =============================================================================

create extension if not exists "pgcrypto";

-- 1. Couples reliés par code secret fort ("Relier nos appareils")
create table if not exists public.couples (
    id uuid primary key default gen_random_uuid(),
    pairing_code text unique not null,
    partner_name text not null default 'Mon amour',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 2. Messages du matin ("Le mot de ce matin")
create table if not exists public.morning_messages (
    id uuid primary key default gen_random_uuid(),
    couple_id uuid not null references public.couples(id) on delete cascade,
    body text not null check (char_length(body) between 1 and 4000),
    sender_note text not null default 'Un message d''elle, rien que pour toi.',
    scheduled_time text not null default '07:30',
    deliver_immediately boolean not null default true,
    deliver_at timestamptz not null default now(),
    delivered_to_desktop boolean not null default false,
    created_at timestamptz not null default now()
);

-- 3. Album photo personnel ("Nous, tout simplement.")
create table if not exists public.album_photos (
    id uuid primary key default gen_random_uuid(),
    couple_id uuid not null references public.couples(id) on delete cascade,
    storage_path text not null,
    caption text not null default 'Notre petit coin à nous.',
    is_menu_cover boolean not null default false,
    synced_to_desktop boolean not null default false,
    created_at timestamptz not null default now()
);

-- Index pour récupération rapide par le démon KDE
create index if not exists idx_morning_messages_pending
    on public.morning_messages(couple_id, delivered_to_desktop, deliver_at);
create index if not exists idx_album_photos_pending
    on public.album_photos(couple_id, synced_to_desktop, created_at);

-- Suppression d'éventuelles anciennes policies trop permissives (v1/v2)
drop policy if exists "Accès public par code couple messages" on public.morning_messages;
drop policy if exists "Accès public par code couple photos" on public.album_photos;

-- RLS : verrouillage total pour les clés publiques (aucune policy = 0 accès direct)
alter table public.couples enable row level security;
alter table public.morning_messages enable row level security;
alter table public.album_photos enable row level security;

-- Bucket privé pour les photos envoyées depuis le téléphone (10 Mo max par image)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('souvenirs', 'souvenirs', false, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;
