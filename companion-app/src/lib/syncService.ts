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

export type RemoteConnectionMode = 'lan' | 'tunnel' | 'supabase' | 'custom';

export interface PairingMetadata {
  code: string;
  companionUrl: string;
  mode?: RemoteConnectionMode;
  modeLabel?: string;
  lanUrl?: string;
  tailscaleUrl?: string;
  tunnelUrl?: string;
  tunnelStatus?: string;
  tunnelError?: string;
  cloudflaredAvailable?: boolean;
  customPublicUrl?: string;
  hostedCompanionBaseUrl?: string;
  supabaseUrl?: string;
  supabaseConfigured?: boolean;
}

export interface DaemonStateResponse {
  pairing: PairingMetadata;
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  pendingScheduledMessages: MorningMessage[];
  photos: SouvenirPhoto[];
}

export interface RemoteClientCreds {
  pairingCode: string;
  supabaseUrl: string;
  supabaseKey: string;
  apiBaseUrl: string;
}

export function initClientConfigFromUrl(): RemoteClientCreds {
  const params = new URLSearchParams(window.location.search);
  const pair = params.get('pair')?.trim();
  const sbUrl = params.get('sbUrl')?.trim();
  const sbKey = params.get('sbKey')?.trim();
  const api = params.get('api')?.trim();

  if (pair) localStorage.setItem('babe_kde_pair_code', pair);
  if (sbUrl) localStorage.setItem('babe_kde_sb_url', sbUrl.replace(/\/$/, ''));
  if (sbKey) localStorage.setItem('babe_kde_sb_key', sbKey);
  if (api) localStorage.setItem('babe_kde_api_base', api.replace(/\/$/, ''));

  return {
    pairingCode: localStorage.getItem('babe_kde_pair_code') || 'TOI-MOI-2711',
    supabaseUrl: localStorage.getItem('babe_kde_sb_url') || '',
    supabaseKey: localStorage.getItem('babe_kde_sb_key') || '',
    apiBaseUrl: localStorage.getItem('babe_kde_api_base') || '',
  };
}

export function getInitialPairingCode(): string {
  return initClientConfigFromUrl().pairingCode;
}

function apiBase(): string {
  return localStorage.getItem('babe_kde_api_base') || '';
}

function getSupabaseCreds(): { url: string; key: string } | null {
  const url = (localStorage.getItem('babe_kde_sb_url') || '').trim().replace(/\/$/, '');
  const key = (localStorage.getItem('babe_kde_sb_key') || '').trim();
  if (url && key && !key.startsWith('••')) {
    return { url, key };
  }
  return null;
}

export function isSupabaseDirectMode(): boolean {
  return getSupabaseCreds() !== null;
}

export async function fetchDaemonState(pairingCode?: string): Promise<DaemonStateResponse> {
  const code = (pairingCode || localStorage.getItem('babe_kde_pair_code') || '').trim();
  const query = code ? `?pair=${encodeURIComponent(code)}` : '';
  const res = await fetch(`${apiBase()}/api/state${query}`, {
    headers: code ? { 'X-Pairing-Code': code } : undefined,
  });
  if (!res.ok) {
    throw new Error(`Statut HTTP ${res.status}`);
  }
  return (await res.json()) as DaemonStateResponse;
}

export async function configureRemoteConnection(payload: {
  mode?: RemoteConnectionMode;
  action?: 'start_tunnel' | 'stop_tunnel' | 'regenerate_code';
  pairingCode?: string;
  customPublicUrl?: string;
  hostedCompanionBaseUrl?: string;
  supabaseUrl?: string;
  supabaseAnonKey?: string;
}): Promise<DaemonStateResponse> {
  if (payload.supabaseUrl !== undefined) {
    localStorage.setItem('babe_kde_sb_url', payload.supabaseUrl.trim().replace(/\/$/, ''));
  }
  if (payload.supabaseAnonKey && !payload.supabaseAnonKey.startsWith('••')) {
    localStorage.setItem('babe_kde_sb_key', payload.supabaseAnonKey.trim());
  }

  const res = await fetch(`${apiBase()}/api/remote-config`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const data = await res.json();
  if (!res.ok || !data.ok) {
    throw new Error(data.error || 'Impossible de mettre à jour la configuration distante.');
  }
  return data.state as DaemonStateResponse;
}

export async function sendMorningMessage(params: {
  pairingCode: string;
  body: string;
  senderNote: string;
  scheduledTime: string;
  deliverImmediately: boolean;
}): Promise<DaemonStateResponse | null> {
  const sb = getSupabaseCreds();

  // 1. Si l'utilisateur a configuré une instance Cloud 24h/24 (Supabase BYO), on envoie directement vers son Supabase
  if (sb) {
    const sbRes = await fetch(`${sb.url}/rest/v1/morning_messages`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: sb.key,
        Authorization: `Bearer ${sb.key}`,
        Prefer: 'return=minimal',
      },
      body: JSON.stringify({
        pairing_code: params.pairingCode,
        body: params.body,
        sender_note: params.senderNote,
        scheduled_time: params.scheduledTime,
        deliver_immediately: params.deliverImmediately,
      }),
    });
    if (!sbRes.ok) {
      throw new Error(`Erreur Supabase (${sbRes.status}) : vérifie l'URL et la clé Anon.`);
    }
    try {
      return await fetchDaemonState();
    } catch {
      return null;
    }
  }

  // 2. Sinon envoi direct au démon KDE (via Tunnel HTTPS Cloudflare, Tailscale ou Wi-Fi local)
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
}): Promise<DaemonStateResponse | null> {
  const sb = getSupabaseCreds();

  if (sb) {
    const sbRes = await fetch(`${sb.url}/rest/v1/album_photos`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        apikey: sb.key,
        Authorization: `Bearer ${sb.key}`,
        Prefer: 'return=minimal',
      },
      body: JSON.stringify({
        pairing_code: params.pairingCode,
        caption: params.caption,
        image_url: params.imageDataUrl,
        is_favorite: params.setAsFavorite,
      }),
    });
    if (!sbRes.ok) {
      throw new Error(`Erreur Supabase (${sbRes.status}) lors de l'envoi de la photo.`);
    }
    try {
      return await fetchDaemonState();
    } catch {
      return null;
    }
  }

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

/** Redimensionne proprement une photo mobile haute définition avant l'envoi. */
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
