-- Schéma Supabase pour "Toi & moi · Notre petit univers"
-- Permet à la PWA Mobile d'envoyer des messages du matin (immédiats ou programmés)
-- et d'alimenter l'album photo partagé + lien Google Photos vers le bureau KDE Plasma 6.

create extension if not exists "pgcrypto";

-- 1. Table des couples reliés par code secret ("Relier nos appareils")
create table if not exists public.couples (
    id uuid primary key default gen_random_uuid(),
    pairing_code text unique not null,
    partner_name text not null default 'Mon amour',
    google_photos_shared_url text default '',
    google_photos_album_title text default '',
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 2. Table des messages personnalisés du matin ("Le mot de ce matin")
create table if not exists public.morning_messages (
    id uuid primary key default gen_random_uuid(),
    pairing_code text not null references public.couples(pairing_code) on delete cascade,
    body text not null,
    sender_note text not null default 'Un message d''elle, rien que pour toi.',
    scheduled_time text not null default '07:30', -- Format HH:MM
    deliver_at timestamptz not null default now(),
    is_favorite boolean not null default false,
    delivered_to_desktop boolean not null default false,
    created_at timestamptz not null default now()
);

-- 3. Table de l'album photo personnel ("Nous, tout simplement.")
create table if not exists public.album_photos (
    id uuid primary key default gen_random_uuid(),
    pairing_code text not null references public.couples(pairing_code) on delete cascade,
    image_url text not null,
    caption text not null default 'Notre petit coin à nous.',
    source text not null default 'app', -- 'app' | 'gphotos' | 'local'
    is_favorite boolean not null default false,
    is_menu_cover boolean not null default false,
    created_at timestamptz not null default now()
);

-- Index pour la synchronisation rapide par code couple
create index if not exists idx_morning_messages_code on public.morning_messages(pairing_code, deliver_at desc);
create index if not exists idx_album_photos_code on public.album_photos(pairing_code, created_at desc);

-- Activation du temps réel Supabase
alter publication supabase_realtime add table public.morning_messages;
alter publication supabase_realtime add table public.album_photos;
alter publication supabase_realtime add table public.couples;
