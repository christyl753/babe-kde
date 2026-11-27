import React, { useEffect, useState } from 'react';
import {
  AlbumPhoto,
  CoupleSharedState,
  DEFAULT_PHOTOS,
  loadLocalState,
  MorningMessage,
  pushGooglePhotosAlbumToDaemon,
  pushMessageToDaemonOrCloud,
  pushPhotoToDaemonOrCloud,
  saveLocalState,
} from './lib/syncService';

type ViewMode = 'companion-mobile' | 'kde-messages' | 'kde-menu';

export default function App() {
  const [state, setState] = useState<CoupleSharedState>(() => loadLocalState());
  const [viewMode, setViewMode] = useState<ViewMode>('kde-messages');

  // État du compositeur mobile ("Le mot de ce matin")
  const [mobileTab, setMobileTab] = useState<'morning' | 'album' | 'gphotos'>('morning');
  const [draftBody, setDraftBody] = useState(
    "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée."
  );
  const [draftSenderNote, setDraftSenderNote] = useState("Un message d'elle, rien que pour toi.");
  const [scheduleMode, setScheduleMode] = useState<'now' | 'morning'>('morning');
  const [scheduledTime, setScheduledTime] = useState('07:30');
  const [statusToast, setStatusToast] = useState<string | null>(null);

  // État de l'album photo & diaporama
  const [slideIndex, setSlideIndex] = useState(0);
  const [isSlideshowPlaying, setIsSlideshowPlaying] = useState(true);
  const [photoCaptionDraft, setPhotoCaptionDraft] = useState('Notre petit coin à nous.');
  const [gphotosUrlDraft, setGphotosUrlDraft] = useState(state.googlePhotosUrl || '');

  // Modales KDE (Galerie Album Perso, Historique "Tous les messages", QR Code "Relier nos appareils")
  const [showAlbumModal, setShowAlbumModal] = useState(false);
  const [showHistoryModal, setShowHistoryModal] = useState(false);
  const [showPairingModal, setShowPairingModal] = useState(false);
  const [albumSourceFilter, setAlbumSourceFilter] = useState<'all' | 'app' | 'gphotos' | 'local'>('all');

  // Menu KDE (Maquette 01 & 02)
  const [launcherSearch, setLauncherSearch] = useState('');
  const [launcherTab, setLauncherTab] = useState<'favorites' | 'all'>('favorites');
  const [isMusicPlaying, setIsMusicPlaying] = useState(false);

  // Sauvegarde locale automatique
  useEffect(() => {
    saveLocalState(state);
  }, [state]);

  // Diaporama automatique du cadre photo KDE
  useEffect(() => {
    if (!isSlideshowPlaying || state.photos.length <= 1) return;
    const timer = window.setInterval(() => {
      setSlideIndex((prev) => (prev + 1) % state.photos.length);
    }, 6000);
    return () => window.clearInterval(timer);
  }, [isSlideshowPlaying, state.photos.length]);

  const showNotice = (msg: string) => {
    setStatusToast(msg);
    window.setTimeout(() => setStatusToast(null), 4000);
  };

  // Envoi d'un mot du matin depuis la PWA Mobile
  const handleSendMorningMessage = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!draftBody.trim()) return;

    const now = new Date();
    const badge =
      scheduleMode === 'now'
        ? `Aujourd'hui · ${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`
        : `Programmé · ${scheduledTime}`;

    const newMsg: MorningMessage = {
      id: `msg-${Date.now()}`,
      body: draftBody.trim(),
      senderNote: draftSenderNote.trim() || "Un message d'elle, rien que pour toi.",
      timeBadge: badge,
      scheduledFor: scheduledTime,
      dateLabel: 'Vendredi 27 novembre',
      isDelivered: true,
      isFavorite: true,
    };

    setState((prev) => ({
      ...prev,
      latestMessage: newMsg,
      messages: [newMsg, ...prev.messages],
    }));

    await pushMessageToDaemonOrCloud(
      state.pairingCode,
      newMsg.body,
      newMsg.senderNote,
      scheduledTime,
      scheduleMode === 'now'
    );

    showNotice(
      scheduleMode === 'now'
        ? '💌 Mot doux envoyé instantanément sur le bureau KDE !'
        : `⏰ Mot du matin programmé pour ${scheduledTime} sur le bureau KDE !`
    );
  };

  // Ajout d'une photo depuis la pellicule du téléphone / fichier
  const handleFileUpload = (e: React.ChangeEvent<HTMLInputElement>, setAsMenuCover = false) => {
    const file = e.target.files?.[0];
    if (!file) return;

    const reader = new FileReader();
    reader.onload = async () => {
      const dataUrl = String(reader.result);
      const newPhoto: AlbumPhoto = {
        id: `photo-${Date.now()}`,
        url: dataUrl,
        caption: photoCaptionDraft.trim() || file.name.replace(/\.[^.]+$/, ''),
        source: 'app',
        dateLabel: "Aujourd'hui",
        isFavorite: true,
        isMenuCover: setAsMenuCover,
      };

      setState((prev) => ({
        ...prev,
        photos: [newPhoto, ...prev.photos],
      }));
      setSlideIndex(0);

      await pushPhotoToDaemonOrCloud(state.pairingCode, newPhoto.caption, dataUrl, setAsMenuCover);
      showNotice('📸 Photo ajoutée au diaporama et à votre album perso KDE !');
    };
    reader.readAsDataURL(file);
  };

  // Connexion d'un album partagé Google Photos
  const handleConnectGooglePhotos = async (e: React.FormEvent) => {
    e.preventDefault();
    const cleanUrl = gphotosUrlDraft.trim();

    const importedGPhotos: AlbumPhoto[] = cleanUrl
      ? DEFAULT_PHOTOS.map((p, i) => ({
          ...p,
          id: `gphotos-sync-${Date.now()}-${i}`,
          source: 'gphotos',
          dateLabel: 'Google Photos',
        }))
      : [];

    setState((prev) => ({
      ...prev,
      googlePhotosUrl: cleanUrl,
      googlePhotosTitle: cleanUrl ? 'Album Partagé Google Photos · Toi & moi' : '',
      photos: cleanUrl
        ? [...importedGPhotos, ...prev.photos.filter((p) => p.source !== 'gphotos')]
        : prev.photos.filter((p) => p.source !== 'gphotos'),
    }));
    setSlideIndex(0);

    await pushGooglePhotosAlbumToDaemon(state.pairingCode, cleanUrl);
    showNotice(
      cleanUrl
        ? '☁️ Album Google Photos relié et synchronisé avec le diaporama KDE !'
        : 'Lien Google Photos retiré.'
    );
  };

  // Charger des photos exemples en 1 clic pour tester le diaporama
  const handleLoadSampleAlbum = () => {
    setState((prev) => ({
      ...prev,
      photos: DEFAULT_PHOTOS,
    }));
    setSlideIndex(0);
    showNotice('✨ Album photo exemple chargé dans le diaporama !');
  };

  const activePhoto: AlbumPhoto | null =
    state.photos.length > 0 ? state.photos[slideIndex % state.photos.length] : null;
  const menuCoverPhoto: AlbumPhoto | null =
    state.photos.find((p) => p.isMenuCover) || activePhoto;

  const kdeApps = [
    { title: 'Navigateur', subtitle: 'Firefox', icon: '🌐', color: '#C5B4E3', fav: true },
    { title: 'Fichiers', subtitle: 'Dolphin', icon: '📁', color: '#E8C187', fav: true },
    { title: 'Terminal', subtitle: 'Konsole', icon: '>_', color: '#A3D9B8', fav: true },
    { title: 'Musique', subtitle: 'Elisa', icon: '♫', color: '#F2B8CC', fav: true },
    { title: 'Photos', subtitle: 'Gwenview', icon: '🖼', color: '#A7C7E7', fav: true },
    { title: 'Réglages', subtitle: 'Système', icon: '🎛', color: '#DCD2D8', fav: true },
    { title: 'Notes', subtitle: 'Kate', icon: '✎', color: '#F2B8CC', fav: false },
    { title: 'Moniteur', subtitle: 'Plasma', icon: '📈', color: '#A3D9B8', fav: false },
    { title: 'Capture', subtitle: 'Spectacle', icon: '📷', color: '#C5B4E3', fav: false },
  ].filter((app) => {
    const q = launcherSearch.trim().toLowerCase();
    if (q) {
      return app.title.toLowerCase().includes(q) || app.subtitle.toLowerCase().includes(q);
    }
    return launcherTab === 'all' || app.fav;
  });

  const filteredAlbumPhotos = state.photos.filter(
    (p) => albumSourceFilter === 'all' || p.source === albumSourceFilter
  );

  return (
    <div>
      {/* Barre supérieure pour basculer entre la PWA Mobile et les Maquettes KDE 01, 02 et 03 */}
      <header className="top-switcher">
        <div className="brand-pill">
          <span className="heart-badge">♡</span>
          <div>
            <div style={{ fontWeight: 600, fontSize: 14 }}>Toi &amp; moi · Notre petit univers</div>
            <div style={{ fontSize: 11, color: 'var(--text-secondary)' }}>
              KDE Plasma 6 (Nobara / Fedora) &amp; App Mobile Compagnon · Code :{' '}
              <strong style={{ color: 'var(--rose-accent)' }}>{state.pairingCode}</strong>
            </div>
          </div>
        </div>

        <div className="mode-tabs">
          <button
            className={`mode-tab ${viewMode === 'kde-messages' ? 'active' : ''}`}
            onClick={() => setViewMode('kde-messages')}
          >
            🖥️ Bureau KDE · Messages du matin (Maquette 03)
          </button>
          <button
            className={`mode-tab ${viewMode === 'kde-menu' ? 'active' : ''}`}
            onClick={() => setViewMode('kde-menu')}
          >
            ♡ Menu KDE · Notre petit univers (Maquettes 01 &amp; 02)
          </button>
          <button
            className={`mode-tab ${viewMode === 'companion-mobile' ? 'active' : ''}`}
            onClick={() => setViewMode('companion-mobile')}
          >
            📱 App Mobile Compagnon (Envoyer Mot &amp; Photos)
          </button>
        </div>
      </header>

      {/* Notification Toast */}
      {statusToast && (
        <div
          style={{
            position: 'fixed',
            top: 74,
            right: 24,
            zIndex: 300,
            background: '#251E2A',
            border: '1px solid var(--rose-accent)',
            padding: '12px 18px',
            borderRadius: 14,
            boxShadow: '0 14px 32px rgba(0,0,0,0.45)',
            fontSize: 13,
          }}
        >
          {statusToast}
        </div>
      )}

      {/* =====================================================================
          MODE 1 & 2 : APERÇU EN DIRECT DU BUREAU KDE PLASMA 6 (MAQUETTES 01, 02, 03)
          ===================================================================== */}
      {viewMode !== 'companion-mobile' ? (
        <main className="kde-desktop-stage">
          {/* En-tête éditorial & Horloge (Maquettes 02 & 03) */}
          <section className="kde-top-header">
            <div>
              <div className="kicker-label">TOI &amp; MOI &nbsp;/&nbsp; NOTRE ESPACE</div>
              <h1 className="editorial-headline">
                Un peu de nous,
                <br />
                partout.
              </h1>
            </div>

            <div className="kde-clock-block">
              <div className="kde-clock-time">21:08</div>
              <div className="kde-clock-date">Vendredi 27 novembre</div>
              <div className="kde-clock-tagline">Une soirée dans notre petit univers.</div>
            </div>
          </section>

          {/* Grille principale du bureau */}
          <section className="kde-main-grid">
            {/* COLONNE GAUCHE : soit Menu KDE (Maquettes 01 & 02), soit Messages du matin (Maquette 03) */}
            {viewMode === 'kde-menu' ? (
              <div className="kde-launcher-window">
                {/* Colonne gauche du menu KDE ("NOTRE ESPACE — Toi & moi") */}
                <div className="launcher-left-card">
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                    <span className="kicker-label" style={{ fontSize: 10 }}>
                      NOTRE ESPACE
                    </span>
                    <span style={{ color: 'var(--rose-accent)', fontSize: 18 }}>♡</span>
                  </div>

                  {/* Cadre Ovale Photo Préférée */}
                  <label className="oval-photo-frame" title="Cliquer pour personnaliser votre photo préférée">
                    <input
                      type="file"
                      accept="image/*"
                      style={{ display: 'none' }}
                      onChange={(e) => handleFileUpload(e, true)}
                    />
                    {menuCoverPhoto ? (
                      <>
                        <img src={menuCoverPhoto.url} alt={menuCoverPhoto.caption} />
                        <div className="oval-photo-caption-overlay">{menuCoverPhoto.caption}</div>
                      </>
                    ) : (
                      <div style={{ padding: 18 }}>
                        <div style={{ fontSize: 22, marginBottom: 10, color: 'var(--rose-accent)' }}>🖼</div>
                        <div style={{ fontSize: 16, fontWeight: 500, lineHeight: 1.3 }}>
                          Votre photo
                          <br />
                          préférée, ici.
                        </div>
                        <div
                          style={{
                            fontSize: 9,
                            letterSpacing: '0.18em',
                            color: '#d5c2cc',
                            marginTop: 12,
                          }}
                        >
                          À PERSONNALISER
                        </div>
                      </div>
                    )}
                  </label>

                  <div>
                    <div style={{ fontFamily: 'var(--font-serif)', fontSize: 36 }}>Toi &amp; moi</div>
                    <div style={{ fontSize: 14, color: '#dccad3', marginTop: 4 }}>
                      Notre petit univers.
                    </div>
                    <div style={{ fontSize: 11, color: '#b7a3ad', marginTop: 14 }}>
                      Un bureau qui nous ressemble.
                    </div>
                  </div>
                </div>

                {/* Colonne droite du menu KDE ("Bienvenue chez nous.") */}
                <div style={{ display: 'flex', flexDirection: 'column', justifyContent: 'space-between', gap: 14 }}>
                  <div>
                    <h2 style={{ fontSize: 26, fontWeight: 600 }}>Bienvenue chez nous.</h2>
                    <p style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4 }}>
                      Tes essentiels, un peu de nous en plus.
                    </p>
                  </div>

                  {/* Barre de recherche d'applications */}
                  <div
                    style={{
                      display: 'flex',
                      alignItems: 'center',
                      background: '#231e27',
                      border: '1px solid #38303b',
                      borderRadius: 14,
                      padding: '10px 14px',
                      gap: 10,
                    }}
                  >
                    <span style={{ color: 'var(--text-secondary)' }}>🔍</span>
                    <input
                      type="text"
                      value={launcherSearch}
                      onChange={(e) => setLauncherSearch(e.target.value)}
                      placeholder="Rechercher une application..."
                      style={{
                        flex: 1,
                        background: 'transparent',
                        border: 'none',
                        color: 'var(--text-primary)',
                        outline: 'none',
                        fontSize: 13,
                      }}
                    />
                    <span
                      style={{
                        background: '#322b36',
                        padding: '3px 9px',
                        borderRadius: 6,
                        fontSize: 11,
                        color: '#c6b6bf',
                      }}
                    >
                      Meta
                    </span>
                  </div>

                  {/* Onglets Favoris / Toutes les applications */}
                  <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                    <button
                      onClick={() => setLauncherTab('favorites')}
                      style={{
                        background: launcherTab === 'favorites' ? 'var(--rose-accent)' : '#27212b',
                        color: launcherTab === 'favorites' ? '#231a22' : 'var(--text-primary)',
                        border: 'none',
                        borderRadius: 10,
                        padding: '7px 16px',
                        fontSize: 13,
                        fontWeight: 600,
                        cursor: 'pointer',
                      }}
                    >
                      ♡ Favoris
                    </button>
                    <button
                      onClick={() => setLauncherTab(launcherTab === 'all' ? 'favorites' : 'all')}
                      style={{
                        background: 'transparent',
                        color: launcherTab === 'all' ? 'var(--rose-accent)' : '#c4b4bd',
                        border: 'none',
                        fontSize: 13,
                        cursor: 'pointer',
                      }}
                    >
                      Toutes les applications
                    </button>
                    <span style={{ marginLeft: 'auto', color: 'var(--text-secondary)' }}>›</span>
                  </div>

                  {/* Grille 3x2 des applications */}
                  <div className="app-grid-3x2">
                    {kdeApps.map((app) => (
                      <div
                        key={app.title}
                        className="kde-app-card"
                        onClick={() => {
                          if (app.title === 'Photos') {
                            setShowAlbumModal(true);
                          } else {
                            showNotice(`Lancement de ${app.title} (${app.subtitle}) sur KDE Plasma 6`);
                          }
                        }}
                      >
                        <div
                          style={{
                            width: 34,
                            height: 34,
                            borderRadius: 9,
                            border: `1.5px solid ${app.color}`,
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            color: app.color,
                            fontSize: 14,
                          }}
                        >
                          {app.icon}
                        </div>
                        <div>
                          <div style={{ fontSize: 13, fontWeight: 500 }}>{app.title}</div>
                          <div style={{ fontSize: 11, color: '#9a8b94' }}>{app.subtitle}</div>
                        </div>
                      </div>
                    ))}
                  </div>

                  {/* Section À RETROUVER -> Nos souvenirs */}
                  <div>
                    <div
                      style={{
                        display: 'flex',
                        justifyContent: 'space-between',
                        fontSize: 10,
                        letterSpacing: '0.16em',
                        color: '#9d8e97',
                        marginBottom: 8,
                      }}
                    >
                      <span>À RETROUVER</span>
                      <span style={{ letterSpacing: 0, fontSize: 11 }}>Récents</span>
                    </div>
                    <div
                      className="kde-app-card"
                      onClick={() => setShowAlbumModal(true)}
                      style={{ justifyContent: 'space-between' }}
                    >
                      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                        <div
                          style={{
                            width: 36,
                            height: 36,
                            borderRadius: 10,
                            background: '#362b37',
                            display: 'flex',
                            alignItems: 'center',
                            justifyContent: 'center',
                            color: 'var(--rose-accent)',
                          }}
                        >
                          🖼
                        </div>
                        <div>
                          <div style={{ fontSize: 13, fontWeight: 500 }}>Nos souvenirs</div>
                          <div style={{ fontSize: 11, color: '#9a8b94' }}>
                            Dossier Images · {state.photos.length} photo(s) dans l&apos;album
                          </div>
                        </div>
                      </div>
                      <span style={{ color: 'var(--text-secondary)' }}>›</span>
                    </div>
                  </div>

                  {/* Pied de menu : Notre session Plasma */}
                  <div
                    style={{
                      borderTop: '1px solid #2e2732',
                      paddingTop: 12,
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'space-between',
                    }}
                  >
                    <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                      <span
                        style={{
                          width: 8,
                          height: 8,
                          borderRadius: '50%',
                          background: '#A3D9B8',
                          display: 'inline-block',
                        }}
                      />
                      <div>
                        <div style={{ fontSize: 12, fontWeight: 500 }}>Notre session</div>
                        <div style={{ fontSize: 10, color: '#8e7f88' }}>Plasma 6 · Nobara Linux</div>
                      </div>
                    </div>
                    <div style={{ display: 'flex', gap: 8 }}>
                      <button className="secondary-btn" title="Verrouiller">
                        🔒
                      </button>
                      <button className="secondary-btn" title="Veille">
                        ☾
                      </button>
                      <button
                        className="secondary-btn"
                        style={{ background: '#3e2c36', color: 'var(--rose-accent)' }}
                        title="Éteindre"
                      >
                        ⏻
                      </button>
                    </div>
                  </div>
                </div>
              </div>
            ) : (
              /* MAQUETTE 03 : "Le mot de ce matin" + "Un rendez-vous chaque matin" */
              <div style={{ display: 'flex', flexDirection: 'column', justifyContent: 'space-between' }}>
                <div className="morning-message-card" style={{ flex: 1 }}>
                  <div>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                        <span className="heart-badge">♡</span>
                        <span className="kicker-label">TOI &amp; MOI</span>
                      </div>
                      <span
                        style={{
                          background: '#3f3242',
                          color: '#deced7',
                          padding: '6px 16px',
                          borderRadius: 999,
                          fontSize: 12,
                        }}
                      >
                        {state.latestMessage.timeBadge}
                      </span>
                    </div>

                    <h2
                      style={{
                        fontFamily: 'var(--font-serif)',
                        fontSize: 34,
                        fontWeight: 400,
                        marginTop: 22,
                      }}
                    >
                      Le mot de ce matin
                    </h2>
                    <p style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4 }}>
                      {state.latestMessage.senderNote}
                    </p>
                  </div>

                  <div className="morning-quote-body">« {state.latestMessage.body} »</div>

                  <div
                    style={{
                      borderTop: '1px solid #352c38',
                      paddingTop: 14,
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'center',
                      fontSize: 12,
                    }}
                  >
                    <span style={{ color: '#9e8f98' }}>À garder près de soi.</span>
                    <button
                      onClick={() => setShowHistoryModal(true)}
                      style={{
                        background: 'transparent',
                        border: 'none',
                        color: '#eae0e5',
                        fontWeight: 500,
                        cursor: 'pointer',
                        fontSize: 13,
                      }}
                    >
                      Tous les messages ({state.messages.length})
                    </button>
                  </div>
                </div>

                {/* Carte inférieure : "Un rendez-vous chaque matin" + "Relier nos appareils" */}
                <div className="pairing-banner-card">
                  <div>
                    <div style={{ fontSize: 17, fontWeight: 600 }}>Un rendez-vous chaque matin</div>
                    <div style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4, lineHeight: 1.4 }}>
                      Elle t&apos;écrit depuis son téléphone.
                      <br />
                      Son message apparaît sur ton bureau.
                    </div>
                  </div>

                  <div style={{ display: 'flex', gap: 10, flexWrap: 'wrap' }}>
                    <button className="rose-btn" onClick={() => setShowPairingModal(true)}>
                      Relier nos appareils
                    </button>
                    <button
                      className="secondary-btn"
                      onClick={() => setViewMode('companion-mobile')}
                      title="Tester l'envoi d'un message depuis le téléphone"
                    >
                      📱 Écrire un mot
                    </button>
                  </div>
                </div>
              </div>
            )}

            {/* COLONNE DROITE (Maquettes 02 & 03) : Cadre Photo Diaporama + Lecteur Musical */}
            <div style={{ display: 'flex', flexDirection: 'column', justifyContent: 'space-between' }}>
              <div className="photo-decor-card" style={{ flex: 1 }}>
                <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                  <span className="kicker-label" style={{ fontSize: 10 }}>
                    LE PLUS BEAU DU DÉCOR
                  </span>
                  <div style={{ display: 'flex', gap: 6 }}>
                    {state.photos.length === 0 ? (
                      <button className="secondary-btn" onClick={handleLoadSampleAlbum}>
                        ✨ Charger album démo
                      </button>
                    ) : (
                      <button className="secondary-btn" onClick={() => setShowAlbumModal(true)}>
                        ⊞ Album ({state.photos.length})
                      </button>
                    )}
                  </div>
                </div>

                {/* Cadre Ovale Diaporama */}
                <div
                  className="oval-photo-frame"
                  style={{ width: 215, height: 272 }}
                  onClick={() => (state.photos.length > 0 ? setShowAlbumModal(true) : handleLoadSampleAlbum())}
                >
                  {activePhoto ? (
                    <>
                      <img src={activePhoto.url} alt={activePhoto.caption} />
                      <div className="oval-photo-caption-overlay">
                        {activePhoto.source === 'gphotos' ? '☁️ Google Photos' : '♡ Notre album'} ·{' '}
                        {slideIndex + 1}/{state.photos.length}
                      </div>
                    </>
                  ) : (
                    <div style={{ padding: 20 }}>
                      <div style={{ fontSize: 22, marginBottom: 10 }}>🖼</div>
                      <div style={{ fontSize: 16, fontWeight: 500 }}>Votre photo à deux</div>
                      <div
                        style={{
                          fontSize: 10,
                          letterSpacing: '0.2em',
                          color: '#dbc8d1',
                          marginTop: 10,
                        }}
                      >
                        À AJOUTER
                      </div>
                    </div>
                  )}
                </div>

                {/* Contrôles Diaporama */}
                {state.photos.length > 1 && (
                  <div style={{ display: 'flex', justifyContent: 'center', gap: 10, marginBottom: 6 }}>
                    <button
                      className="secondary-btn"
                      onClick={() =>
                        setSlideIndex((prev) => (prev - 1 + state.photos.length) % state.photos.length)
                      }
                    >
                      ‹
                    </button>
                    <button
                      className="secondary-btn"
                      onClick={() => setIsSlideshowPlaying((p) => !p)}
                    >
                      {isSlideshowPlaying ? '⏸ Diapo' : '▶ Diapo'}
                    </button>
                    <button
                      className="secondary-btn"
                      onClick={() => setSlideIndex((prev) => (prev + 1) % state.photos.length)}
                    >
                      ›
                    </button>
                  </div>
                )}

                <div style={{ textAlign: 'center' }}>
                  <div style={{ fontFamily: 'var(--font-serif)', fontSize: 25 }}>
                    Nous, tout simplement.
                  </div>
                  <div style={{ fontSize: 13, color: '#dfcfd7', marginTop: 4 }}>
                    {activePhoto ? activePhoto.caption : 'Notre petit coin à nous.'}
                  </div>
                </div>
              </div>

              {/* Mini-Lecteur Musical Elisa (Maquettes 02 & 03) */}
              <div className="music-player-card">
                <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
                  <div
                    style={{
                      width: 44,
                      height: 44,
                      borderRadius: 12,
                      background: '#3f313d',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      color: 'var(--rose-accent)',
                      fontSize: 18,
                    }}
                  >
                    ♫
                  </div>
                  <div style={{ flex: 1 }}>
                    <div style={{ fontSize: 14, fontWeight: 500 }}>Votre playlist à deux</div>
                    <div style={{ fontSize: 12, color: '#9e8f98', marginTop: 2 }}>
                      {isMusicPlaying ? 'Cigarettes After Sex — Apocalypse' : 'Aucun titre en cours'}
                    </div>
                  </div>
                  <button
                    onClick={() => setIsMusicPlaying((p) => !p)}
                    style={{
                      width: 38,
                      height: 38,
                      borderRadius: '50%',
                      background: 'var(--rose-accent)',
                      color: '#231a22',
                      border: 'none',
                      fontWeight: 700,
                      cursor: 'pointer',
                    }}
                  >
                    {isMusicPlaying ? '⏸' : '▷'}
                  </button>
                </div>
                <div
                  style={{
                    borderTop: '1px solid #332b36',
                    paddingTop: 8,
                    display: 'flex',
                    justifyContent: 'space-between',
                    fontSize: 11,
                    color: '#a898a1',
                  }}
                >
                  <span>Elisa</span>
                  <span>Une bande-son pour nous.</span>
                </div>
              </div>
            </div>
          </section>

          {/* Panneau flottant inférieur KDE Plasma 6 (Maquettes 02 & 03) */}
          <footer className="kde-bottom-panel">
            <div style={{ display: 'flex', alignItems: 'center', gap: 14 }}>
              <button
                className="heart-badge"
                style={{ border: 'none', cursor: 'pointer' }}
                onClick={() => setViewMode(viewMode === 'kde-menu' ? 'kde-messages' : 'kde-menu')}
                title="Ouvrir le Menu KDE · Toi & moi"
              >
                ♡
              </button>
              <span style={{ color: '#3b323f' }}>|</span>
              <span style={{ cursor: 'pointer' }} title="Firefox">
                🌐
              </span>
              <span style={{ cursor: 'pointer' }} title="Dolphin">
                📁
              </span>
              <span style={{ cursor: 'pointer', color: '#A3D9B8' }} title="Konsole">
                &gt;_
              </span>
              <span style={{ cursor: 'pointer', color: '#F2B8CC' }} title="Elisa">
                ♫
              </span>
              <span style={{ cursor: 'pointer' }} title="Réglages Système">
                🎛
              </span>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
              <button
                onClick={() => setViewMode('kde-messages')}
                style={{
                  background: viewMode === 'kde-messages' ? '#3d3040' : 'transparent',
                  color: 'var(--text-primary)',
                  border: 'none',
                  borderRadius: 10,
                  padding: '6px 16px',
                  fontSize: 12,
                  cursor: 'pointer',
                }}
              >
                01 &nbsp; Notre espace
              </button>
              <button
                onClick={() => setViewMode('kde-menu')}
                style={{
                  background: viewMode === 'kde-menu' ? '#3d3040' : 'transparent',
                  color: 'var(--text-secondary)',
                  border: 'none',
                  borderRadius: 10,
                  padding: '6px 12px',
                  fontSize: 12,
                  cursor: 'pointer',
                }}
              >
                02
              </button>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: 14, fontSize: 12 }}>
              <span>🔔</span>
              <span>📶</span>
              <span>🔊</span>
              <span>🔋 86 %</span>
              <div style={{ textAlign: 'right', lineHeight: 1.15 }}>
                <div style={{ fontWeight: 600 }}>21:08</div>
                <div style={{ fontSize: 10, color: 'var(--text-secondary)' }}>27/11/2026</div>
              </div>
            </div>
          </footer>
        </main>
      ) : (
        /* =====================================================================
           MODE 3 : PWA MOBILE COMPAGNON (Pour envoyer le mot du matin & photos)
           ===================================================================== */
        <main className="companion-layout">
          <div className="phone-shell">
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 18 }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                <span className="heart-badge">♡</span>
                <div>
                  <div style={{ fontFamily: 'var(--font-serif)', fontSize: 22 }}>Toi &amp; moi</div>
                  <div style={{ fontSize: 11, color: 'var(--text-secondary)' }}>
                    Relié au bureau KDE ({state.pairingCode})
                  </div>
                </div>
              </div>
              <span
                style={{
                  background: '#2b3b32',
                  color: '#A3D9B8',
                  fontSize: 11,
                  padding: '4px 10px',
                  borderRadius: 999,
                }}
              >
                ● En ligne
              </span>
            </div>

            {/* Navigation Mobile : Mot du matin | Album Perso | Google Photos */}
            <div style={{ display: 'flex', gap: 6, marginBottom: 20 }}>
              <button
                className={`mode-tab ${mobileTab === 'morning' ? 'active' : ''}`}
                style={{ flex: 1, justifyContent: 'center' }}
                onClick={() => setMobileTab('morning')}
              >
                💌 Mot du matin
              </button>
              <button
                className={`mode-tab ${mobileTab === 'album' ? 'active' : ''}`}
                style={{ flex: 1, justifyContent: 'center' }}
                onClick={() => setMobileTab('album')}
              >
                📸 Album
              </button>
              <button
                className={`mode-tab ${mobileTab === 'gphotos' ? 'active' : ''}`}
                style={{ flex: 1, justifyContent: 'center' }}
                onClick={() => setMobileTab('gphotos')}
              >
                ☁️ Google Photos
              </button>
            </div>

            {mobileTab === 'morning' && (
              <form onSubmit={handleSendMorningMessage} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div>
                  <label style={{ fontSize: 12, color: 'var(--text-secondary)', display: 'block', marginBottom: 6 }}>
                    Ton message pour son réveil sur KDE
                  </label>
                  <textarea
                    className="textarea-field"
                    rows={5}
                    value={draftBody}
                    onChange={(e) => setDraftBody(e.target.value)}
                    placeholder="Coucou mon amour..."
                  />
                </div>

                <div>
                  <label style={{ fontSize: 12, color: 'var(--text-secondary)', display: 'block', marginBottom: 6 }}>
                    Signature / Sous-titre
                  </label>
                  <input
                    className="input-field"
                    type="text"
                    value={draftSenderNote}
                    onChange={(e) => setDraftSenderNote(e.target.value)}
                  />
                </div>

                <div
                  style={{
                    background: '#251f2b',
                    borderRadius: 14,
                    padding: 12,
                    border: '1px solid #3c3242',
                  }}
                >
                  <div style={{ fontSize: 12, fontWeight: 500, marginBottom: 8 }}>
                    Quand afficher ce mot sur son bureau ?
                  </div>
                  <div style={{ display: 'flex', gap: 8 }}>
                    <button
                      type="button"
                      className={`secondary-btn ${scheduleMode === 'now' ? 'active' : ''}`}
                      style={{
                        flex: 1,
                        borderColor: scheduleMode === 'now' ? 'var(--rose-accent)' : undefined,
                      }}
                      onClick={() => setScheduleMode('now')}
                    >
                      ⚡ Maintenant
                    </button>
                    <button
                      type="button"
                      className="secondary-btn"
                      style={{
                        flex: 1,
                        borderColor: scheduleMode === 'morning' ? 'var(--rose-accent)' : undefined,
                      }}
                      onClick={() => setScheduleMode('morning')}
                    >
                      ⏰ Dès le matin
                    </button>
                    {scheduleMode === 'morning' && (
                      <input
                        type="time"
                        value={scheduledTime}
                        onChange={(e) => setScheduledTime(e.target.value)}
                        className="input-field"
                        style={{ width: 105, padding: '6px 10px' }}
                      />
                    )}
                  </div>
                </div>

                <button type="submit" className="rose-btn" style={{ width: '100%', padding: 14 }}>
                  💌 Envoyer sur son bureau KDE
                </button>
              </form>
            )}

            {mobileTab === 'album' && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                <div>
                  <label style={{ fontSize: 12, color: 'var(--text-secondary)', display: 'block', marginBottom: 6 }}>
                    Légende du souvenir
                  </label>
                  <input
                    className="input-field"
                    type="text"
                    value={photoCaptionDraft}
                    onChange={(e) => setPhotoCaptionDraft(e.target.value)}
                    placeholder="Notre petit coin à nous..."
                  />
                </div>

                <label className="rose-btn" style={{ width: '100%', padding: 14, cursor: 'pointer' }}>
                  📸 Choisir une photo à envoyer
                  <input
                    type="file"
                    accept="image/*"
                    style={{ display: 'none' }}
                    onChange={(e) => handleFileUpload(e, false)}
                  />
                </label>

                <button
                  type="button"
                  className="secondary-btn"
                  style={{ width: '100%', padding: 12 }}
                  onClick={handleLoadSampleAlbum}
                >
                  ✨ Charger 3 photos souvenirs de démonstration
                </button>
              </div>
            )}

            {mobileTab === 'gphotos' && (
              <form onSubmit={handleConnectGooglePhotos} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
                <p style={{ fontSize: 12, color: 'var(--text-secondary)', lineHeight: 1.45 }}>
                  Colle ici le lien d&apos;un <strong>album partagé Google Photos</strong> (ex:{' '}
                  <code>https://photos.app.goo.gl/...</code>). Le démon KDE téléchargera automatiquement les
                  nouvelles photos dans le diaporama du bureau.
                </p>

                <input
                  className="input-field"
                  type="url"
                  value={gphotosUrlDraft}
                  onChange={(e) => setGphotosUrlDraft(e.target.value)}
                  placeholder="https://photos.app.goo.gl/..."
                />

                <button type="submit" className="rose-btn" style={{ width: '100%', padding: 14 }}>
                  ☁️ Synchroniser l&apos;album Google Photos
                </button>
              </form>
            )}
          </div>

          {/* Aperçu en direct à droite dans le mode compagnon */}
          <div style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
            <div className="morning-message-card">
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
                  <span className="heart-badge">♡</span>
                  <span className="kicker-label">APERÇU EN DIRECT SUR TON BUREAU KDE</span>
                </div>
                <span
                  style={{
                    background: '#3f3242',
                    color: '#deced7',
                    padding: '6px 14px',
                    borderRadius: 999,
                    fontSize: 12,
                  }}
                >
                  {scheduleMode === 'now' ? "Aujourd'hui" : `Programmé · ${scheduledTime}`}
                </span>
              </div>

              <h2 style={{ fontFamily: 'var(--font-serif)', fontSize: 30, fontWeight: 400, marginTop: 18 }}>
                Le mot de ce matin
              </h2>
              <p style={{ fontSize: 13, color: 'var(--text-secondary)', marginTop: 4 }}>{draftSenderNote}</p>
              <div className="morning-quote-body">« {draftBody} »</div>
            </div>
          </div>
        </main>
      )}

      {/* =====================================================================
          MODALE 1 : GALERIE "ALBUM PERSO" (App Mobile + Google Photos + Local)
          ===================================================================== */}
      {showAlbumModal && (
        <div className="modal-backdrop" onClick={() => setShowAlbumModal(false)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
              <div>
                <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, fontWeight: 400 }}>
                  Notre album souvenirs
                </h3>
                <p style={{ fontSize: 12, color: 'var(--text-secondary)' }}>
                  Synchronisé avec l&apos;application mobile, Google Photos et ~/Images/Nos souvenirs
                </p>
              </div>
              <button className="secondary-btn" onClick={() => setShowAlbumModal(false)}>
                ✕ Fermer
              </button>
            </div>

            <div style={{ display: 'flex', gap: 8, marginBottom: 16, flexWrap: 'wrap' }}>
              {(['all', 'app', 'gphotos', 'local'] as const).map((key) => (
                <button
                  key={key}
                  className="secondary-btn"
                  style={{
                    background: albumSourceFilter === key ? 'var(--rose-accent)' : undefined,
                    color: albumSourceFilter === key ? '#231a22' : undefined,
                    fontWeight: albumSourceFilter === key ? 600 : 400,
                  }}
                  onClick={() => setAlbumSourceFilter(key)}
                >
                  {key === 'all' && `Toutes (${state.photos.length})`}
                  {key === 'app' && '📱 App Mobile'}
                  {key === 'gphotos' && '☁️ Google Photos'}
                  {key === 'local' && '📁 Dossier Images'}
                </button>
              ))}
            </div>

            {filteredAlbumPhotos.length === 0 ? (
              <div style={{ textAlign: 'center', padding: 36, color: 'var(--text-secondary)' }}>
                Aucune photo dans cette catégorie pour le moment.
                <div style={{ marginTop: 12 }}>
                  <button className="rose-btn" onClick={handleLoadSampleAlbum}>
                    ✨ Charger des photos exemples
                  </button>
                </div>
              </div>
            ) : (
              <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(190px, 1fr))', gap: 14 }}>
                {filteredAlbumPhotos.map((photo, idx) => (
                  <div
                    key={photo.id}
                    style={{
                      background: '#251f2b',
                      borderRadius: 16,
                      overflow: 'hidden',
                      border: '1px solid #3d3142',
                      cursor: 'pointer',
                    }}
                    onClick={() => {
                      setSlideIndex(idx);
                      setShowAlbumModal(false);
                    }}
                  >
                    <img
                      src={photo.url}
                      alt={photo.caption}
                      style={{ width: '100%', height: 145, objectFit: 'cover', display: 'block' }}
                    />
                    <div style={{ padding: 10 }}>
                      <div style={{ fontSize: 12, fontWeight: 500 }}>{photo.caption}</div>
                      <div style={{ fontSize: 10, color: 'var(--rose-accent)', marginTop: 3 }}>
                        {photo.source === 'gphotos'
                          ? '☁️ Google Photos'
                          : photo.source === 'app'
                          ? '📱 App Mobile'
                          : '📁 Dossier Images'}{' '}
                        · {photo.dateLabel}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      )}

      {/* =====================================================================
          MODALE 2 : HISTORIQUE "TOUS LES MESSAGES DU MATIN"
          ===================================================================== */}
      {showHistoryModal && (
        <div className="modal-backdrop" onClick={() => setShowHistoryModal(false)}>
          <div className="modal-card" onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 16 }}>
              <div>
                <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 26, fontWeight: 400 }}>
                  Tous les messages du matin
                </h3>
                <p style={{ fontSize: 12, color: 'var(--text-secondary)' }}>
                  Clique sur un message pour le réafficher sur ton bureau.
                </p>
              </div>
              <button className="secondary-btn" onClick={() => setShowHistoryModal(false)}>
                ✕ Fermer
              </button>
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
              {state.messages.map((msg) => (
                <div
                  key={msg.id}
                  onClick={() => {
                    setState((prev) => ({ ...prev, latestMessage: msg }));
                    setShowHistoryModal(false);
                  }}
                  style={{
                    background: '#251f2b',
                    border: '1px solid #3c3140',
                    borderRadius: 16,
                    padding: 16,
                    cursor: 'pointer',
                  }}
                >
                  <div style={{ display: 'flex', justifyContent: 'space-between', fontSize: 12, marginBottom: 8 }}>
                    <span style={{ color: 'var(--rose-accent)', fontWeight: 600 }}>♡ {msg.dateLabel}</span>
                    <span style={{ color: 'var(--text-secondary)' }}>{msg.timeBadge}</span>
                  </div>
                  <div style={{ fontFamily: 'var(--font-serif)', fontSize: 17, whiteSpace: 'pre-line' }}>
                    « {msg.body} »
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* =====================================================================
          MODALE 3 : "RELIER NOS APPAREILS" (Code Couple & Lien PWA Mobile)
          ===================================================================== */}
      {showPairingModal && (
        <div className="modal-backdrop" onClick={() => setShowPairingModal(false)}>
          <div className="modal-card" style={{ maxWidth: 460 }} onClick={(e) => e.stopPropagation()}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 14 }}>
              <h3 style={{ fontFamily: 'var(--font-serif)', fontSize: 25, fontWeight: 400 }}>
                Relier nos appareils
              </h3>
              <button className="secondary-btn" onClick={() => setShowPairingModal(false)}>
                ✕
              </button>
            </div>
            <p style={{ fontSize: 13, color: 'var(--text-secondary)', lineHeight: 1.45, marginBottom: 18 }}>
              Ouvre l&apos;application compagnon sur son téléphone avec ce code couple pour que ses messages du
              matin et ses photos arrivent directement sur ton bureau Nobara KDE :
            </p>
            <div
              style={{
                background: '#FAF5F7',
                color: '#221A23',
                borderRadius: 20,
                padding: 24,
                textAlign: 'center',
                border: '3px solid var(--rose-accent)',
                marginBottom: 16,
              }}
            >
              <div style={{ fontSize: 28, marginBottom: 6 }}>♡</div>
              <div style={{ fontSize: 10, letterSpacing: '0.2em', color: '#6E5563' }}>CODE SECRET COUPLE</div>
              <div style={{ fontSize: 24, fontWeight: 700, marginTop: 4 }}>{state.pairingCode}</div>
            </div>
            <button
              className="rose-btn"
              style={{ width: '100%', padding: 13 }}
              onClick={() => {
                setShowPairingModal(false);
                setViewMode('companion-mobile');
              }}
            >
              📱 Ouvrir la Web App Mobile Compagnon
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
