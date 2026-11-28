import React, { useEffect, useState } from 'react';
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

const WIN_HELP_SLIDES = [
  {
    kicker: 'ÉTAPE 1 / 3 · CHOISIR LE MODE WINDOWS 11',
    title: 'Relier votre PC Windows 11 à son téléphone',
    rows: [
      { badge: '01', title: 'Wi-Fi Local (0 config)', desc: 'Sous le même toit : choisissez Wi-Fi Local et scannez le QR code.' },
      { badge: '02', title: 'Tailscale HTTPS (Recommandé à distance)', desc: 'Lancez .\\scripts\\setup-tailscale-windows.ps1 pour une URL HTTPS fixe en 4G/5G.' },
      { badge: '03', title: 'Tunnel Cloudflare ou Cloud 24h', desc: 'Tunnel HTTPS gratuit en 1 clic ou votre projet Supabase gratuit même PC éteint.' },
    ],
  },
  {
    kicker: 'ÉTAPE 2 / 3 · QR CODE & TOIETMOI.APK',
    title: 'Envoyer le lien vers notre APK Android',
    rows: [
      { badge: 'QR', title: 'QR Code généré localement', desc: 'Aucun service tiers : votre code secret couple reste 100% privé.' },
      { badge: '📋', title: 'Copier le lien d’invitation', desc: 'Collez-le dans l’onglet « Lien & Aide » de ToiEtMoi.apk sur Android.' },
      { badge: '🔔', title: 'Notifications Toast Windows 11', desc: 'Chaque mot du matin (ou programmé à 07:30) déclenche une alerte native.' },
    ],
  },
  {
    kicker: 'ÉTAPE 3 / 3 · PERSONNALISATION FLUENT & MOBILE',
    title: 'Fond Windows adaptatif & icône mobile perso',
    rows: [
      { badge: '🖼', title: 'Tiroir Décor J1 · Moi / J2 · Elle', desc: 'Change le vrai fond d’écran Windows 11 (Illustration / Duo / Mosaïque) + palette Mica.' },
      { badge: '♡', title: 'Icône Android personnalisée', desc: 'Dans ToiEtMoi.apk, choisissez Cœur Rose, Lune Dorée, Étoile ou Infini.' },
      { badge: '⊞', title: 'Menu Démarrer Flottant Centré', desc: 'Cliquez sur le cœur dans la barre des tâches centrée pour lancer vos apps Windows.' },
    ],
  },
];

const WIN_PINNED_APPS = [
  { id: 'browser', title: 'Navigateur', subtitle: 'Web Windows', icon: '🌐', color: '#C5B4E3' },
  { id: 'files', title: 'Explorateur', subtitle: 'Fichiers', icon: '📁', color: '#E8C187' },
  { id: 'terminal', title: 'Terminal', subtitle: 'Windows Terminal', icon: '>_', color: '#A3D9B8' },
  { id: 'music', title: 'Musique', subtitle: 'Lecteur Média', icon: '♫', color: '#F2B8CC' },
  { id: 'photos', title: 'Photos', subtitle: 'Galerie Win11', icon: '🖼', color: '#75BBFE' },
  { id: 'settings', title: 'Paramètres', subtitle: 'Windows 11', icon: '⚙', color: '#DCD2D8' },
];

export default function App() {
  const [state, setState] = useState<DesktopState | null>(null);
  const [clockText, setClockText] = useState('21:08');
  const [dateText, setDateText] = useState('Samedi 28 novembre');
  const [taglineText, setTaglineText] = useState('Une soirée dans notre petit univers.');

  // États UI Windows 11 Fluent
  const [startMenuOpen, setStartMenuOpen] = useState(false);
  const [startSearch, setStartSearch] = useState('');
  const [showPairingModal, setShowPairingModal] = useState(false);
  const [showHelpSlides, setShowHelpSlides] = useState(false);
  const [helpSlideIdx, setHelpSlideIdx] = useState(0);
  const [showHistoryModal, setShowHistoryModal] = useState(false);
  const [showDecorModal, setShowDecorModal] = useState(false);
  const [slideIdx, setSlideIdx] = useState(0);
  const [slideshowPlaying, setSlideshowPlaying] = useState(true);
  const [toast, setToast] = useState('');

  // Formulaire de configuration à distance
  const [remoteMode, setRemoteMode] = useState<'lan' | 'tunnel' | 'supabase' | 'custom'>('lan');
  const [customUrl, setCustomUrl] = useState('');
  const [sbUrl, setSbUrl] = useState('');
  const [sbKey, setSbKey] = useState('');
  const [hostedUrl, setHostedUrl] = useState('');
  const [qrDataUrl, setQrDataUrl] = useState('');
  const [busy, setBusy] = useState(false);

  const notify = (msg: string) => {
    setToast(msg);
    window.setTimeout(() => setToast(''), 4200);
  };

  // Horloge temps réel en français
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

  // Synchronisation avec le démon local babe-kde-syncd (:8765)
  const fetchState = async () => {
    try {
      const r = await fetch('/api/state');
      if (!r.ok) return;
      const data = (await r.json()) as DesktopState;
      setState(data);
      if (data.pairing) {
        setRemoteMode(data.pairing.mode || 'lan');
        setCustomUrl((prev) => prev || data.pairing.customPublicUrl || '');
        setSbUrl((prev) => prev || data.pairing.supabaseUrl || '');
        setHostedUrl((prev) => prev || data.pairing.hostedCompanionBaseUrl || '');
      }
      // Applique la palette Mica adaptative en temps réel sur les variables CSS
      if (data.palette) {
        const root = document.documentElement.style;
        if (data.palette.accent) root.setProperty('--win-accent', data.palette.accent);
        if (data.palette.accentHover) root.setProperty('--win-accent-hover', data.palette.accentHover);
        if (data.palette.windowBg) root.setProperty('--win-bg', data.palette.windowBg);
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

  // Diaporama automatique
  useEffect(() => {
    const count = state?.photos?.length || 0;
    if (!slideshowPlaying || count <= 1) return;
    const t = window.setInterval(() => setSlideIdx((i) => (i + 1) % count), 8000);
    return () => window.clearInterval(t);
  }, [slideshowPlaying, state?.photos?.length]);

  // Génération locale du QR Code (100% hors-ligne, zéro fuite de clé)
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
      if (d.state) setState(d.state);
      notify(
        mode === 'illustration'
          ? '✨ Fond Windows 11 Illustration & palette prune appliqués.'
          : `✨ Fond Windows 11 mode « ${mode} » + palette adaptative appliqués !`
      );
    } finally {
      setBusy(false);
    }
  };

  const handleUploadLocalPhoto = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || !state) return;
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
        }),
      });
      const d = await r.json();
      if (d.state) {
        setState(d.state);
        setSlideIdx(0);
        notify('📸 Souvenir ajouté à votre album & synchronisé !');
      }
    };
    reader.readAsDataURL(file);
  };

  const togglePhotoOwner = async (photoId: string) => {
    const r = await fetch('/api/photos/toggle-owner', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ photoId }),
    });
    const d = await r.json();
    if (d.state) setState(d.state);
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
      if (d.pairing?.tunnelError && action === 'start_tunnel') {
        notify(`⚠️ ${d.pairing.tunnelError}`);
      } else {
        notify('✓ Connexion mise à jour & QR Code régénéré pour ToiEtMoi.apk !');
      }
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
  const photos = state?.photos || [];
  const currentPhoto = photos.length > 0 ? photos[slideIdx % photos.length] : null;
  const filteredApps = WIN_PINNED_APPS.filter(
    (a) =>
      !startSearch.trim() ||
      a.title.toLowerCase().includes(startSearch.toLowerCase()) ||
      a.subtitle.toLowerCase().includes(startSearch.toLowerCase())
  );

  return (
    <div className="win11-stage" onClick={() => startMenuOpen && setStartMenuOpen(false)}>
      <div className="win11-bloom b1" />
      <div className="win11-bloom b2" />

      {toast && <div className="win11-toast">{toast}</div>}

      {/* EN-TÊTE ÉDITORIAL & HORLOGE WINDOWS 11 */}
      <header className="win11-header">
        <div>
          <div className="win11-kicker">TOI &amp; MOI &nbsp;/&nbsp; WINDOWS 11 FLUENT</div>
          <h1 className="win11-headline">
            Un peu de nous,
            <br />
            partout.
          </h1>
        </div>

        <div className="win11-clock-col">
          <div className="win11-clock">{clockText}</div>
          <div className="win11-date">{dateText}</div>
          <div className="win11-tagline">{taglineText}</div>
          <div style={{ display: 'flex', gap: 8, marginTop: 8 }}>
            <button className="fluent-subtle-btn" onClick={() => setShowDecorModal(true)}>
              🎨 Décor Windows ({state?.wallpaperMode || 'illustration'})
            </button>
            <button
              className="fluent-subtle-btn"
              onClick={() => {
                setShowHelpSlides(true);
                setShowPairingModal(true);
              }}
            >
              ? Aide connexion
            </button>
          </div>
        </div>
      </header>

      {/* GRILLE PRINCIPALE BENTO MICA */}
      <main className="win11-bento">
        {/* COLONNE GAUCHE : Le mot de ce matin + Relier nos appareils */}
        <section className="left-stack">
          <div className="mica-card morning-card">
            <div>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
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
                    background: 'rgba(255,255,255,0.08)',
                    padding: '6px 14px',
                    borderRadius: 999,
                    fontSize: 12,
                    color: '#e5d4dd',
                  }}
                >
                  {latestMsg.timeBadge}
                </span>
              </div>

              <h2 style={{ fontFamily: 'var(--font-serif)', fontSize: 32, fontWeight: 400, marginTop: 18 }}>
                Le mot de ce matin
              </h2>
              <p style={{ fontSize: 13, color: 'var(--win-muted)', marginTop: 4 }}>{latestMsg.senderNote}</p>
            </div>

            <blockquote className="quote-display">« {latestMsg.body} »</blockquote>

            <div
              style={{
                borderTop: '1px solid var(--win-border)',
                paddingTop: 14,
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center',
                fontSize: 12,
              }}
            >
              <span style={{ color: 'var(--win-muted)' }}>À garder près de soi · Notifications Toast actives</span>
              <button className="fluent-subtle-btn" onClick={() => setShowHistoryModal(true)}>
                Tous les messages ({state?.messages?.length || 1})
              </button>
            </div>
          </div>

          <div className="mica-card pairing-card">
            <div>
              <div style={{ fontSize: 16, fontWeight: 600 }}>Un rendez-vous chaque matin</div>
              <div style={{ fontSize: 12, color: 'var(--win-muted)', marginTop: 4 }}>
                Elle t&apos;écrit depuis <strong>ToiEtMoi.apk</strong> ou la Web App — son mot apparaît sur Windows 11.
              </div>
            </div>
            <button
              className="fluent-primary-btn"
              onClick={() => {
                setShowHelpSlides(false);
                setShowPairingModal(true);
              }}
            >
              Relier nos appareils
            </button>
          </div>
        </section>

        {/* COLONNE DROITE : Cadre Photo Diaporama J1/J2 + Lecteur Média Windows */}
        <section className="right-stack">
          <div className="mica-card photo-card">
            <div style={{ width: '100%', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <span className="win11-kicker" style={{ fontSize: 10 }}>
                LE PLUS BEAU DU DÉCOR
              </span>
              <button className="fluent-subtle-btn" onClick={() => setShowDecorModal(true)}>
                ⊞ Album ({photos.length})
              </button>
            </div>

            <div className="oval-frame" onClick={() => setShowDecorModal(true)}>
              {currentPhoto ? (
                <img key={currentPhoto.id} src={currentPhoto.imageUrl} alt={currentPhoto.caption} />
              ) : (
                <div style={{ padding: 20 }}>
                  <div style={{ fontSize: 24, marginBottom: 8 }}>🖼</div>
                  <div style={{ fontSize: 15, fontWeight: 500 }}>Votre photo à deux</div>
                  <div className="win11-kicker" style={{ fontSize: 9, marginTop: 8 }}>
                    CLIQUER POUR AJOUTER
                  </div>
                </div>
              )}
            </div>

            <div style={{ textAlign: 'center', width: '100%' }}>
              <div style={{ fontFamily: 'var(--font-serif)', fontSize: 25 }}>Nous, tout simplement.</div>
              <div style={{ fontSize: 12, color: 'var(--win-muted)', marginTop: 4 }}>
                {currentPhoto
                  ? `${currentPhoto.owner === 'p1' ? 'J1 · Moi' : 'J2 · Elle'} — ${currentPhoto.caption}`
                  : 'Notre petit coin à nous.'}
              </div>
              {photos.length > 1 && (
                <div style={{ display: 'flex', justifyContent: 'center', gap: 8, marginTop: 10 }}>
                  <button
                    className="fluent-subtle-btn"
                    onClick={() => setSlideIdx((i) => (i - 1 + photos.length) % photos.length)}
                  >
                    ‹
                  </button>
                  <button className="fluent-subtle-btn" onClick={() => setSlideshowPlaying((p) => !p)}>
                    {slideshowPlaying ? '⏸ Diapo' : '▶ Diapo'}
                  </button>
                  <button
                    className="fluent-subtle-btn"
                    onClick={() => setSlideIdx((i) => (i + 1) % photos.length)}
                  >
                    ›
                  </button>
                </div>
              )}
            </div>
          </div>

          {/* Mini-Lecteur Média Windows 11 (pilote les touches médias OS) */}
          <div className="mica-card media-card">
            <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
              <div
                style={{
                  width: 42,
                  height: 42,
                  borderRadius: 12,
                  background: 'rgba(242,184,204,0.16)',
                  color: 'var(--win-accent)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  fontSize: 18,
                }}
              >
                ♫
              </div>
              <div>
                <div style={{ fontSize: 14, fontWeight: 600 }}>Votre playlist à deux</div>
                <div style={{ fontSize: 11, color: 'var(--win-muted)' }}>
                  Contrôle Média Windows 11 · Une bande-son pour nous.
                </div>
              </div>
            </div>
            <div style={{ display: 'flex', gap: 6 }}>
              <button className="fluent-subtle-btn" onClick={() => launchWinApp('media_prev')} title="Précédent">
                ⏮
              </button>
              <button
                className="fluent-primary-btn"
                style={{ borderRadius: 999, padding: '8px 14px' }}
                onClick={() => launchWinApp('media_play_pause')}
                title="Lecture / Pause"
              >
                ⏯
              </button>
              <button className="fluent-subtle-btn" onClick={() => launchWinApp('media_next')} title="Suivant">
                ⏭
              </button>
            </div>
          </div>
        </section>
      </main>

      {/* MENU DÉMARRER FLOTTANT CENTRÉ FAÇON WINDOWS 11 */}
      {startMenuOpen && (
        <div className="win11-start-flyout" onClick={(e) => e.stopPropagation()}>
          <div style={{ display: 'grid', gridTemplateColumns: '220px 1fr', gap: 20 }}>
            {/* Colonne gauche du Menu Démarrer : Votre photo préférée + Toi & moi */}
            <div
              style={{
                background: 'linear-gradient(155deg, rgba(114,86,102,0.5) 0%, rgba(36,27,44,0.9) 100%)',
                borderRadius: 16,
                padding: 16,
                border: '1px solid var(--win-border)',
                display: 'flex',
                flexDirection: 'column',
                justifyContent: 'space-between',
                alignItems: 'center',
                textAlign: 'center',
              }}
            >
              <span className="win11-kicker" style={{ fontSize: 9 }}>
                NOTRE ESPACE · WIN 11
              </span>
              <div
                className="oval-frame"
                style={{ width: 140, height: 178, margin: '12px 0' }}
                onClick={() => {
                  setStartMenuOpen(false);
                  setShowDecorModal(true);
                }}
              >
                {currentPhoto ? (
                  <img src={currentPhoto.imageUrl} alt={currentPhoto.caption} />
                ) : (
                  <span style={{ fontSize: 12, padding: 10 }}>Votre photo préférée, ici ♡</span>
                )}
              </div>
              <div>
                <div style={{ fontFamily: 'var(--font-serif)', fontSize: 26 }}>Toi &amp; moi</div>
                <div style={{ fontSize: 11, color: 'var(--win-muted)' }}>Notre petit univers.</div>
              </div>
            </div>

            {/* Colonne droite du Menu Démarrer : Recherche + Apps Windows + Nos souvenirs + Session */}
            <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
              <input
                className="win11-input"
                placeholder="🔍  Rechercher une application Windows 11..."
                value={startSearch}
                onChange={(e) => setStartSearch(e.target.value)}
                autoFocus
              />

              <div style={{ fontSize: 12, fontWeight: 600, color: 'var(--win-muted)' }}>Épinglées</div>
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 10 }}>
                {filteredApps.map((app) => (
                  <button
                    key={app.id}
                    className="fluent-subtle-btn"
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 10,
                      padding: 12,
                      textAlign: 'left',
                      borderRadius: 14,
                    }}
                    onClick={() => launchWinApp(app.id, app.title)}
                  >
                    <span style={{ fontSize: 18, color: app.color }}>{app.icon}</span>
                    <div>
                      <div style={{ fontSize: 13, fontWeight: 600 }}>{app.title}</div>
                      <div style={{ fontSize: 10, color: 'var(--win-muted)' }}>{app.subtitle}</div>
                    </div>
                  </button>
                ))}
              </div>

              <div style={{ fontSize: 12, fontWeight: 600, color: 'var(--win-muted)' }}>Recommandations</div>
              <button
                className="fluent-subtle-btn"
                style={{
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                  padding: '12px 14px',
                  borderRadius: 14,
                }}
                onClick={() => launchWinApp('souvenirs', 'Nos souvenirs')}
              >
                <span>🖼 &nbsp; Nos souvenirs — Dossier Images ({photos.length} photos)</span>
                <span style={{ color: 'var(--win-accent)' }}>Ouvrir ›</span>
              </button>

              <div
                style={{
                  borderTop: '1px solid var(--win-border)',
                  paddingTop: 12,
                  display: 'flex',
                  justifyContent: 'space-between',
                  alignItems: 'center',
                }}
              >
                <span style={{ fontSize: 12, color: 'var(--win-mint)' }}>● Session Windows 11 · Fluent Mica</span>
                <div style={{ display: 'flex', gap: 8 }}>
                  <button className="fluent-subtle-btn" onClick={() => launchWinApp('lock', 'Verrouillage')}>
                    🔒 Verrouiller
                  </button>
                  <button className="fluent-subtle-btn" onClick={() => launchWinApp('sleep', 'Mise en veille')}>
                    ☾ Veille
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* BARRE DES TÂCHES CENTRÉE WINDOWS 11 (ACRYLIC) */}
      <footer className="win11-taskbar" onClick={(e) => e.stopPropagation()}>
        <div className="taskbar-left">
          <button className="fluent-subtle-btn" onClick={() => setShowDecorModal(true)}>
            ✨ 01 · Notre espace
          </button>
        </div>

        <div className="taskbar-center">
          <button
            className="tb-icon-btn start-heart"
            title="Menu Démarrer Toi & moi"
            onClick={() => setStartMenuOpen((o) => !o)}
          >
            ♡
          </button>
          {WIN_PINNED_APPS.map((app) => (
            <button
              key={app.id}
              className="tb-icon-btn"
              title={app.title}
              style={{ color: app.color }}
              onClick={() => launchWinApp(app.id, app.title)}
            >
              {app.icon}
            </button>
          ))}
        </div>

        <div className="taskbar-right">
          <span style={{ color: 'var(--win-mint)' }}>● APK prêt</span>
          <span>·</span>
          <div style={{ textAlign: 'right', lineHeight: 1.15 }}>
            <div style={{ color: 'var(--win-text)', fontWeight: 600 }}>{clockText}</div>
            <div style={{ fontSize: 10 }}>{dateText}</div>
          </div>
        </div>
      </footer>

      {/* MODALE : RELIER NOS APPAREILS + SLIDES & RANGÉES D'AIDE WINDOWS 11 */}
      {showPairingModal && (
        <div className="win11-modal-backdrop" onClick={() => setShowPairingModal(false)}>
          <div className="win11-modal" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
              <div>
                <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, fontWeight: 400 }}>
                  Relier Windows 11 au téléphone
                </h3>
                <p style={{ fontSize: 12, color: 'var(--win-muted)' }}>
                  Compatible avec notre APK <strong>ToiEtMoi.apk</strong> et la PWA mobile
                </p>
              </div>
              <div style={{ display: 'flex', gap: 8 }}>
                <button
                  className={`fluent-subtle-btn ${showHelpSlides ? 'active' : ''}`}
                  onClick={() => setShowHelpSlides((v) => !v)}
                >
                  {showHelpSlides ? '← Retour QR' : '? Slides d’aide'}
                </button>
                <button className="fluent-subtle-btn" onClick={() => setShowPairingModal(false)}>
                  ✕
                </button>
              </div>
            </div>

            {showHelpSlides ? (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <span className="win11-kicker">{WIN_HELP_SLIDES[helpSlideIdx].kicker}</span>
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
                          transition: 'width 0.2s ease',
                        }}
                      />
                    ))}
                  </div>
                </div>

                <h4 style={{ fontFamily: 'var(--font-serif)', fontSize: 22, fontWeight: 400 }}>
                  {WIN_HELP_SLIDES[helpSlideIdx].title}
                </h4>

                {WIN_HELP_SLIDES[helpSlideIdx].rows.map((row) => (
                  <div
                    key={row.title}
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      gap: 14,
                      padding: 14,
                      borderRadius: 14,
                      background: 'rgba(18, 13, 24, 0.72)',
                      border: '1px solid var(--win-border)',
                    }}
                  >
                    <span
                      style={{
                        width: 38,
                        height: 38,
                        borderRadius: 11,
                        background: 'var(--win-accent)',
                        color: 'var(--win-accent-text)',
                        display: 'inline-flex',
                        alignItems: 'center',
                        justifyContent: 'center',
                        fontWeight: 700,
                        fontSize: 13,
                        flexShrink: 0,
                      }}
                    >
                      {row.badge}
                    </span>
                    <div>
                      <div style={{ fontSize: 13, fontWeight: 600 }}>{row.title}</div>
                      <div style={{ fontSize: 12, color: 'var(--win-muted)', marginTop: 2 }}>{row.desc}</div>
                    </div>
                  </div>
                ))}

                <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: 6 }}>
                  <button
                    className="fluent-subtle-btn"
                    disabled={helpSlideIdx === 0}
                    onClick={() => setHelpSlideIdx((i) => Math.max(0, i - 1))}
                  >
                    ← Précédent
                  </button>
                  <button
                    className="fluent-primary-btn"
                    onClick={() =>
                      helpSlideIdx < WIN_HELP_SLIDES.length - 1
                        ? setHelpSlideIdx((i) => i + 1)
                        : setShowHelpSlides(false)
                    }
                  >
                    {helpSlideIdx < WIN_HELP_SLIDES.length - 1 ? 'Slide suivant →' : 'Configurer maintenant'}
                  </button>
                </div>
              </div>
            ) : (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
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
                      className={`fluent-subtle-btn ${remoteMode === key ? 'active' : ''}`}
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
                    className="fluent-primary-btn"
                    disabled={busy}
                    onClick={() => applyRemoteConfig('start_tunnel')}
                  >
                    🚀 Activer le Tunnel HTTPS Cloudflare &amp; Générer le QR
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
                    <button className="fluent-primary-btn" disabled={busy} onClick={() => applyRemoteConfig()}>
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
                    <button className="fluent-primary-btn" disabled={busy} onClick={() => applyRemoteConfig()}>
                      Enregistrer Cloud 24h &amp; Générer QR
                    </button>
                  </div>
                )}

                <div style={{ display: 'flex', gap: 18, alignItems: 'center', marginTop: 6 }}>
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
                        background: 'rgba(16,12,22,0.7)',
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
                        className="fluent-primary-btn"
                        style={{ flex: 1 }}
                        onClick={() => {
                          navigator.clipboard.writeText(qrUrl);
                          notify('📋 Lien copié ! Envoie-le à ta petite amie pour ToiEtMoi.apk.');
                        }}
                      >
                        📋 Copier le lien
                      </button>
                      <button className="fluent-subtle-btn" onClick={() => applyRemoteConfig('regenerate_code')}>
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

      {/* MODALE : DÉCOR WINDOWS 11 (FOND D'ÉCRAN ADAPTATIF & ALBUM J1/J2) */}
      {showDecorModal && (
        <div className="win11-modal-backdrop" onClick={() => setShowDecorModal(false)}>
          <div className="win11-modal" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <div>
                <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, fontWeight: 400 }}>
                  Décor Windows 11 &amp; Album J1 / J2
                </h3>
                <p style={{ fontSize: 12, color: 'var(--win-muted)' }}>
                  Change le vrai fond d&apos;écran Windows 11 et extrait automatiquement la palette Mica.
                </p>
              </div>
              <button className="fluent-subtle-btn" onClick={() => setShowDecorModal(false)}>
                ✕
              </button>
            </div>

            <div style={{ display: 'flex', gap: 8, marginBottom: 16, flexWrap: 'wrap' }}>
              {(['illustration', 'duo', 'mosaic'] as const).map((m) => (
                <button
                  key={m}
                  disabled={busy}
                  className={`fluent-subtle-btn ${state?.wallpaperMode === m ? 'active' : ''}`}
                  onClick={() => applyWallpaperMode(m)}
                >
                  {m === 'illustration' ? '✨ Illustration 4K' : m === 'duo' ? '💑 Duo (J1 + J2)' : '⊞ Mosaïque'}
                </button>
              ))}
              <label className="fluent-primary-btn" style={{ marginLeft: 'auto', cursor: 'pointer' }}>
                + Ajouter une photo
                <input type="file" accept="image/*" hidden onChange={handleUploadLocalPhoto} />
              </label>
            </div>

            {photos.length === 0 ? (
              <div style={{ textAlign: 'center', padding: 30, color: 'var(--win-muted)', fontSize: 13 }}>
                Ajoute une photo ici ou depuis ToiEtMoi.apk pour activer les modes Duo et Mosaïque.
              </div>
            ) : (
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(170px, 1fr))', gap: 12 }}>
                {photos.map((p, idx) => (
                  <div
                    key={p.id}
                    style={{
                      background: 'rgba(18,13,24,0.75)',
                      borderRadius: 14,
                      overflow: 'hidden',
                      border: '1px solid var(--win-border)',
                    }}
                  >
                    <img
                      src={p.imageUrl}
                      alt={p.caption}
                      style={{ width: '100%', height: 120, objectFit: 'cover', cursor: 'pointer', display: 'block' }}
                      onClick={() => {
                        setSlideIdx(idx);
                        setShowDecorModal(false);
                      }}
                    />
                    <div style={{ padding: 10, display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <div style={{ fontSize: 11, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                        {p.caption}
                      </div>
                      <button
                        className="fluent-subtle-btn"
                        style={{ padding: '3px 7px', fontSize: 10 }}
                        onClick={() => togglePhotoOwner(p.id)}
                        title="Basculer J1 (Moi) / J2 (Elle)"
                      >
                        {p.owner === 'p1' ? 'J1·Moi' : 'J2·Elle'}
                      </button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}

      {/* MODALE : HISTORIQUE DE TOUS LES MESSAGES */}
      {showHistoryModal && (
        <div className="win11-modal-backdrop" onClick={() => setShowHistoryModal(false)}>
          <div className="win11-modal" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, fontWeight: 400 }}>
                Tous les messages du matin
              </h3>
              <button className="fluent-subtle-btn" onClick={() => setShowHistoryModal(false)}>
                ✕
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
