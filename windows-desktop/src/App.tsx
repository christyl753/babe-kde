import React, { useEffect, useRef, useState } from 'react';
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
  pairing: PairingInfo;
  latestMessage: MorningMessage;
  messages: MorningMessage[];
  photos: SouvenirPhoto[];
  wallpaperMode?: 'illustration' | 'duo' | 'mosaic';
  palette?: Record<string, string>;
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
      { badge: '📋', title: 'Copier le lien vers ToiEtMoi.apk', desc: 'Collez-le dans « Lien & Aide » de l’app Android : tout se remplit seul.' },
      { badge: '🔔', title: 'Notifications Toast Windows 11', desc: 'Chaque mot du matin déclenche une notification native Windows 11.' },
    ],
  },
  {
    kicker: 'ÉTAPE 3 / 3 · DÉCOR J1/J2 & ICÔNE MOBILE',
    title: 'Personnaliser votre univers à deux',
    image: '/desktop/assets/guide-03-mobile.svg',
    rows: [
      { badge: '♡', title: 'Languette « ♡ Votre décor » en haut', desc: 'Bascule le vrai fond Windows 11 (Illustration / Duo / Mosaïque) + couleur Windows.' },
      { badge: '✥', title: 'Widgets ancrés sur le bureau', desc: 'Restent derrière vos fenêtres ; déplaçables via « Déplacer les widgets ».' },
      { badge: 'APK', title: 'Icône Android personnalisée', desc: 'Dans ToiEtMoi.apk, choisissez Cœur Rose, Lune Dorée, Étoile ou Infini.' },
    ],
  },
];

const WIN_PINNED_APPS = [
  { id: 'browser', title: 'Navigateur', subtitle: 'Web Windows', icon: '🌐', color: '#C5B4E3' },
  { id: 'files', title: 'Explorateur', subtitle: 'Fichiers', icon: '📁', color: '#E8C187' },
  { id: 'terminal', title: 'Terminal', subtitle: 'Windows Terminal', icon: '>_', color: '#A3D9B8' },
  { id: 'music', title: 'Musique', subtitle: 'Lecteur Média', icon: '♫', color: '#EAB5CA' },
  { id: 'photos', title: 'Photos', subtitle: 'Galerie Win11', icon: '🖼', color: '#A7C7E7' },
  { id: 'settings', title: 'Paramètres', subtitle: 'Windows 11', icon: '⚙', color: '#DCD2D8' },
];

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

export default function App() {
  const isShellMode =
    new URLSearchParams(window.location.search).get('mode') === 'shell' ||
    Boolean((window as unknown as { chrome?: { webview?: unknown } }).chrome?.webview);

  const [state, setState] = useState<DesktopState | null>(null);
  const [clockText, setClockText] = useState('21:08');
  const [dateText, setDateText] = useState('Samedi 28 novembre');
  const [taglineText, setTaglineText] = useState('Une soirée dans notre petit univers.');

  // États UI fidèles au nouveau design Linux v2.2.0 sur vrai bureau Windows 11
  const [decorDrawerOpen, setDecorDrawerOpen] = useState(false);
  const [decorOwnerFilter, setDecorOwnerFilter] = useState<'all' | 'p1' | 'p2'>('all');
  const [cardOwnerFilter, setCardOwnerFilter] = useState<'all' | 'p1' | 'p2'>('all');
  const [startMenuOpen, setStartMenuOpen] = useState(false);
  const [startSearch, setStartSearch] = useState('');
  const [showPairingModal, setShowPairingModal] = useState(false);
  const [showHelpSlides, setShowHelpSlides] = useState(false);
  const [helpSlideIdx, setHelpSlideIdx] = useState(0);
  const [showHistoryModal, setShowHistoryModal] = useState(false);
  const [editWidgetsMode, setEditWidgetsMode] = useState(false);
  const [offsets, setOffsets] = useState<WidgetOffsets>(() => loadSavedOffsets());
  const [slideIdx, setSlideIdx] = useState(0);
  const [toast, setToast] = useState('');

  const dragRef = useRef<{ id: WidgetId; startX: number; startY: number; origX: number; origY: number } | null>(null);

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

  // Notifie le shell Win32 quand un menu/modale est ouvert pour accepter les clics/clavier au premier plan
  useEffect(() => {
    const webview = (window as unknown as { chrome?: { webview?: { postMessage: (v: unknown) => void } } }).chrome?.webview;
    if (!webview) return;
    const anyOverlayOpen = startMenuOpen || decorDrawerOpen || showPairingModal || showHistoryModal || editWidgetsMode;
    webview.postMessage({ type: anyOverlayOpen ? 'overlay_open' : 'overlay_closed' });
  }, [startMenuOpen, decorDrawerOpen, showPairingModal, showHistoryModal, editWidgetsMode]);

  // Écoute les actions du System Tray Windows 11 & raccourci Ctrl+Shift+Espace
  useEffect(() => {
    const webview = (window as unknown as {
      chrome?: {
        webview?: {
          addEventListener: (ev: string, cb: (e: { data: unknown }) => void) => void;
          removeEventListener: (ev: string, cb: (e: { data: unknown }) => void) => void;
        };
      };
    }).chrome?.webview;
    if (!webview) return;

    const onMsg = (ev: { data: unknown }) => {
      const payload = ev.data as { type?: string; action?: string };
      if (payload?.type !== 'shell_action') return;
      if (payload.action === 'toggle_start') {
        setStartMenuOpen((v) => !v);
      } else if (payload.action === 'toggle_decor') {
        setDecorDrawerOpen((v) => !v);
      } else if (payload.action === 'toggle_edit_mode') {
        setEditWidgetsMode((v) => !v);
      } else if (payload.action === 'open_pairing') {
        setShowHelpSlides(false);
        setShowPairingModal(true);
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

  // Drag & Drop des widgets en Mode Édition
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
    };
    window.addEventListener('mousemove', onMove);
    window.addEventListener('mouseup', onUp);
    return () => {
      window.removeEventListener('mousemove', onMove);
      window.removeEventListener('mouseup', onUp);
    };
  }, [editWidgetsMode]);

  const startDragging = (id: WidgetId, e: React.MouseEvent) => {
    if (!editWidgetsMode) return;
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
      setClockText(
        `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`
      );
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

  const applyPaletteToCss = (pal?: Record<string, string>) => {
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
  };

  const fetchState = async () => {
    try {
      const r = await fetch('/api/state');
      if (!r.ok) return;
      const data = (await r.json()) as DesktopState;
      setState(data);
      applyPaletteToCss(data.palette);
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

  const currentCardPhoto = cardPhotos.length > 0 ? cardPhotos[slideIdx % cardPhotos.length] : null;
  const filteredApps = WIN_PINNED_APPS.filter(
    (a) =>
      !startSearch.trim() ||
      a.title.toLowerCase().includes(startSearch.toLowerCase()) ||
      a.subtitle.toLowerCase().includes(startSearch.toLowerCase())
  );

  return (
    <div
      className={`win11-stage ${isShellMode ? 'shell-mode' : ''}`}
      onClick={() => {
        if (startMenuOpen) setStartMenuOpen(false);
        if (decorDrawerOpen) setDecorDrawerOpen(false);
      }}
    >
      {toast && <div className="win11-toast">{toast}</div>}

      {/* 1. LANGUETTE CŒUR RÉTRACTÉE EN HAUT AU CENTRE (Design Linux v2.2.0) */}
      <button
        className={`top-heart-tab ${decorDrawerOpen ? 'open' : ''}`}
        onClick={(e) => {
          e.stopPropagation();
          setDecorDrawerOpen((o) => !o);
        }}
      >
        <span style={{ fontSize: 14, fontWeight: 700 }}>♡</span>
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
        <div className="edit-mode-banner" onClick={(e) => e.stopPropagation()}>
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
          <div className="mica-card morning-card">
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
                    fontWeight: 700,
                  }}
                >
                  ♡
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
              className="mica-card"
              style={{
                padding: '20px 26px',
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
                style={{ padding: '12px 18px', borderRadius: 12 }}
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
                  fontSize: 16,
                }}
              >
                ♫
              </span>
              <div>
                <div style={{ fontSize: 13, fontWeight: 600 }}>Votre playlist à deux</div>
                <div style={{ fontSize: 11, color: 'var(--win-muted)' }}>Une bande-son pour nous.</div>
              </div>
            </div>
            <div style={{ display: 'flex', gap: 5 }}>
              <button className="pill-btn" onClick={() => launchWinApp('media_prev')}>
                ⏮
              </button>
              <button
                className="accent-btn"
                style={{ borderRadius: 999, padding: '7px 12px' }}
                onClick={() => launchWinApp('media_play_pause')}
              >
                ⏯
              </button>
              <button className="pill-btn" onClick={() => launchWinApp('media_next')}>
                ⏭
              </button>
            </div>
          </div>
        </section>
      </main>

      {/* MENU FLOTTANT "TOI & MOI" (invoqué par la pilule ♡, l'icône barre système ou Ctrl+Shift+Espace) */}
      {startMenuOpen && (
        <div className="win11-start-flyout" onClick={(e) => e.stopPropagation()}>
          <div style={{ display: 'grid', gridTemplateColumns: '220px 1fr', gap: 18 }}>
            <div
              style={{
                background: 'linear-gradient(155deg, rgba(114,86,102,0.45) 0%, rgba(36,27,44,0.92) 100%)',
                borderRadius: 16,
                padding: 16,
                border: '1px solid var(--win-border)',
                display: 'flex',
                flexDirection: 'column',
                justifyContent: 'space-between',
              }}
            >
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span className="win11-kicker" style={{ fontSize: 9 }}>
                  NOTRE ESPACE
                </span>
                <span style={{ color: 'var(--win-accent)' }}>♡</span>
              </div>

              <div
                className="photo-rect-stage"
                style={{ minHeight: 165, margin: '10px 0' }}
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

              <div>
                <div style={{ fontFamily: 'var(--font-serif)', fontSize: 28 }}>Toi &amp; moi</div>
                <div style={{ fontSize: 12, color: 'var(--win-muted)' }}>Notre petit univers.</div>
              </div>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 13 }}>
              <input
                className="win11-input"
                placeholder="🔍  Rechercher une application Windows 11..."
                value={startSearch}
                onChange={(e) => setStartSearch(e.target.value)}
                autoFocus
              />

              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 9 }}>
                {filteredApps.map((app) => (
                  <button
                    key={app.id}
                    className="pill-btn"
                    style={{ display: 'flex', alignItems: 'center', gap: 10, padding: 11, textAlign: 'left' }}
                    onClick={() => launchWinApp(app.id, app.title)}
                  >
                    <span style={{ fontSize: 17, color: app.color }}>{app.icon}</span>
                    <div>
                      <div style={{ fontSize: 12, fontWeight: 600 }}>{app.title}</div>
                      <div style={{ fontSize: 10, color: 'var(--win-muted)' }}>{app.subtitle}</div>
                    </div>
                  </button>
                ))}
              </div>

              <button
                className="pill-btn"
                style={{ display: 'flex', justifyContent: 'space-between', padding: '11px 14px' }}
                onClick={() => launchWinApp('souvenirs', 'Nos souvenirs')}
              >
                <span>🖼 &nbsp; Nos souvenirs — Dossier Images ({allPhotos.length} photos)</span>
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
                <span style={{ fontSize: 11, color: 'var(--win-mint)' }}>● Bureau Windows 11 · Toi &amp; moi</span>
                <div style={{ display: 'flex', gap: 8 }}>
                  <button className="pill-btn" onClick={() => launchWinApp('lock', 'Verrouillage')}>
                    🔒 Verrouiller
                  </button>
                  <button className="pill-btn" onClick={() => launchWinApp('sleep', 'Veille')}>
                    ☾ Veille
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* En mode Shell natif Windows 11 : la vraie barre des tâches Windows 11 est déjà juste en dessous !
          On affiche simplement une discrète pilule flottante ♡ Menu en bas à gauche. */}
      {isShellMode ? (
        <button
          className={`shell-launcher-fab ${startMenuOpen ? 'open' : ''}`}
          onClick={(e) => {
            e.stopPropagation();
            setStartMenuOpen((o) => !o);
          }}
          title="Ouvrir le menu Toi & moi (Ctrl+Shift+Espace)"
        >
          <span style={{ color: 'var(--win-accent)', fontWeight: 700, fontSize: 14 }}>♡</span>
          <span>Toi &amp; moi</span>
        </button>
      ) : (
        <footer className="win11-taskbar" onClick={(e) => e.stopPropagation()}>
          <div className="tb-group">
            <span className="pill-btn active" style={{ cursor: 'default' }}>
              01 &nbsp; Notre espace
            </span>
          </div>

          <div className="tb-group" style={{ justifyContent: 'center' }}>
            <button
              className="tb-icon start-heart"
              title="Menu Démarrer Toi & moi"
              onClick={() => setStartMenuOpen((o) => !o)}
            >
              ♡
            </button>
            {WIN_PINNED_APPS.map((app) => (
              <button
                key={app.id}
                className="tb-icon"
                title={app.title}
                style={{ color: app.color }}
                onClick={() => launchWinApp(app.id, app.title)}
              >
                {app.icon}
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
                        fontSize: 12,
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
                    🚀 Activer le Tunnel HTTPS Cloudflare &amp; Générer QR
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
                          notify('📋 Lien copié pour ToiEtMoi.apk !');
                        }}
                      >
                        📋 Copier le lien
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

      {/* MODALE : HISTORIQUE DES MESSAGES */}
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
