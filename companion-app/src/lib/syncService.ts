export interface MorningMessage {
  id: string;
  body: string;
  senderNote: string;
  timeBadge: string;
  scheduledFor: string;
  dateLabel: string;
  isDelivered: boolean;
  isFavorite: boolean;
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
  googlePhotosUrl: string;
  googlePhotosTitle: string;
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  photos: AlbumPhoto[];
}

export const DEFAULT_PHOTOS: AlbumPhoto[] = [
  {
    id: 'demo-photo-1',
    url: 'https://images.unsplash.com/photo-1518199266791-5375a83190b7?auto=format&fit=crop&w=900&q=80',
    caption: 'Notre petit coin à nous.',
    source: 'app',
    dateLabel: 'Vendredi 27 novembre',
    isFavorite: true,
    isMenuCover: true,
  },
  {
    id: 'demo-photo-2',
    url: 'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?auto=format&fit=crop&w=900&q=80',
    caption: 'Un coucher de soleil ensemble.',
    source: 'gphotos',
    dateLabel: 'Google Photos',
    isFavorite: true,
  },
  {
    id: 'demo-photo-3',
    url: 'https://images.unsplash.com/photo-1522673607200-164d1b6ce486?auto=format&fit=crop&w=900&q=80',
    caption: 'Dimanche matin, café à deux.',
    source: 'local',
    dateLabel: 'Dossier Images',
    isFavorite: false,
  },
];

const STORAGE_KEY = 'babe_kde_shared_state_v1';
const DAEMON_BASE_URL = 'http://localhost:8765';

const INITIAL_MESSAGE: MorningMessage = {
  id: 'msg-initial-1',
  body: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée.",
  senderNote: "Un message d'elle, rien que pour toi.",
  timeBadge: 'Exemple · 07:30',
  scheduledFor: '07:30',
  dateLabel: 'Vendredi 27 novembre',
  isDelivered: true,
  isFavorite: true,
};

export function loadLocalState(): CoupleSharedState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      return JSON.parse(raw) as CoupleSharedState;
    }
  } catch {
    // ignore storage errors
  }

  return {
    pairingCode: 'TOI-MOI-2711',
    googlePhotosUrl: '',
    googlePhotosTitle: '',
    latestMessage: INITIAL_MESSAGE,
    messages: [INITIAL_MESSAGE],
    photos: [],
  };
}

export function saveLocalState(state: CoupleSharedState): void {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // ignore quota errors
  }
}

export async function pushMessageToDaemonOrCloud(
  pairingCode: string,
  body: string,
  senderNote: string,
  scheduledTime: string,
  deliverImmediately: boolean
): Promise<void> {
  try {
    await fetch(`${DAEMON_BASE_URL}/api/messages`, {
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
    // Démon local non démarré sur cette machine : persisté dans localStorage
  }
}

export async function pushPhotoToDaemonOrCloud(
  pairingCode: string,
  caption: string,
  imageDataUrl: string,
  setAsFavorite: boolean
): Promise<void> {
  try {
    await fetch(`${DAEMON_BASE_URL}/api/photos`, {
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
    // Fallback local
  }
}

export async function pushGooglePhotosAlbumToDaemon(
  pairingCode: string,
  sharedUrl: string
): Promise<void> {
  try {
    await fetch(`${DAEMON_BASE_URL}/api/google-photos`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        pairingCode,
        sharedUrl,
      }),
    });
  } catch {
    // Fallback local
  }
}
