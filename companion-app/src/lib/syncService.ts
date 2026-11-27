import { createClient, SupabaseClient } from '@supabase/supabase-js';

export interface MorningMessage {
  id: string;
  body: string;
  senderNote: string;
  timeBadge: string;
  scheduledFor: string;
  dateLabel: string;
  isDelivered: boolean;
  isFavorite?: boolean;
}

export interface AlbumPhoto {
  id: string;
  url: string;
  caption: string;
  source: 'app' | 'gphotos' | 'local';
  dateLabel: string;
  isFavorite?: boolean;
  isMenuCover?: boolean;
}

export interface CoupleSharedState {
  pairingCode: string;
  partnerName: string;
  googlePhotosUrl: string;
  googlePhotosTitle: string;
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  photos: AlbumPhoto[];
}

const DEFAULT_MESSAGE: MorningMessage = {
  id: 'default-01',
  body: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée.",
  senderNote: "Un message d'elle, rien que pour toi.",
  timeBadge: 'Exemple · 07:30',
  scheduledFor: '07:30',
  dateLabel: 'Vendredi 27 novembre',
  isDelivered: true,
  isFavorite: true,
};

export const DEFAULT_PHOTOS: AlbumPhoto[] = [
  {
    id: 'demo-1',
    url: 'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?auto=format&fit=crop&w=900&q=80',
    caption: 'Notre petit coin à nous.',
    source: 'app',
    dateLabel: 'Souvenir préféré',
    isFavorite: true,
    isMenuCover: true,
  },
  {
    id: 'demo-2',
    url: 'https://images.unsplash.com/photo-1522673607200-164d1b6ce486?auto=format&fit=crop&w=900&q=80',
    caption: 'Balade au coucher du soleil',
    source: 'gphotos',
    dateLabel: 'Google Photos',
    isFavorite: true,
  },
  {
    id: 'demo-3',
    url: 'https://images.unsplash.com/photo-1529333166437-7750a6dd5a70?auto=format&fit=crop&w=900&q=80',
    caption: 'Un dimanche matin ensemble',
    source: 'local',
    dateLabel: 'Dossier Images',
    isFavorite: false,
  },
];

const STORAGE_KEY = 'babe_kde_shared_state_v1';
const LOCAL_DAEMON_API = 'http://localhost:8765/api';

const supabaseUrl = (import.meta as unknown as { env: Record<string, string> }).env?.VITE_SUPABASE_URL || '';
const supabaseAnonKey = (import.meta as unknown as { env: Record<string, string> }).env?.VITE_SUPABASE_ANON_KEY || '';

export const supabase: SupabaseClient | null =
  supabaseUrl && supabaseAnonKey ? createClient(supabaseUrl, supabaseAnonKey) : null;

export function loadLocalState(): CoupleSharedState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      return JSON.parse(raw);
    }
  } catch {
    // ignore
  }
  const params = new URLSearchParams(window.location.search);
  const pairFromUrl = params.get('pair') || 'TOI-MOI-2711';

  return {
    pairingCode: pairFromUrl,
    partnerName: 'Mon amour',
    googlePhotosUrl: '',
    googlePhotosTitle: '',
    latestMessage: DEFAULT_MESSAGE,
    messages: [DEFAULT_MESSAGE],
    photos: [],
  };
}

export function saveLocalState(state: CoupleSharedState): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // ignore
  }
}

export async function pushMessageToDaemonOrCloud(
  pairingCode: string,
  body: string,
  senderNote: string,
  scheduledTime: string,
  deliverImmediately: boolean
): Promise<void> {
  // 1. Envoi au démon local KDE (babe-kde-syncd sur port 8765) s'il tourne sur la machine
  try {
    await fetch(`${LOCAL_DAEMON_API}/messages`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        pairingCode,
        body,
        senderNote,
        scheduledTime,
        deliverImmediately,
      }),
    });
  } catch {
    // Le démon local n'est pas joignable depuis cet appareil
  }

  // 2. Envoi sur Supabase Cloud si configuré
  if (supabase) {
    await supabase.from('morning_messages').insert({
      pairing_code: pairingCode,
      body,
      sender_note: senderNote,
      scheduled_time: scheduledTime,
      delivered_to_desktop: deliverImmediately,
    });
  }
}

export async function pushPhotoToDaemonOrCloud(
  pairingCode: string,
  caption: string,
  imageDataUrl: string,
  setAsFavorite: boolean
): Promise<void> {
  try {
    await fetch(`${LOCAL_DAEMON_API}/photos`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        pairingCode,
        caption,
        imageDataUrl,
        setAsFavorite,
      }),
    });
  } catch {
    // ignore
  }

  if (supabase) {
    await supabase.from('album_photos').insert({
      pairing_code: pairingCode,
      image_url: imageDataUrl,
      caption,
      source: 'app',
      is_favorite: setAsFavorite,
      is_menu_cover: setAsFavorite,
    });
  }
}

export async function pushGooglePhotosAlbumToDaemon(
  pairingCode: string,
  sharedUrl: string
): Promise<void> {
  try {
    await fetch(`${LOCAL_DAEMON_API}/google-photos`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ pairingCode, sharedUrl }),
    });
  } catch {
    // ignore
  }

  if (supabase) {
    await supabase
      .from('couples')
      .upsert({ pairing_code: pairingCode, google_photos_shared_url: sharedUrl });
  }
}
