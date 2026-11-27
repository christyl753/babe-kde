export interface MorningMessage {
  id: string;
  body: string;
  senderNote: string;
  timeBadge: string;
  scheduledFor: string;
  dateLabel: string;
  isDelivered: boolean;
}

export interface SouvenirPhoto {
  id: string;
  caption: string;
  source: 'app' | 'local';
  dateLabel: string;
  imageUrl?: string;
  isFavorite?: boolean;
}

export interface DaemonStateResponse {
  pairing: {
    code: string;
    companionUrl: string;
  };
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  pendingScheduledMessages: MorningMessage[];
  photos: SouvenirPhoto[];
}

function apiBase(): string {
  // Servi directement par babe-kde-syncd (:8765) ou via le proxy Vite en dev
  return '';
}

export function getInitialPairingCode(): string {
  const params = new URLSearchParams(window.location.search);
  const fromUrl = params.get('pair');
  if (fromUrl && fromUrl.trim()) {
    localStorage.setItem('babe_kde_pair_code', fromUrl.trim());
    return fromUrl.trim();
  }
  return localStorage.getItem('babe_kde_pair_code') || 'TOI-MOI-2711';
}

export async function fetchDaemonState(): Promise<DaemonStateResponse> {
  const res = await fetch(`${apiBase()}/api/state`);
  if (!res.ok) {
    throw new Error(`Statut HTTP ${res.status}`);
  }
  return (await res.json()) as DaemonStateResponse;
}

export async function sendMorningMessage(params: {
  pairingCode: string;
  body: string;
  senderNote: string;
  scheduledTime: string;
  deliverImmediately: boolean;
}): Promise<DaemonStateResponse> {
  const res = await fetch(`${apiBase()}/api/messages`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(params),
  });
  const payload = await res.json();
  if (!res.ok || !payload.ok) {
    throw new Error(payload.error || 'Impossible d’envoyer le message.');
  }
  return payload.state as DaemonStateResponse;
}

export async function uploadSouvenirPhoto(params: {
  pairingCode: string;
  caption: string;
  imageDataUrl: string;
  setAsFavorite: boolean;
}): Promise<DaemonStateResponse> {
  const res = await fetch(`${apiBase()}/api/photos`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(params),
  });
  const payload = await res.json();
  if (!res.ok || !payload.ok) {
    throw new Error(payload.error || 'Impossible d’envoyer la photo.');
  }
  return payload.state as DaemonStateResponse;
}

/** Redimensionne proprement une photo mobile haute définition avant l'envoi local Wi-Fi. */
export function compressImageFile(file: File, maxDim = 1600, quality = 0.88): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('Lecture du fichier impossible.'));
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => reject(new Error('Image non supportée.'));
      img.onload = () => {
        const scale = Math.min(1, maxDim / Math.max(img.width, img.height));
        const w = Math.round(img.width * scale);
        const h = Math.round(img.height * scale);
        const canvas = document.createElement('canvas');
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          resolve(String(reader.result));
          return;
        }
        ctx.drawImage(img, 0, 0, w, h);
        resolve(canvas.toDataURL('image/jpeg', quality));
      };
      img.src = String(reader.result);
    };
    reader.readAsDataURL(file);
  });
}
