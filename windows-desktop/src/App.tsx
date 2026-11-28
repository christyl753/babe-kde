import React, { useCallback, useEffect, useRef, useState } from 'react';
import QRCode from 'qrcode';

interface MorningMessage {
  id: string;
  body: string;
  senderNote: string;
  timeBadge: string;
  dateLabel: string;
}

interface SouvenirPhoto {
  id: string;
  caption: string;
  imageUrl: string;
  owner?: 'p1' | 'p2';
  dateLabel: string;
  isFavorite?: boolean;
}

interface PairingInfo {
  code: string;
  companionUrl: string;
  mode: 'lan' | 'tunnel' | 'supabase' | 'custom';
  modeLabel?: string;
  tunnelStatus?: string;
  tunnelError?: string;
  customPublicUrl?: string;
  hostedCompanionBaseUrl?: string;
  supabaseUrl?: string;
}

interface DesktopState {
  coupleTitle?: string;
  pairing: PairingInfo;
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  photos: SouvenirPhoto[];
  wallpaperMode?: 'illustration' | 'duo' | 'mosaic';
  palette?: Record<string, string>;
}

interface WindowsStartApp {
  id: string;
  title: string;
  subtitle: string;
}

interface DockTaskItem {
  hwnd: number;
  title: string;
  processName: string;
  isActive: boolean;
  isMinimized: boolean;
  iconDataUrl: string;
}

interface WebView2Bridge {
  postMessage: (value: unknown) => void;
  addEventListener: (ev: string, cb: (e: { data: unknown }) => void) => void;
  removeEventListener: (ev: string, cb: (e: { data: unknown }) => void) => void;
}

function getWebViewBridge(): WebView2Bridge | undefined {
  return (window as unknown as { chrome?: { webview?: WebView2Bridge } }).chrome?.webview;
}

type VectorName =
  | 'heart'
  | 'globe'
  | 'folder'
  | 'terminal'
  | 'music'
  | 'image'
  | 'sliders'
  | 'play'
  | 'pause'
  | 'prev'
  | 'next'
  | 'lock'
  | 'moon'
  | 'desktop'
  | 'grid'
  | 'move'
  | 'help'
  | 'volume'
  | 'bell'
  | 'chevronUp'
  | 'wifi'
  | 'battery'
  | 'plus';

function VectorIcon({
  name,
  size = 16,
  color = 'currentColor',
}: {
  name: VectorName;
  size?: number;
  color?: string;
}) {
  const common = {
    width: size,
    height: size,
    viewBox: '0 0 24 24',
    fill: 'none',
    stroke: color,
    strokeWidth: 1.85,
    strokeLinecap: 'round' as const,
    strokeLinejoin: 'round' as const,
    style: { flexShrink: 0, display: 'block' },
  };

  switch (name) {
    case 'heart':
      return (
        <svg {...common}>
          <path d="M12 20.5s-7-4.35-9.2-8.4C1.2 9.15 2.7 5.2 6.4 4.5c2.2-.4 4.3.7 5.6 2.5 1.3-1.8 3.4-2.9 5.6-2.5 3.7.7 5.2 4.65 3.6 7.6-2.2 4.05-9.2 8.4-9.2 8.4Z" />
        </svg>
      );
    case 'globe':
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="9" />
          <path d="M3.6 9h16.8M3.6 15h16.8M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18" />
        </svg>
      );
    case 'folder':
      return (
        <svg {...common}>
          <path d="M3 7.5A2.5 2.5 0 0 1 5.5 5H10l2 2.5h6.5A2.5 2.5 0 0 1 21 10v7.5a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5Z" />
        </svg>
      );
    case 'terminal':
      return (
        <svg {...common}>
          <rect x="3" y="4.5" width="18" height="15" rx="3" />
          <path d="m7.5 10 3 2.5-3 2.5M12.5 15h4" />
        </svg>
      );
    case 'music':
      return (
        <svg {...common}>
          <path d="M9 17.5V6.5l10-2v11" />
          <circle cx="6.5" cy="17.5" r="2.5" />
          <circle cx="16.5" cy="15.5" r="2.5" />
        </svg>
      );
    case 'image':
      return (
        <svg {...common}>
          <rect x="3.5" y="4.5" width="17" height="15" rx="3" />
          <circle cx="9" cy="9.5" r="1.4" />
          <path d="m4.5 17 4.8-4.8a1.5 1.5 0 0 1 2.1 0L14 14.8l1.6-1.6a1.5 1.5 0 0 1 2.1 0l2.8 2.8" />
        </svg>
      );
    case 'sliders':
      return (
        <svg {...common}>
          <path d="M4 7h16M4 12h16M4 17h16" />
          <circle cx="9" cy="7" r="2" fill="#211926" />
          <circle cx="15" cy="12" r="2" fill="#211926" />
          <circle cx="10" cy="17" r="2" fill="#211926" />
        </svg>
      );
    case 'play':
      return (
        <svg {...common} fill={color}>
          <polygon points="7,5 19,12 7,19" stroke="none" />
        </svg>
      );
    case 'pause':
      return (
        <svg {...common} fill={color}>
          <rect x="6.5" y="5" width="3.8" height="14" rx="1.2" stroke="none" />
          <rect x="13.7" y="5" width="3.8" height="14" rx="1.2" stroke="none" />
        </svg>
      );
    case 'prev':
      return (
        <svg {...common}>
          <path d="M6 6v12" />
          <polygon points="18,6 9.5,12 18,18" fill={color} stroke="none" />
        </svg>
      );
    case 'next':
      return (
        <svg {...common}>
          <path d="M18 6v12" />
          <polygon points="6,6 14.5,12 6,18" fill={color} stroke="none" />
        </svg>
      );
    case 'lock':
      return (
        <svg {...common}>
          <rect x="5" y="10.5" width="14" height="9.5" rx="2.5" />
          <path d="M8 10.5V7.5a4 4 0 0 1 8 0v3" />
        </svg>
      );
    case 'moon':
      return (
        <svg {...common}>
          <path d="M19.5 14.5A7.5 7.5 0 0 1 9.5 4.5a7.5 7.5 0 1 0 10 10Z" />
        </svg>
      );
    case 'desktop':
      return (
        <svg {...common}>
          <rect x="3" y="4.5" width="18" height="13" rx="2.5" />
          <path d="M8 20h8M12 17.5V20" />
        </svg>
      );
    case 'grid':
      return (
        <svg {...common}>
          <rect x="4" y="4" width="6.5" height="6.5" rx="1.5" />
          <rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5" />
          <rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5" />
          <rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.5" />
        </svg>
      );
    case 'move':
      return (
        <svg {...common}>
          <path d="M12 3v18M3 12h18M12 3l-2.5 2.5M12 3l2.5 2.5M12 21l-2.5-2.5M12 21l2.5-2.5M3 12l2.5-2.5M3 12l2.5 2.5M21 12l-2.5-2.5M21 12l-2.5 2.5" />
        </svg>
      );
    case 'help':
      return (
        <svg {...common}>
          <circle cx="12" cy="12" r="9" />
          <path d="M9.6 9.4a2.6 2.6 0 0 1 5 .8c0 1.7-2.6 2.2-2.6 3.7" />
          <circle cx="12" cy="17.2" r="0.7" fill={color} stroke="none" />
        </svg>
      );
    case 'volume':
      return (
        <svg {...common}>
          <polygon points="4,9.5 8.5,9.5 13.5,5 13.5,19 8.5,14.5 4,14.5" />
          <path d="M16.8 8.8a4.5 4.5 0 0 1 0 6.4M19.3 6.5a7.8 7.8 0 0 1 0 11" />
        </svg>
      );
    case 'bell':
      return (
        <svg {...common}>
          <path d="M6.5 16.5h11l-1.3-2.2V10a4.2 4.2 0 1 0-8.4 0v4.3l-1.3 2.2Z" />
          <path d="M10.2 19a2 2 0 0 0 3.6 0" />
        </svg>
      );
    case 'chevronUp':
      return (
        <svg {...common}>
          <path d="m7 14.5 5-5 5 5" />
        </svg>
      );
    case 'wifi':
      return (
        <svg {...common}>
          <path d="M4.5 9.5a11 11 0 0 1 15 0" />
          <path d="M7.5 13a6.8 6.8 0 0 1 9 0" />
          <circle cx="12" cy="17.2" r="1.2" fill={color} stroke="none" />
        </svg>
      );
    case 'battery':
      return (
        <svg {...common}>
          <rect x="2.5" y="7" width="16.5" height="10" rx="2" />
          <path d="M21 10v4" />
          <rect x="5" y="9.5" width="3" height="5" rx="0.5" fill={color} stroke="none" />
          <rect x="9" y="9.5" width="3" height="5" rx="0.5" fill={color} stroke="none" />
          <rect x="13" y="9.5" width="3" height="5" rx="0.5" fill={color} stroke="none" />
        </svg>
      );
    case 'plus':
      return (
        <svg {...common}>
          <path d="M12 6v12M6 12h12" />
        </svg>
      );
  }
}

type WidgetId = 'header' | 'clock' | 'morning' | 'photos' | 'media';
type WidgetOffsets = Record<WidgetId, { x: number; y: number }>;

const DEFAULT_OFFSETS: WidgetOffsets = {
  header: { x: 0, y: 0 },
  clock: { x: 0, y: 0 },
  morning: { x: 0, y: 0 },
  photos: { x: 0, y: 0 },
  media: { x: 0, y: 0 },
};

const OFFSETS_STORAGE_KEY = 'babe_win11_widget_offsets_v1';

const WIN_HELP_SLIDES = [
  {
    kicker: 'ÉTAPE 1 / 3 · CHOISIR LE MODE WINDOWS 11',
    title: 'Relier votre PC Windows 11 au téléphone',
    image: '/desktop/assets/guide-01-modes.svg',
    rows: [
      { badge: '01', title: 'Wi-Fi Local (0 config)', desc: 'Sous le même toit : choisissez Wi-Fi Local et scannez le QR code.' },
      { badge: '02', title: 'Tailscale HTTPS (Recommandé à distance)', desc: 'Lancez .\\scripts\\setup-tailscale-windows.ps1 pour une URL HTTPS fixe partout.' },
      { badge: '03', title: 'Tunnel Cloudflare ou Cloud 24h', desc: 'Tunnel HTTPS gratuit en 1 clic ou votre projet Supabase gratuit même PC éteint.' },
    ],
  },
  {
    kicker: 'ÉTAPE 2 / 3 · QR CODE & TOIETMOI.APK',
    title: 'Scanner ou envoyer le lien d’invitation',
    image: '/desktop/assets/guide-02-qr.svg',
    rows: [
      { badge: 'QR', title: 'QR Code généré localement', desc: 'Contient votre adresse PC et le Code secret couple (zéro service tiers).' },
      { badge: 'LIEN', title: 'Copier le lien vers ToiEtMoi.apk', desc: 'Collez-le dans « Lien & Aide » de l’app Android : tout se remplit seul.' },
      { badge: 'TOAST', title: 'Notifications Toast Windows 11', desc: 'Chaque mot du matin déclenche une notification native Windows 11.' },
    ],
  },
  {
    kicker: 'ÉTAPE 3 / 3 · DÉCOR J1/J2 & ICÔNE MOBILE',
    title: 'Personnaliser votre univers à deux',
    image: '/desktop/assets/guide-03-mobile.svg',
    rows: [
      { badge: 'DÉCOR', title: 'Languette « ♡ Votre décor » en haut', desc: 'Bascule le vrai fond Windows 11 (Illustration / Duo / Mosaïque) + couleur Windows.' },
      { badge: '✥', title: 'Widgets ancrés sur le bureau', desc: 'Restent derrière vos fenêtres ; déplaçables et interactifs directement sur le bureau.' },
      { badge: 'APK', title: 'Icône Android personnalisée', desc: 'Dans ToiEtMoi.apk, choisissez Cœur Rose, Lune Dorée, Étoile ou Infini.' },
    ],
  },
];

const WIN_PINNED_APPS: Array<{
  id: string;
  title: string;
  subtitle: string;
  icon: VectorName;
  color: string;
  match: string[];
}> = [
  { id: 'browser', title: 'Navigateur', subtitle: 'Web Windows', icon: 'globe', color: '#C5B4E3', match: ['msedge', 'chrome', 'firefox', 'brave', 'opera'] },
  { id: 'files', title: 'Explorateur', subtitle: 'Fichiers', icon: 'folder', color: '#E8C187', match: ['explorer'] },
  { id: 'terminal', title: 'Terminal', subtitle: 'Windows Terminal', icon: 'terminal', color: '#A3D9B8', match: ['windowsterminal', 'wt', 'powershell', 'pwsh', 'cmd'] },
  { id: 'music', title: 'Musique', subtitle: 'Lecteur Média', icon: 'music', color: '#EAB5CA', match: ['spotify', 'music', 'vlc', 'foobar', 'wmplayer'] },
  { id: 'photos', title: 'Photos', subtitle: 'Galerie Win11', icon: 'image', color: '#A7C7E7', match: ['photos'] },
  { id: 'settings', title: 'Paramètres', subtitle: 'Windows 11', icon: 'sliders', color: '#DCD2D8', match: ['systemsettings'] },
];

function applyPaletteToCss(pal?: Record<string, string>) {
  if (!pal) return;
  const root = document.documentElement.style;
  if (pal.cardBg) root.setProperty('--win-card', pal.cardBg);
  if (pal.cardBgAlt) root.setProperty('--win-card-alt', pal.cardBgAlt);
  if (pal.cardBorder) root.setProperty('--win-border', pal.cardBorder);
  if (pal.pillBg) root.setProperty('--win-pill', pal.pillBg);
  if (pal.pillHover) root.setProperty('--win-pill-hover', pal.pillHover);
  if (pal.accent) root.setProperty('--win-accent', pal.accent);
  if (pal.accentHover) root.setProperty('--win-accent-hover', pal.accentHover);
  if (pal.accentText) root.setProperty('--win-accent-text', pal.accentText);
  if (pal.windowBg) root.setProperty('--win-bg', pal.windowBg);
}

function loadSavedOffsets(): WidgetOffsets {
  try {
    const raw = localStorage.getItem(OFFSETS_STORAGE_KEY);
    if (raw) {
      return { ...DEFAULT_OFFSETS, ...(JSON.parse(raw) as Partial<WidgetOffsets>) };
    }
  } catch {
    // ignore storage errors
  }
  return DEFAULT_OFFSETS;
}

function DockBarApp() {
  const [tasks, setTasks] = useState<DockTaskItem[]>([]);
  const [battery, setBattery] = useState<{ hasBattery: boolean; percent: number; isCharging: boolean }>({
    hasBattery: true,
    percent: 86,
    isCharging: false,
  });
  const [clockText, setClockText] = useState('21:08');
  const [shortDateText, setShortDateText] = useState('27/11/2026');

  useEffect(() => {
    document.body.classList.add('dock-mode');
    return () => document.body.classList.remove('dock-mode');
  }, []);

  useEffect(() => {
    const tick = () => {
      const now = new Date();
      setClockText(`${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`);
      setShortDateText(
        `${String(now.getDate()).padStart(2, '0')}/${String(now.getMonth() + 1).padStart(2, '0')}/${now.getFullYear()}`
      );
    };
    tick();
    const t = window.setInterval(tick, 10000);
    return () => window.clearInterval(t);
  }, []);

  useEffect(() => {
    const syncState = async () => {
      try {
        const r = await fetch('/api/state');
        if (!r.ok) return;
        const d = (await r.json()) as DesktopState;
        applyPaletteToCss(d.palette);
      } catch {
        // ignore offline
      }
    };
    syncState();
    const t = window.setInterval(syncState, 4000);
    return () => window.clearInterval(t);
  }, []);

  useEffect(() => {
    const wv = getWebViewBridge();
    if (!wv) return;
    const onMsg = (ev: { data: unknown }) => {
      const msg = ev.data as {
        type?: string;
        tasks?: DockTaskItem[];
        battery?: { hasBattery: boolean; percent: number; isCharging: boolean };
      };
      if (msg?.type === 'dock_state') {
        setTasks(Array.isArray(msg.tasks) ? msg.tasks : []);
        if (msg.battery) setBattery(msg.battery);
      }
    };
    wv.addEventListener('message', onMsg);
    return () => wv.removeEventListener('message', onMsg);
  }, []);

  const sendDockCmd = (action: string) => {
    getWebViewBridge()?.postMessage({ type: 'dock_cmd', action });
  };

  const launchEssential = async (app: (typeof WIN_PINNED_APPS)[number]) => {
    const existing = tasks.find((t) => app.match.some((m) => t.processName.toLowerCase().includes(m)));
    if (existing) {
      getWebViewBridge()?.postMessage({ type: 'task_click', hwnd: existing.hwnd });
      return;
    }
    try {
      await fetch('/api/windows/launch', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: app.id }),
      });
    } catch {
      // ignore
    }
  };

  const pinnedFive = WIN_PINNED_APPS.filter((a) => a.id !== 'photos');
  const nonPinnedTasks = tasks.filter(
    (t) => !pinnedFive.some((p) => p.match.some((m) => t.processName.toLowerCase().includes(m)))
  );

  return (
    <div className="toi-dock-stage">
      <nav className="toi-dock-bar">
        {/* GAUCHE : Bouton Cœur Rose + 5 Icônes vectorielles + Fenêtres ouvertes */}
        <div className="dock-left">
          <button
            className="dock-heart-btn"
            title="Menu Démarrer Toi & moi (Ctrl+Shift+Espace)"
            onClick={() => sendDockCmd('toggle_start')}
          >
            <VectorIcon name="heart" size={17} color="#221A23" />
          </button>

          <div className="dock-sep" />

          {pinnedFive.map((app) => {
            const match = tasks.find((t) => app.match.some((m) => t.processName.toLowerCase().includes(m)));
            return (
              <button
                key={app.id}
                className={`dock-icon-btn ${match ? 'running' : ''} ${match?.isActive ? 'active' : ''}`}
                title={app.title}
                onClick={() => launchEssential(app)}
              >
                <VectorIcon name={app.icon} size={18} color={app.color} />
                {match && <span className="dot-indicator" />}
              </button>
            );
          })}

          {nonPinnedTasks.length > 0 && <div className="dock-sep" />}

          {nonPinnedTasks.slice(0, 7).map((task) => (
            <button
              key={task.hwnd}
              className={`dock-icon-btn ${task.isActive ? 'active' : 'running'} ${task.isMinimized ? 'minimized' : ''}`}
              title={`${task.title} (clic milieu ou droit pour fermer)`}
              onClick={() => getWebViewBridge()?.postMessage({ type: 'task_click', hwnd: task.hwnd })}
              onAuxClick={(e) => {
                if (e.button === 1) {
                  e.preventDefault();
                  getWebViewBridge()?.postMessage({ type: 'task_close', hwnd: task.hwnd });
                }
              }}
              onContextMenu={(e) => {
                e.preventDefault();
                getWebViewBridge()?.postMessage({ type: 'task_close', hwnd: task.hwnd });
              }}
            >
              {task.iconDataUrl ? (
                <img src={task.iconDataUrl} alt={task.title} style={{ width: 19, height: 19, objectFit: 'contain' }} />
              ) : (
                <VectorIcon name="desktop" size={16} color="var(--win-text)" />
              )}
              <span className="dot-indicator" />
            </button>
          ))}
        </div>

        {/* CENTRE : Onglets Bureaux virtuels fidèles aux Maquettes 02 & 03 ("01 Notre espace" | "02" | "+") */}
        <div className="dock-center">
          <button
            className="dock-space-pill"
            title="Bureau 01 · Notre espace (clic : Afficher le bureau, molette : changer de bureau)"
            onClick={() => sendDockCmd('show_desktop')}
            onWheel={(e) => sendDockCmd(e.deltaY > 0 ? 'vdesk_next' : 'vdesk_prev')}
          >
            <span style={{ color: '#C4B2BD', fontSize: 11 }}>01</span>
            <span>Notre espace</span>
          </button>

          <button
            className="dock-vdesk-tab"
            title="Bureau 02 / Vue des bureaux Windows 11"
            onClick={() => sendDockCmd('vdesk_next')}
            onContextMenu={(e) => {
              e.preventDefault();
              sendDockCmd('task_view');
            }}
          >
            02
          </button>

          <button
            className="dock-vdesk-tab"
            title="Nouveau bureau virtuel Windows 11"
            onClick={() => sendDockCmd('vdesk_new')}
          >
            <VectorIcon name="plus" size={13} color="#8E7F88" />
          </button>
        </div>

        {/* DROITE : Zone système vectorielle exacte (Cloche, ^, Wi-Fi, Volume, Batterie %, 21:08 / 27/11/2026, Bureau) */}
        <div className="dock-right">
          <button
            className="dock-sys-btn"
            title="Notifications Windows 11 (clic droit : Liaison & QR)"
            onClick={() => sendDockCmd('notifications')}
            onContextMenu={(e) => {
              e.preventDefault();
              sendDockCmd('open_pairing');
            }}
          >
            <VectorIcon name="bell" size={15} color="#EAE0E6" />
          </button>

          <button
            className="dock-sys-btn"
            title="Votre décor & options du bureau (clic droit : icônes du bureau)"
            onClick={() => sendDockCmd('toggle_decor')}
            onContextMenu={(e) => {
              e.preventDefault();
              sendDockCmd('toggle_desktop_icons');
            }}
          >
            <VectorIcon name="chevronUp" size={15} color="#EAE0E6" />
          </button>

          <button
            className="dock-sys-btn"
            title="Wi-Fi & Paramètres rapides Windows 11"
            onClick={() => sendDockCmd('quick_settings')}
          >
            <VectorIcon name="wifi" size={15} color="#EAE0E6" />
          </button>

          <button
            className="dock-sys-btn"
            title="Couper / Rétablir le son (clic droit : Paramètres rapides)"
            onClick={() =>
              fetch('/api/windows/launch', {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ action: 'volume_mute' }),
              }).catch(() => undefined)
            }
            onContextMenu={(e) => {
              e.preventDefault();
              sendDockCmd('quick_settings');
            }}
          >
            <VectorIcon name="volume" size={15} color="#EAE0E6" />
          </button>

          {battery.hasBattery && (
            <button
              className="dock-sys-btn"
              title={`Batterie : ${battery.percent} %${battery.isCharging ? ' (en charge)' : ''}`}
              onClick={() => sendDockCmd('quick_settings')}
            >
              <VectorIcon name="battery" size={17} color="#EAE0E6" />
              <span style={{ fontSize: 11, color: '#EAE0E6', fontWeight: 500 }}>{battery.percent} %</span>
            </button>
          )}

          <button
            className="dock-clock-btn"
            title="Calendrier & Notifications Windows 11"
            onClick={() => sendDockCmd('notifications')}
          >
            <div style={{ fontSize: 12, fontWeight: 600 }}>{clockText}</div>
            <div style={{ fontSize: 10, color: '#A898A1' }}>{shortDateText}</div>
          </button>

          <button
            className="dock-sys-btn"
            title="Afficher le bureau"
            onClick={() => sendDockCmd('show_desktop')}
          >
            <VectorIcon name="desktop" size={14} color="#EAE0E6" />
          </button>
        </div>
      </nav>
    </div>
  );
}

export default function App() {
  const modeParam = new URLSearchParams(window.location.search).get('mode');
  if (modeParam === 'dock') {
    return <DockBarApp />;
  }

  const isShellMode = modeParam === 'shell' || Boolean(getWebViewBridge());

  const [state, setState] = useState<DesktopState | null>(null);
  const [clockText, setClockText] = useState('21:08');
  const [dateText, setDateText] = useState('Samedi 28 novembre');
  const [taglineText, setTaglineText] = useState('Une soirée dans notre petit univers.');

  // États UI fidèles au nouveau design Linux v2.2.0 sur vrai bureau Windows 11
  const [decorDrawerOpen, setDecorDrawerOpen] = useState(false);
  const [decorOwnerFilter, setDecorOwnerFilter] = useState<'all' | 'p1' | 'p2'>('all');
  const [cardOwnerFilter, setCardOwnerFilter] = useState<'all' | 'p1' | 'p2'>('all');
  const [startMenuOpen, setStartMenuOpen] = useState(false);
  const [startTab, setStartTab] = useState<'favorites' | 'all'>('favorites');
  const [startSearch, setStartSearch] = useState('');
  const [winApps, setWinApps] = useState<WindowsStartApp[]>([]);
  const [editingTitle, setEditingTitle] = useState(false);
  const [titleDraft, setTitleDraft] = useState('Toi & moi');

  const [showPairingModal, setShowPairingModal] = useState(false);
  const [showHelpSlides, setShowHelpSlides] = useState(false);
  const [helpSlideIdx, setHelpSlideIdx] = useState(0);
  const [showHistoryModal, setShowHistoryModal] = useState(false);
  const [localMsgBody, setLocalMsgBody] = useState('');
  const [localMsgSender, setLocalMsgSender] = useState("Un message d'elle, rien que pour toi.");

  const [editWidgetsMode, setEditWidgetsMode] = useState(false);
  const [offsets, setOffsets] = useState<WidgetOffsets>(() => loadSavedOffsets());
  const [slideIdx, setSlideIdx] = useState(0);
  const [toast, setToast] = useState('');

  const dragRef = useRef<{ id: WidgetId; startX: number; startY: number; origX: number; origY: number } | null>(null);
  const stageRef = useRef<HTMLDivElement | null>(null);

  // Configuration distante & QR
  const [remoteMode, setRemoteMode] = useState<'lan' | 'tunnel' | 'supabase' | 'custom'>('lan');
  const [customUrl, setCustomUrl] = useState('');
  const [sbUrl, setSbUrl] = useState('');
  const [sbKey, setSbKey] = useState('');
  const [hostedUrl, setHostedUrl] = useState('');
  const [qrDataUrl, setQrDataUrl] = useState('');
  const [busy, setBusy] = useState(false);

  const notify = (msg: string) => {
    setToast(msg);
    window.setTimeout(() => setToast(''), 4000);
  };

  useEffect(() => {
    if (isShellMode) {
      document.body.classList.add('shell-mode');
    } else {
      document.body.classList.remove('shell-mode');
    }
  }, [isShellMode]);

  // Publication des hit-rects normalisés vers C# pour rendre les zones vides click-through et les widgets 100% cliquables
  const publishHitRects = useCallback(() => {
    const webview = getWebViewBridge();
    if (!webview || !isShellMode) return;
    const els = document.querySelectorAll<HTMLElement>('[data-hit-widget="true"]');
    const vw = Math.max(1, window.innerWidth);
    const vh = Math.max(1, window.innerHeight);
    const pad = 8;
    const rects = Array.from(els).map((el) => {
      const r = el.getBoundingClientRect();
      return {
        l: Math.max(0, (r.left - pad) / vw),
        t: Math.max(0, (r.top - pad) / vh),
        r: Math.min(1, (r.right + pad) / vw),
        b: Math.min(1, (r.bottom + pad) / vh),
      };
    });
    webview.postMessage({ type: 'hit_rects', rects });
  }, [isShellMode]);

  // Notifie le shell Win32 quand un menu/modale est ouvert pour accepter les clics/clavier au premier plan
  useEffect(() => {
    const webview = getWebViewBridge();
    if (!webview) return;
    const anyOverlayOpen = startMenuOpen || decorDrawerOpen || showPairingModal || showHistoryModal || editWidgetsMode;
    webview.postMessage({ type: anyOverlayOpen ? 'overlay_open' : 'overlay_closed' });
  }, [startMenuOpen, decorDrawerOpen, showPairingModal, showHistoryModal, editWidgetsMode]);

  // Écoute les actions du Dock / System Tray Windows 11 & raccourci Ctrl+Shift+Espace
  useEffect(() => {
    const webview = getWebViewBridge();
    if (!webview) return;

    const onMsg = (ev: { data: unknown }) => {
      const payload = ev.data as { type?: string; action?: string };
      if (payload?.type !== 'shell_action') return;
      if (payload.action === 'toggle_start') {
        setDecorDrawerOpen(false);
        setShowPairingModal(false);
        setShowHistoryModal(false);
        setStartMenuOpen((v) => !v);
      } else if (payload.action === 'toggle_decor') {
        setStartMenuOpen(false);
        setShowPairingModal(false);
        setShowHistoryModal(false);
        setDecorDrawerOpen((v) => !v);
      } else if (payload.action === 'toggle_edit_mode') {
        setStartMenuOpen(false);
        setDecorDrawerOpen(false);
        setEditWidgetsMode((v) => !v);
      } else if (payload.action === 'open_pairing') {
        setStartMenuOpen(false);
        setDecorDrawerOpen(false);
        setShowHelpSlides(false);
        setShowPairingModal(true);
      } else if (payload.action === 'open_help') {
        setStartMenuOpen(false);
        setDecorDrawerOpen(false);
        setShowHelpSlides(true);
        setShowPairingModal(true);
      } else if (payload.action === 'close_overlays') {
        setStartMenuOpen(false);
        setDecorDrawerOpen(false);
        setShowPairingModal(false);
        setShowHistoryModal(false);
        setEditWidgetsMode(false);
      }
    };
    webview.addEventListener('message', onMsg);
    return () => webview.removeEventListener('message', onMsg);
  }, []);

  // Sauvegarde des positions des widgets
  useEffect(() => {
    try {
      localStorage.setItem(OFFSETS_STORAGE_KEY, JSON.stringify(offsets));
    } catch {
      // ignore
    }
  }, [offsets]);

  // Drag & Drop des widgets en Mode Édition (sans bloquer boutons/inputs/labels)
  useEffect(() => {
    if (!editWidgetsMode) return;
    const onMove = (e: MouseEvent) => {
      if (!dragRef.current) return;
      const { id, startX, startY, origX, origY } = dragRef.current;
      const dx = e.clientX - startX;
      const dy = e.clientY - startY;
      setOffsets((prev) => ({ ...prev, [id]: { x: origX + dx, y: origY + dy } }));
    };
    const onUp = () => {
      dragRef.current = null;
      publishHitRects();
    };
    window.addEventListener('mousemove', onMove);
    window.addEventListener('mouseup', onUp);
    return () => {
      window.removeEventListener('mousemove', onMove);
      window.removeEventListener('mouseup', onUp);
    };
  }, [editWidgetsMode, publishHitRects]);

  const startDragging = (id: WidgetId, e: React.MouseEvent) => {
    if (!editWidgetsMode) return;
    const target = e.target as HTMLElement | null;
    if (target?.closest('button, input, textarea, label, a, select')) return;
    e.preventDefault();
    e.stopPropagation();
    dragRef.current = {
      id,
      startX: e.clientX,
      startY: e.clientY,
      origX: offsets[id].x,
      origY: offsets[id].y,
    };
  };

  const widgetStyle = (id: WidgetId): React.CSSProperties => ({
    transform: `translate(${offsets[id].x}px, ${offsets[id].y}px)`,
  });

  useEffect(() => {
    const tick = () => {
      const now = new Date();
      setClockText(`${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`);
      const days = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
      const months = [
        'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
        'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
      ];
      setDateText(`${days[now.getDay()]} ${now.getDate()} ${months[now.getMonth()]}`);
      const h = now.getHours();
      setTaglineText(
        h >= 5 && h < 12
          ? 'Un doux réveil dans notre petit univers.'
          : h >= 12 && h < 18
          ? 'Une belle journée dans notre petit univers.'
          : 'Une soirée dans notre petit univers.'
      );
    };
    tick();
    const t = window.setInterval(tick, 10000);
    return () => window.clearInterval(t);
  }, []);

  const fetchState = async () => {
    try {
      const r = await fetch('/api/state');
      if (!r.ok) return;
      const data = (await r.json()) as DesktopState;
      setState(data);
      applyPaletteToCss(data.palette);
      if (data.coupleTitle && !editingTitle) {
        setTitleDraft(data.coupleTitle);
      }
      if (data.pairing) {
        setRemoteMode(data.pairing.mode || 'lan');
        setCustomUrl((prev) => prev || data.pairing.customPublicUrl || '');
        setSbUrl((prev) => prev || data.pairing.supabaseUrl || '');
        setHostedUrl((prev) => prev || data.pairing.hostedCompanionBaseUrl || '');
      }
    } catch {
      // ignore offline
    }
  };

  useEffect(() => {
    fetchState();
    const t = window.setInterval(fetchState, 4000);
    return () => window.clearInterval(t);
  }, []);

  // Recensement des applications du Menu Démarrer Windows 11
  useEffect(() => {
    if (!startMenuOpen || winApps.length > 0) return;
    fetch('/api/windows/apps')
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        if (d?.apps) setWinApps(d.apps);
      })
      .catch(() => undefined);
  }, [startMenuOpen, winApps.length]);

  const allPhotos = state?.photos || [];
  const p1Photos = allPhotos.filter((p) => p.owner === 'p1');
  const p2Photos = allPhotos.filter((p) => (p.owner || 'p2') !== 'p1');
  const cardPhotos =
    cardOwnerFilter === 'all' ? allPhotos : cardOwnerFilter === 'p1' ? p1Photos : p2Photos;
  const decorPhotos =
    decorOwnerFilter === 'all' ? allPhotos : decorOwnerFilter === 'p1' ? p1Photos : p2Photos;

  useEffect(() => {
    if (cardPhotos.length <= 1) return;
    const t = window.setInterval(() => setSlideIdx((i) => (i + 1) % cardPhotos.length), 12000);
    return () => window.clearInterval(t);
  }, [cardPhotos.length]);

  const latestMsg = state?.latestMessage || {
    id: 'init',
    body: "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée.",
    senderNote: "Un message d'elle, rien que pour toi.",
    timeBadge: 'Exemple · 07:30',
    dateLabel: dateText,
  };

  const isDeviceLinked =
    (state?.messages && state.messages.length > 1) ||
    !latestMsg.timeBadge.includes('Exemple') ||
    (state?.pairing?.mode && state.pairing.mode !== 'lan');

  // Observer Resize + changements de layout pour mettre à jour les zones cliquables exactes
  useEffect(() => {
    if (!isShellMode) return;
    const raf = window.requestAnimationFrame(publishHitRects);
    const t = window.setTimeout(publishHitRects, 220);

    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(() => publishHitRects()) : null;
    if (ro && stageRef.current) ro.observe(stageRef.current);
    window.addEventListener('resize', publishHitRects);

    return () => {
      window.cancelAnimationFrame(raf);
      window.clearTimeout(t);
      ro?.disconnect();
      window.removeEventListener('resize', publishHitRects);
    };
  }, [isShellMode, publishHitRects, offsets, isDeviceLinked, editWidgetsMode, state?.messages?.length]);

  const qrUrl = state?.pairing?.companionUrl || 'http://localhost:8765/?pair=TOI-MOI-2711';
  useEffect(() => {
    QRCode.toDataURL(qrUrl, {
      width: 220,
      margin: 1,
      color: { dark: '#231826', light: '#FAF5F7' },
    })
      .then(setQrDataUrl)
      .catch(() => setQrDataUrl(''));
  }, [qrUrl]);

  const launchWinApp = async (action: string, label?: string) => {
    try {
      const r = await fetch('/api/windows/launch', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ action }),
      });
      if (r.ok && label) notify(`Ouverture de ${label} (Windows 11)`);
    } catch {
      notify('Démon local injoignable.');
    }
    setStartMenuOpen(false);
  };

  const launchStartShortcut = async (app: WindowsStartApp) => {
    try {
      const r = await fetch('/api/windows/launch-shortcut', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ appId: app.id }),
      });
      if (r.ok) notify(`Ouverture de ${app.title}`);
    } catch {
      notify('Impossible de lancer cette application.');
    }
    setStartMenuOpen(false);
  };

  const saveCoupleTitle = async () => {
    const clean = titleDraft.trim() || 'Toi & moi';
    setEditingTitle(false);
    try {
      const r = await fetch('/api/couple-title', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ coupleTitle: clean }),
      });
      const d = await r.json();
      if (d.state) setState(d.state);
      notify(`✓ Titre enregistré : ${clean}`);
    } catch {
      notify('Erreur enregistrement du titre.');
    }
  };

  const sendLocalMessage = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!localMsgBody.trim()) return;
    setBusy(true);
    try {
      const r = await fetch('/api/windows/local-message', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          body: localMsgBody.trim(),
          senderNote: localMsgSender.trim() || "Un message d'elle, rien que pour toi.",
          deliverImmediately: true,
        }),
      });
      const d = await r.json();
      if (d.state) {
        setState(d.state);
        setLocalMsgBody('');
        notify('💌 Nouveau mot doux affiché sur le bureau !');
      }
    } finally {
      setBusy(false);
    }
  };

  const applyWallpaperMode = async (mode: 'illustration' | 'duo' | 'mosaic') => {
    setBusy(true);
    try {
      const r = await fetch('/api/windows/wallpaper', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ mode }),
      });
      const d = await r.json();
      if (d.state) {
        setState(d.state);
        applyPaletteToCss(d.state.palette);
      }
      notify(`✨ Thème Windows 11 (${mode}) & couleur d'accent appliqués !`);
    } finally {
      setBusy(false);
    }
  };

  const uploadPhotosWithOwner = (files: FileList | null, owner: 'p1' | 'p2') => {
    if (!files || files.length === 0 || !state) return;
    Array.from(files).forEach((file) => {
      const reader = new FileReader();
      reader.onload = async () => {
        const r = await fetch('/api/photos', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            pairingCode: state.pairing.code,
            caption: file.name.replace(/\.[^.]+$/, ''),
            imageDataUrl: String(reader.result),
            setAsFavorite: true,
            owner,
          }),
        });
        const d = await r.json();
        if (d.state) {
          setState(d.state);
          setSlideIdx(0);
          notify(`📸 Photo ajoutée en ${owner === 'p1' ? 'J1 · Moi' : 'J2 · Elle'} !`);
        }
      };
      reader.readAsDataURL(file);
    });
  };

  const mutatePhoto = async (endpoint: string, photoId: string) => {
    const r = await fetch(endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ photoId }),
    });
    const d = await r.json();
    if (d.state) {
      setState(d.state);
      applyPaletteToCss(d.state.palette);
    }
  };

  const applyRemoteConfig = async (action?: string) => {
    setBusy(true);
    try {
      const r = await fetch('/api/remote-config', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          mode: action === 'start_tunnel' ? 'tunnel' : remoteMode,
          action,
          customPublicUrl: customUrl,
          supabaseUrl: sbUrl,
          supabaseAnonKey: sbKey,
          hostedCompanionBaseUrl: hostedUrl,
        }),
      });
      const d = await r.json();
      if (d.state) setState(d.state);
      notify(d.pairing?.tunnelError ? `⚠️ ${d.pairing.tunnelError}` : '✓ Liaison & QR Code mis à jour !');
    } finally {
      setBusy(false);
    }
  };

  const currentCardPhoto = cardPhotos.length > 0 ? cardPhotos[slideIdx % cardPhotos.length] : null;
  const q = startSearch.trim().toLowerCase();
  const filteredPinned = WIN_PINNED_APPS.filter(
    (a) => !q || a.title.toLowerCase().includes(q) || a.subtitle.toLowerCase().includes(q)
  );
  const filteredSystemApps = winApps.filter(
    (a) => !q || a.title.toLowerCase().includes(q) || a.subtitle.toLowerCase().includes(q)
  );
  const showAllAppsGrid = startTab === 'all' || q.length > 0;

  return (
    <div
      ref={stageRef}
      className={`win11-stage ${isShellMode ? 'shell-mode' : ''}`}
      onClick={() => {
        if (startMenuOpen) setStartMenuOpen(false);
        if (decorDrawerOpen) setDecorDrawerOpen(false);
      }}
    >
      {toast && <div className="win11-toast">{toast}</div>}

      {/* 1. LANGUETTE CŒUR RÉTRACTÉE EN HAUT AU CENTRE (Design Linux v2.2.0) */}
      <button
        data-hit-widget="true"
        className={`top-heart-tab ${decorDrawerOpen ? 'open' : ''}`}
        onClick={(e) => {
          e.stopPropagation();
          setDecorDrawerOpen((o) => !o);
        }}
      >
        <VectorIcon name="heart" size={14} color="var(--win-accent)" />
        <span className="tab-label">Votre décor</span>
      </button>

      {/* TIROIR DÉPLIABLE "VOTRE DÉCOR, À CHACUN SA FAÇON" */}
      {decorDrawerOpen && (
        <div className="decor-drawer" onClick={(e) => e.stopPropagation()}>
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: 12 }}>
            <div>
              <div className="win11-kicker" style={{ fontSize: 10, color: '#DDB6C8' }}>
                VOTRE DÉCOR, À CHACUN SA FAÇON
              </div>
              <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 24, fontWeight: 400, marginTop: 2 }}>
                Un fond qui parle de vous.
              </h3>
            </div>
            <div style={{ display: 'flex', gap: 6 }}>
              <button
                className={`pill-btn ${editWidgetsMode ? 'active' : ''}`}
                onClick={() => {
                  setEditWidgetsMode((v) => !v);
                  setDecorDrawerOpen(false);
                }}
              >
                ✥ Déplacer les widgets
              </button>
              <button className="pill-btn" onClick={() => setDecorDrawerOpen(false)}>
                ×
              </button>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 10, marginBottom: 12 }}>
            {(
              [
                ['illustration', 'Illustration'],
                ['duo', 'Duo (Moi + Elle)'],
                ['mosaic', 'Mosaïque'],
              ] as const
            ).map(([k, lbl]) => (
              <button
                key={k}
                disabled={busy}
                className={`pill-btn ${(state?.wallpaperMode || 'illustration') === k ? 'active' : ''}`}
                style={{ height: 34 }}
                onClick={() => applyWallpaperMode(k)}
              >
                {lbl}
              </button>
            ))}
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap', marginBottom: 12 }}>
            <button
              className={`pill-btn ${decorOwnerFilter === 'all' ? 'active' : ''}`}
              onClick={() => setDecorOwnerFilter('all')}
            >
              Tous ({allPhotos.length})
            </button>
            <button
              className="pill-btn"
              style={{
                background: decorOwnerFilter === 'p1' ? '#C5B4E3' : undefined,
                color: decorOwnerFilter === 'p1' ? '#241928' : undefined,
              }}
              onClick={() => setDecorOwnerFilter('p1')}
            >
              J1 · Moi ({p1Photos.length})
            </button>
            <button
              className={`pill-btn ${decorOwnerFilter === 'p2' ? 'active' : ''}`}
              onClick={() => setDecorOwnerFilter('p2')}
            >
              J2 · Elle ({p2Photos.length})
            </button>

            <div style={{ flex: 1 }} />

            <label
              className="accent-btn"
              style={{ background: '#C5B4E3', color: '#241928', padding: '6px 12px', cursor: 'pointer' }}
            >
              + Moi
              <input
                type="file"
                accept="image/*"
                multiple
                hidden
                onChange={(e) => uploadPhotosWithOwner(e.target.files, 'p1')}
              />
            </label>
            <label className="accent-btn" style={{ padding: '6px 12px', cursor: 'pointer' }}>
              + Elle
              <input
                type="file"
                accept="image/*"
                multiple
                hidden
                onChange={(e) => uploadPhotosWithOwner(e.target.files, 'p2')}
              />
            </label>
          </div>

          <div className="decor-thumb-grid">
            {decorPhotos.length === 0 ? (
              <div style={{ gridColumn: '1 / -1', textAlign: 'center', alignSelf: 'center', fontSize: 12, color: 'var(--win-muted)' }}>
                Aucune photo dans cette catégorie — utilise « + Moi » ou « + Elle ».
              </div>
            ) : (
              decorPhotos.map((p, idx) => {
                const isP1 = p.owner === 'p1';
                return (
                  <div
                    key={p.id}
                    className={`decor-thumb ${isP1 ? 'p1' : 'p2'}`}
                    onClick={() => mutatePhoto('/api/photos/promote', p.id)}
                    title="Cliquer pour définir comme photo principale (★)"
                  >
                    <img src={p.imageUrl} alt={p.caption} />
                    {idx === 0 && (
                      <span
                        style={{
                          position: 'absolute',
                          top: 4,
                          left: 4,
                          width: 18,
                          height: 18,
                          borderRadius: 9,
                          background: 'rgba(35,25,38,0.88)',
                          color: 'var(--win-accent)',
                          fontSize: 10,
                          display: 'inline-flex',
                          alignItems: 'center',
                          justifyContent: 'center',
                        }}
                      >
                        ★
                      </span>
                    )}
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        mutatePhoto('/api/photos/toggle-owner', p.id);
                      }}
                      style={{
                        position: 'absolute',
                        left: 4,
                        bottom: 4,
                        border: 'none',
                        borderRadius: 6,
                        padding: '2px 6px',
                        fontSize: 9,
                        fontWeight: 700,
                        cursor: 'pointer',
                        background: isP1 ? '#C5B4E3' : '#EAB5CA',
                        color: '#241928',
                      }}
                    >
                      {isP1 ? 'J1 · Moi' : 'J2 · Elle'}
                    </button>
                    <button
                      type="button"
                      className="remove-btn"
                      onClick={(e) => {
                        e.stopPropagation();
                        mutatePhoto('/api/photos/remove', p.id);
                      }}
                    >
                      ×
                    </button>
                  </div>
                );
              })
            )}
          </div>

          <div style={{ fontSize: 11, color: '#CBB6C3', marginTop: 10 }}>
            Duo place Moi à gauche et Elle à droite ; change le vrai fond &amp; la couleur d&apos;accent Windows 11.
          </div>
        </div>
      )}

      {/* BANNIÈRE MODE ÉDITION DES WIDGETS */}
      {editWidgetsMode && (
        <div data-hit-widget="true" className="edit-mode-banner" onClick={(e) => e.stopPropagation()}>
          <span>✥ Mode Édition : glisse les widgets librement sur ton bureau Windows 11</span>
          <button
            className="pill-btn"
            onClick={() => {
              setOffsets(DEFAULT_OFFSETS);
              notify('Positions des widgets réinitialisées.');
            }}
          >
            ↺ Réinitialiser
          </button>
          <button className="accent-btn" style={{ padding: '6px 14px' }} onClick={() => setEditWidgetsMode(false)}>
            ✓ Terminer
          </button>
        </div>
      )}

      {/* 2. EN-TÊTE ÉDITORIAL & HORLOGE (WIDGETS INDÉPENDANTS ANCRÉS SUR LE BUREAU) */}
      <header className="win11-header">
        <div
          data-hit-widget="true"
          className={`desktop-widget ${editWidgetsMode ? 'editable' : ''}`}
          style={widgetStyle('header')}
          onMouseDown={(e) => startDragging('header', e)}
        >
          <div className="win11-kicker">TOI &amp; MOI &nbsp;/&nbsp; NOTRE ESPACE</div>
          <h1 className="win11-headline">
            Un peu de nous,
            <br />
            partout.
          </h1>
        </div>

        <div
          data-hit-widget="true"
          className={`win11-clock-col desktop-widget ${editWidgetsMode ? 'editable' : ''}`}
          style={widgetStyle('clock')}
          onMouseDown={(e) => startDragging('clock', e)}
        >
          <div className="win11-clock">{clockText}</div>
          <div className="win11-date">{dateText}</div>
          <div className="win11-tagline">{taglineText}</div>
        </div>
      </header>

      {/* 3. CORPS PRINCIPAL : WIDGET MESSAGE + WIDGET PHOTO 16PX + WIDGET MÉDIA */}
      <main className="win11-main">
        {/* WIDGET MESSAGE DU MATIN */}
        <section
          className={`left-col desktop-widget ${editWidgetsMode ? 'editable' : ''}`}
          style={widgetStyle('morning')}
          onMouseDown={(e) => startDragging('morning', e)}
        >
          <div data-hit-widget="true" className="mica-card morning-card">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                <span
                  style={{
                    width: 32,
                    height: 32,
                    borderRadius: 10,
                    background: 'var(--win-accent)',
                    color: 'var(--win-accent-text)',
                    display: 'inline-flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <VectorIcon name="heart" size={16} color="var(--win-accent-text)" />
                </span>
                <span className="win11-kicker">TOI &amp; MOI</span>
              </div>
              <span
                style={{
                  background: 'var(--win-pill)',
                  padding: '6px 14px',
                  borderRadius: 999,
                  fontSize: 12,
                  color: '#F2E6EC',
                }}
              >
                {latestMsg.timeBadge}
              </span>
            </div>

            <div>
              <h2 style={{ fontFamily: 'var(--font-serif)', fontSize: 32, fontWeight: 400 }}>
                Le mot de ce matin
              </h2>
              <p style={{ fontSize: 13, color: 'var(--win-muted)', marginTop: 4 }}>{latestMsg.senderNote}</p>
            </div>

            <blockquote className="quote-display">« {latestMsg.body} »</blockquote>

            <div
              style={{
                borderTop: '1px solid var(--win-border)',
                paddingTop: 12,
                display: 'flex',
                alignItems: 'center',
                gap: 12,
                fontSize: 12,
              }}
            >
              <span style={{ color: 'var(--win-muted)' }}>À garder près de soi.</span>
              <div style={{ flex: 1 }} />
              {isDeviceLinked && (
                <button
                  className="pill-btn"
                  style={{ borderRadius: 999, color: 'var(--win-accent)' }}
                  onClick={() => {
                    setShowHelpSlides(false);
                    setShowPairingModal(true);
                  }}
                >
                  ♡ Liaison
                </button>
              )}
              <button
                style={{
                  background: 'none',
                  border: 'none',
                  color: '#EAE0E5',
                  fontSize: 13,
                  fontWeight: 500,
                  cursor: 'pointer',
                }}
                onClick={() => setShowHistoryModal(true)}
              >
                Tous les messages
              </button>
            </div>
          </div>

          {!isDeviceLinked && (
            <div
              data-hit-widget="true"
              className="mica-card"
              style={{
                padding: '18px 24px',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 16,
              }}
            >
              <div>
                <div style={{ fontSize: 16, fontWeight: 600 }}>Un rendez-vous chaque matin</div>
                <div style={{ fontSize: 12, color: 'var(--win-muted)', marginTop: 4, lineHeight: 1.35 }}>
                  Elle t&apos;écrit depuis son téléphone (ToiEtMoi.apk).
                  <br />
                  Son message apparaît sur ton bureau Windows 11.
                </div>
              </div>
              <button
                className="accent-btn"
                style={{ padding: '12px 18px', borderRadius: 12, flexShrink: 0 }}
                onClick={() => {
                  setShowHelpSlides(false);
                  setShowPairingModal(true);
                }}
              >
                Relier nos appareils
              </button>
            </div>
          )}
        </section>

        {/* WIDGETS DROITE : PHOTO 16PX + MÉDIA WINDOWS */}
        <section className="right-col">
          <div
            data-hit-widget="true"
            className={`mica-card photo-card-v2 desktop-widget ${editWidgetsMode ? 'editable' : ''}`}
            style={widgetStyle('photos')}
            onMouseDown={(e) => startDragging('photos', e)}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: 5 }}>
              <span className="win11-kicker" style={{ fontSize: 10, color: 'var(--win-accent)' }}>
                LES PHOTOS QUI COMPTENT
              </span>
              <div style={{ flex: 1 }} />
              {(
                [
                  ['all', 'Tous'],
                  ['p1', 'Moi'],
                  ['p2', 'Elle'],
                ] as const
              ).map(([k, lbl]) => {
                const active = cardOwnerFilter === k;
                return (
                  <button
                    key={k}
                    onClick={() => {
                      setCardOwnerFilter(k);
                      setSlideIdx(0);
                    }}
                    style={{
                      border: 'none',
                      borderRadius: 6,
                      padding: '3px 8px',
                      fontSize: 10,
                      fontWeight: active ? 600 : 400,
                      cursor: 'pointer',
                      background: active ? (k === 'p1' ? '#C5B4E3' : 'var(--win-accent)') : 'var(--win-pill)',
                      color: active ? 'var(--win-accent-text)' : '#D6C4CE',
                    }}
                  >
                    {lbl}
                  </button>
                );
              })}
            </div>

            <div
              className="photo-rect-stage"
              onClick={() => {
                if (editWidgetsMode) return;
                if (cardPhotos.length > 1) {
                  setSlideIdx((i) => (i + 1) % cardPhotos.length);
                } else {
                  setDecorDrawerOpen(true);
                }
              }}
            >
              {currentCardPhoto ? (
                <img
                  key={currentCardPhoto.id}
                  src={currentCardPhoto.imageUrl}
                  alt={currentCardPhoto.caption}
                  className="real-photo"
                />
              ) : (
                <img
                  src="/desktop/assets/couple-heart-illustration.svg"
                  alt="Toi & moi illustration"
                  className="illus-couple"
                />
              )}

              <span className="photo-stage-badge">
                {currentCardPhoto
                  ? `${currentCardPhoto.owner === 'p1' ? 'J1 · Moi' : 'J2 · Elle'} · ${(slideIdx % cardPhotos.length) + 1}/${cardPhotos.length}`
                  : 'Fond illustré'}
              </span>
            </div>

            <div style={{ fontFamily: 'var(--font-serif)', fontSize: 25, color: '#FFF1F6' }}>
              Toi, tout simplement.
            </div>

            <label className="accent-btn" style={{ width: '100%', padding: '10px 14px', cursor: 'pointer' }}>
              Choisir les photos affichées
              <input
                type="file"
                accept="image/*"
                multiple
                hidden
                onChange={(e) =>
                  uploadPhotosWithOwner(e.target.files, cardOwnerFilter === 'p1' ? 'p1' : 'p2')
                }
              />
            </label>

            <div style={{ fontSize: 11, color: '#D7BECB' }}>
              Chaque appareil garde ses propres photos.
            </div>
          </div>

          <div
            data-hit-widget="true"
            className={`mica-card desktop-widget ${editWidgetsMode ? 'editable' : ''}`}
            style={{
              ...widgetStyle('media'),
              padding: '13px 18px',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: 12,
            }}
            onMouseDown={(e) => startDragging('media', e)}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: 11 }}>
              <span
                style={{
                  width: 36,
                  height: 36,
                  borderRadius: 10,
                  background: 'var(--win-pill)',
                  color: 'var(--win-accent)',
                  display: 'inline-flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <VectorIcon name="music" size={17} color="var(--win-accent)" />
              </span>
              <div>
                <div style={{ fontSize: 13, fontWeight: 600 }}>Votre playlist à deux</div>
                <div style={{ fontSize: 11, color: 'var(--win-muted)' }}>Une bande-son pour nous.</div>
              </div>
            </div>
            <div style={{ display: 'flex', gap: 6 }}>
              <button className="pill-btn" style={{ padding: '7px 10px' }} onClick={() => launchWinApp('media_prev')}>
                <VectorIcon name="prev" size={14} />
              </button>
              <button
                className="accent-btn"
                style={{ borderRadius: 999, padding: '7px 12px' }}
                onClick={() => launchWinApp('media_play_pause')}
              >
                <VectorIcon name="play" size={14} color="var(--win-accent-text)" />
              </button>
              <button className="pill-btn" style={{ padding: '7px 10px' }} onClick={() => launchWinApp('media_next')}>
                <VectorIcon name="next" size={14} />
              </button>
            </div>
          </div>
        </section>
      </main>

      {/* MENU FLOTTANT "TOI & MOI" (invoqué depuis le Dock, l'icône barre système ou Ctrl+Shift+Espace) */}
      {startMenuOpen && (
        <div className="win11-start-flyout" onClick={(e) => e.stopPropagation()}>
          <div style={{ display: 'grid', gridTemplateColumns: '236px 1fr', gap: 18 }}>
            <div
              style={{
                background: 'linear-gradient(155deg, rgba(114,86,102,0.45) 0%, rgba(36,27,44,0.92) 100%)',
                borderRadius: 16,
                padding: 16,
                border: '1px solid var(--win-border)',
                display: 'flex',
                flexDirection: 'column',
                justifyContent: 'space-between',
                gap: 10,
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span className="win11-kicker" style={{ fontSize: 9 }}>
                  NOTRE ESPACE
                </span>
                <VectorIcon name="heart" size={15} color="var(--win-accent)" />
              </div>

              <div
                className="photo-rect-stage"
                style={{ minHeight: 155, position: 'relative' }}
                onClick={() => {
                  setStartMenuOpen(false);
                  setDecorDrawerOpen(true);
                }}
              >
                {currentCardPhoto ? (
                  <img src={currentCardPhoto.imageUrl} alt={currentCardPhoto.caption} className="real-photo" />
                ) : (
                  <img
                    src="/desktop/assets/couple-heart-illustration.svg"
                    alt="Toi & moi"
                    className="illus-couple"
                  />
                )}
              </div>

              <label className="accent-btn" style={{ padding: '8px 12px', fontSize: 11, cursor: 'pointer' }}>
                {currentCardPhoto ? 'Changer la photo' : 'Ajouter une photo'}
                <input
                  type="file"
                  accept="image/*"
                  hidden
                  onChange={(e) => uploadPhotosWithOwner(e.target.files, 'p2')}
                />
              </label>

              <div>
                {editingTitle ? (
                  <div style={{ display: 'flex', gap: 6 }}>
                    <input
                      className="win11-input"
                      style={{ padding: '6px 9px', fontSize: 13 }}
                      value={titleDraft}
                      maxLength={40}
                      autoFocus
                      onChange={(e) => setTitleDraft(e.target.value)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter') saveCoupleTitle();
                        if (e.key === 'Escape') setEditingTitle(false);
                      }}
                    />
                    <button className="accent-btn" style={{ padding: '6px 10px' }} onClick={saveCoupleTitle}>
                      OK
                    </button>
                  </div>
                ) : (
                  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
                    <div style={{ fontFamily: 'var(--font-serif)', fontSize: 26, lineHeight: 1.1 }}>
                      {state?.coupleTitle || 'Toi & moi'}
                    </div>
                    <button
                      className="pill-btn"
                      style={{ padding: '3px 8px', fontSize: 10 }}
                      onClick={() => {
                        setTitleDraft(state?.coupleTitle || 'Toi & moi');
                        setEditingTitle(true);
                      }}
                    >
                      Modifier
                    </button>
                  </div>
                )}
                <div style={{ fontSize: 12, color: 'var(--win-muted)', marginTop: 3 }}>Notre petit univers.</div>
              </div>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                <input
                  className="win11-input"
                  placeholder="Rechercher une application Windows 11..."
                  value={startSearch}
                  onChange={(e) => setStartSearch(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      if (showAllAppsGrid && filteredSystemApps.length > 0) {
                        launchStartShortcut(filteredSystemApps[0]);
                      } else if (filteredPinned.length > 0) {
                        launchWinApp(filteredPinned[0].id, filteredPinned[0].title);
                      }
                    }
                  }}
                  autoFocus
                />
                <button
                  className={`pill-btn ${startTab === 'favorites' && !q ? 'active' : ''}`}
                  onClick={() => setStartTab('favorites')}
                >
                  Favoris
                </button>
                <button
                  className={`pill-btn ${startTab === 'all' ? 'active' : ''}`}
                  onClick={() => setStartTab('all')}
                >
                  Toutes ({winApps.length})
                </button>
              </div>

              {showAllAppsGrid ? (
                <div className="start-apps-scroll">
                  {filteredSystemApps.length === 0 ? (
                    <div style={{ gridColumn: '1 / -1', textAlign: 'center', padding: 24, fontSize: 12, color: 'var(--win-muted)' }}>
                      Aucune application Windows trouvée pour « {startSearch} ».
                    </div>
                  ) : (
                    filteredSystemApps.map((app) => (
                      <button
                        key={app.id}
                        className="pill-btn"
                        style={{ display: 'flex', flexDirection: 'column', alignItems: 'flex-start', padding: '9px 11px', textAlign: 'left', gap: 2 }}
                        onClick={() => launchStartShortcut(app)}
                      >
                        <div style={{ fontSize: 12, fontWeight: 600, width: '100%', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                          {app.title}
                        </div>
                        <div style={{ fontSize: 10, color: 'var(--win-muted)', width: '100%', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                          {app.subtitle}
                        </div>
                      </button>
                    ))
                  )}
                </div>
              ) : (
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 9 }}>
                  {filteredPinned.map((app) => (
                    <button
                      key={app.id}
                      className="pill-btn"
                      style={{ display: 'flex', alignItems: 'center', gap: 10, padding: 11, textAlign: 'left' }}
                      onClick={() => launchWinApp(app.id, app.title)}
                    >
                      <VectorIcon name={app.icon} size={18} color={app.color} />
                      <div>
                        <div style={{ fontSize: 12, fontWeight: 600 }}>{app.title}</div>
                        <div style={{ fontSize: 10, color: 'var(--win-muted)' }}>{app.subtitle}</div>
                      </div>
                    </button>
                  ))}
                </div>
              )}

              <button
                className="pill-btn"
                style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '11px 14px' }}
                onClick={() => launchWinApp('souvenirs', 'Nos souvenirs')}
              >
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: 8 }}>
                  <VectorIcon name="image" size={15} color="var(--win-accent)" />
                  Nos souvenirs — Dossier Images ({allPhotos.length} photos)
                </span>
                <span style={{ color: 'var(--win-accent)' }}>Ouvrir ›</span>
              </button>

              <div
                style={{
                  borderTop: '1px solid var(--win-border)',
                  paddingTop: 11,
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                }}
              >
                <span style={{ fontSize: 11, color: 'var(--win-mint)' }}>● Bureau Windows 11 · {state?.coupleTitle || 'Toi & moi'}</span>
                <div style={{ display: 'flex', gap: 8 }}>
                  <button
                    className="pill-btn"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                    onClick={() => launchWinApp('lock', 'Verrouillage')}
                  >
                    <VectorIcon name="lock" size={13} /> Verrouiller
                  </button>
                  <button
                    className="pill-btn"
                    style={{ display: 'inline-flex', alignItems: 'center', gap: 6 }}
                    onClick={() => launchWinApp('sleep', 'Veille')}
                  >
                    <VectorIcon name="moon" size={13} /> Veille
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* En mode navigateur standalone uniquement : barre factice Windows 11 (en mode Shell natif, DockWindow est déjà affichée en bas) */}
      {!isShellMode && (
        <footer className="win11-taskbar" onClick={(e) => e.stopPropagation()}>
          <div className="tb-group">
            <span className="pill-btn active" style={{ cursor: 'default' }}>
              01 &nbsp; {state?.coupleTitle || 'Notre espace'}
            </span>
          </div>

          <div className="tb-group" style={{ justifyContent: 'center' }}>
            <button
              className="tb-icon start-heart"
              title="Menu Démarrer Toi & moi"
              onClick={() => setStartMenuOpen((o) => !o)}
            >
              <VectorIcon name="heart" size={17} color="var(--win-accent-text)" />
            </button>
            {WIN_PINNED_APPS.map((app) => (
              <button
                key={app.id}
                className="tb-icon"
                title={app.title}
                onClick={() => launchWinApp(app.id, app.title)}
              >
                <VectorIcon name={app.icon} size={17} color={app.color} />
              </button>
            ))}
          </div>

          <div className="tb-group" style={{ justifyContent: 'flex-end', fontSize: 12 }}>
            <button
              className="pill-btn"
              onClick={() => {
                setShowHelpSlides(true);
                setShowPairingModal(true);
              }}
            >
              ? Aide
            </button>
            <div style={{ textAlign: 'right', lineHeight: 1.15, marginLeft: 4 }}>
              <div style={{ fontWeight: 600 }}>{clockText}</div>
              <div style={{ fontSize: 10, color: 'var(--win-muted)' }}>{dateText}</div>
            </div>
          </div>
        </footer>
      )}

      {/* MODALE : RELIER NOS APPAREILS + SLIDES D'AIDE ILLUSTRÉS */}
      {showPairingModal && (
        <div className="win11-modal-backdrop" onClick={() => setShowPairingModal(false)}>
          <div className="win11-modal" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <div>
                <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 24, fontWeight: 400 }}>
                  Relier nos appareils (Windows 11 ↔ ToiEtMoi.apk)
                </h3>
                <p style={{ fontSize: 12, color: 'var(--win-muted)' }}>
                  Exactement le même protocole sécurisé et la même APK Android.
                </p>
              </div>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  className={`pill-btn ${showHelpSlides ? 'active' : ''}`}
                  onClick={() => setShowHelpSlides((v) => !v)}
                >
                  {showHelpSlides ? '← Retour QR' : '? Slides d’aide'}
                </button>
                <button className="pill-btn" onClick={() => setShowPairingModal(false)}>
                  ×
                </button>
              </div>
            </div>

            {showHelpSlides ? (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <span className="win11-kicker" style={{ fontSize: 10, color: 'var(--win-accent)' }}>
                    {WIN_HELP_SLIDES[helpSlideIdx].kicker}
                  </span>
                  <div style={{ display: 'flex', gap: 6 }}>
                    {WIN_HELP_SLIDES.map((_, idx) => (
                      <span
                        key={idx}
                        onClick={() => setHelpSlideIdx(idx)}
                        style={{
                          height: 7,
                          width: helpSlideIdx === idx ? 22 : 7,
                          borderRadius: 99,
                          background: helpSlideIdx === idx ? 'var(--win-accent)' : 'rgba(255,255,255,0.2)',
                          cursor: 'pointer',
                        }}
                      />
                    ))}
                  </div>
                </div>

                <h4 style={{ fontFamily: 'var(--font-serif)', fontSize: 21, fontWeight: 400 }}>
                  {WIN_HELP_SLIDES[helpSlideIdx].title}
                </h4>

                <div
                  style={{
                    height: 136,
                    borderRadius: 16,
                    background: '#1B1522',
                    border: '1px solid var(--win-border)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    padding: 8,
                  }}
                >
                  <img
                    src={WIN_HELP_SLIDES[helpSlideIdx].image}
                    alt={WIN_HELP_SLIDES[helpSlideIdx].title}
                    style={{ maxHeight: '100%', maxWidth: '100%', objectFit: 'contain' }}
                  />
                </div>

                {WIN_HELP_SLIDES[helpSlideIdx].rows.map((row) => (
                  <div
                    key={row.title}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 12,
                      padding: 12,
                      borderRadius: 13,
                      background: 'rgba(18, 13, 24, 0.76)',
                      border: '1px solid var(--win-border)',
                    }}
                  >
                    <span
                      style={{
                        width: 34,
                        height: 34,
                        borderRadius: 10,
                        background: 'var(--win-accent)',
                        color: 'var(--win-accent-text)',
                        display: 'inline-flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontWeight: 700,
                        fontSize: 10,
                        flexShrink: 0,
                      }}
                    >
                      {row.badge}
                    </span>
                    <div>
                      <div style={{ fontSize: 12, fontWeight: 600 }}>{row.title}</div>
                      <div style={{ fontSize: 11, color: 'var(--win-muted)', marginTop: 2 }}>{row.desc}</div>
                    </div>
                  </div>
                ))}

                <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 4 }}>
                  <button
                    className="pill-btn"
                    disabled={helpSlideIdx === 0}
                    onClick={() => setHelpSlideIdx((i) => Math.max(0, i - 1))}
                  >
                    ← Précédent
                  </button>
                  <button
                    className="accent-btn"
                    onClick={() =>
                      helpSlideIdx < WIN_HELP_SLIDES.length - 1
                        ? setHelpSlideIdx((i) => i + 1)
                        : setShowHelpSlides(false)
                    }
                  >
                    {helpSlideIdx < WIN_HELP_SLIDES.length - 1 ? 'Étape suivante →' : 'Configurer maintenant'}
                  </button>
                </div>
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
                <div style={{ display: 'grid', gridTemplateColumns: 'repeat(4, 1fr)', gap: 8 }}>
                  {(
                    [
                      ['lan', 'Wi-Fi Local'],
                      ['tunnel', 'Tunnel HTTPS'],
                      ['supabase', 'Cloud 24h'],
                      ['custom', 'Tailscale / URL'],
                    ] as const
                  ).map(([key, label]) => (
                    <button
                      key={key}
                      className={`pill-btn ${remoteMode === key ? 'active' : ''}`}
                      onClick={() => {
                        setRemoteMode(key);
                        if (key === 'lan') applyRemoteConfig();
                      }}
                    >
                      {label}
                    </button>
                  ))}
                </div>

                {remoteMode === 'tunnel' && (
                  <button
                    className="accent-btn"
                    disabled={busy}
                    onClick={() => applyRemoteConfig('start_tunnel')}
                  >
                    Activer le Tunnel HTTPS Cloudflare &amp; Générer QR
                  </button>
                )}

                {remoteMode === 'custom' && (
                  <div style={{ display: 'flex', gap: 8 }}>
                    <input
                      className="win11-input"
                      value={customUrl}
                      onChange={(e) => setCustomUrl(e.target.value)}
                      placeholder="https://mon-pc.tailXXXX.ts.net"
                    />
                    <button className="accent-btn" disabled={busy} onClick={() => applyRemoteConfig()}>
                      Appliquer
                    </button>
                  </div>
                )}

                {remoteMode === 'supabase' && (
                  <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
                    <input
                      className="win11-input"
                      value={sbUrl}
                      onChange={(e) => setSbUrl(e.target.value)}
                      placeholder="Supabase Project URL (https://xxx.supabase.co)"
                    />
                    <input
                      className="win11-input"
                      type="password"
                      value={sbKey}
                      onChange={(e) => setSbKey(e.target.value)}
                      placeholder="Supabase Anon Public Key"
                    />
                    <input
                      className="win11-input"
                      value={hostedUrl}
                      onChange={(e) => setHostedUrl(e.target.value)}
                      placeholder="URL PWA hébergée (optionnel)"
                    />
                    <button className="accent-btn" disabled={busy} onClick={() => applyRemoteConfig()}>
                      Enregistrer Cloud 24h &amp; QR
                    </button>
                  </div>
                )}

                <div style={{ display: 'flex', gap: 16, alignItems: 'center', marginTop: 4 }}>
                  <div
                    style={{
                      background: '#FAF5F7',
                      padding: 12,
                      borderRadius: 18,
                      border: '3px solid var(--win-accent)',
                    }}
                  >
                    {qrDataUrl && <img src={qrDataUrl} alt="QR Code" style={{ width: 168, height: 168, display: 'block' }} />}
                  </div>
                  <div style={{ flex: 1, display: 'flex', flexDirection: 'column', gap: 10 }}>
                    <div
                      style={{
                        background: 'rgba(18,13,24,0.75)',
                        padding: 12,
                        borderRadius: 12,
                        border: '1px solid var(--win-border)',
                      }}
                    >
                      <div style={{ fontSize: 11, color: 'var(--win-muted)' }}>Code secret couple :</div>
                      <div style={{ fontSize: 15, fontWeight: 700, color: 'var(--win-accent)', marginTop: 2 }}>
                        {state?.pairing?.code || 'TOI-MOI-2711'}
                      </div>
                      <div style={{ fontSize: 11, color: '#dcd0d7', wordBreak: 'break-all', marginTop: 6 }}>
                        {qrUrl}
                      </div>
                    </div>
                    <div style={{ display: 'flex', gap: 8 }}>
                      <button
                        className="accent-btn"
                        style={{ flex: 1 }}
                        onClick={() => {
                          navigator.clipboard.writeText(qrUrl);
                          notify('✓ Lien copié pour ToiEtMoi.apk !');
                        }}
                      >
                        Copier le lien
                      </button>
                      <button className="pill-btn" onClick={() => applyRemoteConfig('regenerate_code')}>
                        ↻ Nouveau code
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            )}
          </div>
        </div>
      )}

      {/* MODALE : HISTORIQUE DES MESSAGES + ÉCRIRE UN MOT DEPUIS CE PC */}
      {showHistoryModal && (
        <div className="win11-modal-backdrop" onClick={() => setShowHistoryModal(false)}>
          <div className="win11-modal" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 24, fontWeight: 400 }}>
                Tous les messages du matin
              </h3>
              <button className="pill-btn" onClick={() => setShowHistoryModal(false)}>
                ×
              </button>
            </div>

            <form
              onSubmit={sendLocalMessage}
              style={{
                display: 'flex',
                flexDirection: 'column',
                gap: 8,
                padding: 14,
                borderRadius: 14,
                background: 'rgba(18, 13, 24, 0.72)',
                border: '1px solid var(--win-border)',
                marginBottom: 14,
              }}
            >
              <div className="win11-kicker" style={{ fontSize: 10, color: 'var(--win-accent)' }}>
                ÉCRIRE OU TESTER UN MOT DOUX DEPUIS CE PC
              </div>
              <textarea
                className="win11-input"
                rows={3}
                placeholder="Écris un message qui s'affichera sur ton bureau Windows 11..."
                value={localMsgBody}
                onChange={(e) => setLocalMsgBody(e.target.value)}
                style={{ resize: 'vertical' }}
              />
              <div style={{ display: 'flex', gap: 8 }}>
                <input
                  className="win11-input"
                  placeholder="Sous-titre (ex : Un message d'elle...)"
                  value={localMsgSender}
                  onChange={(e) => setLocalMsgSender(e.target.value)}
                />
                <button type="submit" className="accent-btn" disabled={busy || !localMsgBody.trim()} style={{ flexShrink: 0 }}>
                  Afficher sur le bureau
                </button>
              </div>
            </form>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              {(state?.messages || [latestMsg]).map((m) => (
                <div
                  key={m.id}
                  style={{
                    padding: 14,
                    borderRadius: 14,
                    background: 'rgba(18,13,24,0.75)',
                    border: '1px solid var(--win-border)',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 11, color: 'var(--win-accent)' }}>
                    <span>♡ {m.dateLabel}</span>
                    <span>{m.timeBadge}</span>
                  </div>
                  <div style={{ fontFamily: 'var(--font-serif)', fontSize: 17, marginTop: 6, whiteSpace: 'pre-line' }}>
                    « {m.body} »
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
