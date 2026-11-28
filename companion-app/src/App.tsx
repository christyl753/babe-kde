import React, { useEffect, useState } from 'react';
import QRCode from 'qrcode';
import {
  compressImageFile,
  configureRemoteConnection,
  DaemonStateResponse,
  fetchDaemonState,
  initClientConfigFromUrl,
  isSupabaseDirectMode,
  RemoteConnectionMode,
  sendMorningMessage,
  uploadSouvenirPhoto,
} from './lib/syncService';

export default function App() {
  const [initialCfg] = useState(() => initClientConfigFromUrl());
  const [pairingCode, setPairingCode] = useState<string>(initialCfg.pairingCode);
  const [connected, setConnected] = useState<boolean>(false);
  const [daemonState, setDaemonState] = useState<DaemonStateResponse | null>(null);
  const [activeTab, setActiveTab] = useState<'morning' | 'souvenirs' | 'remote'>('morning');

  // Compositeur du mot du matin
  const [body, setBody] = useState(
    "Coucou mon amour,\nJ'espère que tu as bien dormi.\nUn petit mot pour te rappeler que je t’aime.\nPasse une belle journée."
  );
  const [senderNote, setSenderNote] = useState("Un message d'elle, rien que pour toi.");
  const [deliveryMode, setDeliveryMode] = useState<'now' | 'scheduled'>('now');
  const [scheduledTime, setScheduledTime] = useState('07:30');

  // Envoi de photo souvenir
  const [caption, setCaption] = useState('Notre petit coin à nous.');
  const [setAsMenuCover, setSetAsMenuCover] = useState(false);

  // Configuration de l'instance à distance & génération du QR Code (Zéro coût partagé)
  const [remoteMode, setRemoteMode] = useState<RemoteConnectionMode>('lan');
  const [customPublicUrl, setCustomPublicUrl] = useState('');
  const [hostedCompanionBaseUrl, setHostedCompanionBaseUrl] = useState('');
  const [supabaseUrl, setSupabaseUrl] = useState(initialCfg.supabaseUrl);
  const [supabaseAnonKey, setSupabaseAnonKey] = useState(initialCfg.supabaseKey);

  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ text: string; isError?: boolean } | null>(null);
  const [qrDataUrl, setQrDataUrl] = useState<string>('');

  const showToast = (text: string, isError = false) => {
    setNotice({ text, isError });
    window.setTimeout(() => setNotice(null), 4500);
  };

  const refreshState = async () => {
    try {
      const st = await fetchDaemonState(pairingCode);
      setDaemonState(st);
      setConnected(true);
      if (st.pairing) {
        if (st.pairing.mode) setRemoteMode(st.pairing.mode);
        if (st.pairing.customPublicUrl !== undefined) setCustomPublicUrl(st.pairing.customPublicUrl);
        if (st.pairing.hostedCompanionBaseUrl !== undefined) {
          setHostedCompanionBaseUrl(st.pairing.hostedCompanionBaseUrl);
        }
        if (st.pairing.supabaseUrl) setSupabaseUrl(st.pairing.supabaseUrl);
      }
    } catch {
      setConnected(isSupabaseDirectMode());
    }
  };

  useEffect(() => {
    refreshState();
    const timer = window.setInterval(refreshState, 6000);
    return () => window.clearInterval(timer);
  }, []);

  const handleSubmitMessage = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!body.trim() || busy) return;
    setBusy(true);
    try {
      localStorage.setItem('babe_kde_pair_code', pairingCode.trim());
      const updated = await sendMorningMessage({
        pairingCode: pairingCode.trim(),
        body: body.trim(),
        senderNote: senderNote.trim() || "Un message d'elle, rien que pour toi.",
        scheduledTime,
        deliverImmediately: deliveryMode === 'now',
      });
      if (updated) setDaemonState(updated);
      setConnected(true);
      showToast(
        deliveryMode === 'now'
          ? '💌 Ton mot doux est envoyé sur son bureau KDE !'
          : `⏰ Ton mot doux est programmé pour ${scheduledTime} sur son bureau KDE.`
      );
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Bureau KDE injoignable.', true);
    } finally {
      setBusy(false);
    }
  };

  const handlePhotoChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file || busy) return;
    setBusy(true);
    try {
      const dataUrl = await compressImageFile(file);
      const updated = await uploadSouvenirPhoto({
        pairingCode: pairingCode.trim(),
        caption: caption.trim() || 'Notre petit coin à nous.',
        imageDataUrl: dataUrl,
        setAsFavorite: setAsMenuCover,
      });
      if (updated) setDaemonState(updated);
      setConnected(true);
      showToast('📸 Photo ajoutée à « Nos souvenirs » sur son bureau KDE.');
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Envoi de la photo impossible.', true);
    } finally {
      setBusy(false);
      e.target.value = '';
    }
  };

  const handleApplyRemoteConfig = async (
    action?: 'start_tunnel' | 'stop_tunnel' | 'regenerate_code'
  ) => {
    setBusy(true);
    try {
      const updated = await configureRemoteConnection({
        mode: action === 'start_tunnel' ? 'tunnel' : remoteMode,
        action,
        pairingCode: pairingCode.trim(),
        customPublicUrl: customPublicUrl.trim(),
        hostedCompanionBaseUrl: hostedCompanionBaseUrl.trim(),
        supabaseUrl: supabaseUrl.trim(),
        supabaseAnonKey: supabaseAnonKey.trim(),
      });
      setDaemonState(updated);
      if (updated.pairing?.code) setPairingCode(updated.pairing.code);
      if (updated.pairing?.mode) setRemoteMode(updated.pairing.mode);
      if (updated.pairing?.tunnelError && (action === 'start_tunnel' || remoteMode === 'tunnel')) {
        showToast(updated.pairing.tunnelError, true);
      } else {
        showToast('✨ Configuration appliquée et QR Code de connexion mis à jour !');
      }
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : 'Configuration locale mise à jour pour le QR Code.',
        false
      );
    } finally {
      setBusy(false);
    }
  };

  // URL finale encodée dans le QR Code (généré 100% localement dans le navigateur, sans service tiers)
  const finalQrUrl =
    daemonState?.pairing?.companionUrl ||
    `${window.location.origin}${window.location.pathname}?pair=${encodeURIComponent(pairingCode)}${
      supabaseUrl && supabaseAnonKey
        ? `&mode=supabase&sbUrl=${encodeURIComponent(supabaseUrl)}&sbKey=${encodeURIComponent(
            supabaseAnonKey
          )}`
        : ''
    }`;

  useEffect(() => {
    let active = true;
    QRCode.toDataURL(finalQrUrl, {
      width: 220,
      margin: 1,
      color: { dark: '#221A23', light: '#FAF5F7' },
    })
      .then((url) => {
        if (active) setQrDataUrl(url);
      })
      .catch(() => {
        if (active) setQrDataUrl('');
      });
    return () => {
      active = false;
    };
  }, [finalQrUrl]);

  return (
    <div className="companion-page">
      {notice && (
        <div className={`toast-banner ${notice.isError ? 'error' : ''}`}>{notice.text}</div>
      )}

      <main className="companion-grid">
        {/* Colonne Mobile : Compositeur & Configuration d'accès à distance */}
        <section className="card-shell">
          <header className="shell-header">
            <div className="brand-row">
              <span className="heart-icon-box">♡</span>
              <div>
                <h1 className="serif-brand">Toi &amp; moi</h1>
                <p className="subtle-caption">
                  {daemonState?.pairing?.modeLabel ||
                    (isSupabaseDirectMode()
                      ? 'Connecté à distance (Cloud 24h/24)'
                      : 'Application compagnon · Bureau KDE')}
                </p>
              </div>
            </div>
            <span className={`status-pill ${connected ? 'online' : 'offline'}`}>
              {connected ? '● Relié' : '○ Hors ligne'}
            </span>
          </header>

          <div className="code-bar">
            <label htmlFor="pair-input">CODE COUPLE</label>
            <input
              id="pair-input"
              type="text"
              value={pairingCode}
              onChange={(e) => setPairingCode(e.target.value)}
              placeholder="TOI-MOI-2711"
            />
          </div>

          <nav className="tab-switcher" style={{ gridTemplateColumns: '1fr 1fr 1fr' }}>
            <button
              type="button"
              className={`tab-btn ${activeTab === 'morning' ? 'active' : ''}`}
              onClick={() => setActiveTab('morning')}
            >
              💌 Mot du matin
            </button>
            <button
              type="button"
              className={`tab-btn ${activeTab === 'souvenirs' ? 'active' : ''}`}
              onClick={() => setActiveTab('souvenirs')}
            >
              📸 Souvenirs
            </button>
            <button
              type="button"
              className={`tab-btn ${activeTab === 'remote' ? 'active' : ''}`}
              onClick={() => setActiveTab('remote')}
            >
              🌐 À distance &amp; QR
            </button>
          </nav>

          {activeTab === 'morning' && (
            <form onSubmit={handleSubmitMessage} className="form-stack">
              <div>
                <label className="field-label">Ton message pour son bureau</label>
                <textarea
                  className="serif-textarea"
                  rows={5}
                  value={body}
                  onChange={(e) => setBody(e.target.value)}
                  placeholder="Coucou mon amour..."
                />
              </div>

              <div>
                <label className="field-label">Sous-titre</label>
                <input
                  className="text-input"
                  type="text"
                  value={senderNote}
                  onChange={(e) => setSenderNote(e.target.value)}
                />
              </div>

              <div className="schedule-box">
                <span className="field-label" style={{ marginBottom: 8 }}>
                  Affichage sur son bureau
                </span>
                <div className="schedule-row">
                  <button
                    type="button"
                    className={`choice-btn ${deliveryMode === 'now' ? 'selected' : ''}`}
                    onClick={() => setDeliveryMode('now')}
                  >
                    Maintenant
                  </button>
                  <button
                    type="button"
                    className={`choice-btn ${deliveryMode === 'scheduled' ? 'selected' : ''}`}
                    onClick={() => setDeliveryMode('scheduled')}
                  >
                    À l&apos;heure du réveil
                  </button>
                  {deliveryMode === 'scheduled' && (
                    <input
                      type="time"
                      className="time-input"
                      value={scheduledTime}
                      onChange={(e) => setScheduledTime(e.target.value)}
                    />
                  )}
                </div>
              </div>

              <button type="submit" className="primary-rose-btn" disabled={busy}>
                {busy ? 'Envoi en cours...' : 'Envoyer sur son bureau'}
              </button>
            </form>
          )}

          {activeTab === 'souvenirs' && (
            <div className="form-stack">
              <div>
                <label className="field-label">Légende de la photo</label>
                <input
                  className="text-input"
                  type="text"
                  value={caption}
                  onChange={(e) => setCaption(e.target.value)}
                  placeholder="Notre petit coin à nous."
                />
              </div>

              <label className="checkbox-row">
                <input
                  type="checkbox"
                  checked={setAsMenuCover}
                  onChange={(e) => setSetAsMenuCover(e.target.checked)}
                />
                <span>Afficher aussi dans l&apos;ovale du menu KDE (« Votre photo préférée »)</span>
              </label>

              <label className="primary-rose-btn file-btn">
                {busy ? 'Transfert...' : 'Choisir une photo sur mon téléphone'}
                <input
                  type="file"
                  accept="image/*"
                  hidden
                  onChange={handlePhotoChange}
                  disabled={busy}
                />
              </label>

              {daemonState && daemonState.photos.length > 0 && (
                <div className="souvenirs-mini-grid">
                  {daemonState.photos.slice(0, 6).map((p) => (
                    <figure key={p.id} className="souvenir-thumb">
                      {p.imageUrl && <img src={p.imageUrl} alt={p.caption} loading="lazy" />}
                      <figcaption>{p.caption}</figcaption>
                    </figure>
                  ))}
                </div>
              )}
            </div>
          )}

          {activeTab === 'remote' && (
            <div className="form-stack">
              <p className="subtle-caption" style={{ lineHeight: 1.45 }}>
                Chaque utilisateur configure son propre moyen d&apos;accès à distance (aucun serveur
                payant imposé). Une fois configuré, le <strong>QR Code</strong> ci-dessous (et dans
                le bouton KDE <em>« Relier nos appareils »</em>) permet à ta petite amie de se
                connecter en 1 scan.
              </p>

              <div>
                <label className="field-label">Moyen de connexion</label>
                <div
                  style={{
                    display: 'grid',
                    gridTemplateColumns: '1fr 1fr',
                    gap: 8,
                    marginTop: 6,
                  }}
                >
                  {(
                    [
                      { key: 'tunnel', label: '🌐 Tunnel HTTPS (1 clic)' },
                      { key: 'supabase', label: '☁️ Cloud 24h/24 (Supabase)' },
                      { key: 'custom', label: '🔗 URL / Tailscale / VPS' },
                      { key: 'lan', label: '🏠 Wi-Fi Local' },
                    ] as const
                  ).map((item) => (
                    <button
                      key={item.key}
                      type="button"
                      className={`choice-btn ${remoteMode === item.key ? 'selected' : ''}`}
                      onClick={() => setRemoteMode(item.key)}
                    >
                      {item.label}
                    </button>
                  ))}
                </div>
              </div>

              {remoteMode === 'tunnel' && (
                <div className="schedule-box">
                  <p className="subtle-caption" style={{ marginBottom: 10, lineHeight: 1.4 }}>
                    Crée gratuitement une adresse publique{' '}
                    <code>https://....trycloudflare.com</code> reliée à ton PC Nobara Linux via{' '}
                    <code>cloudflared</code>. Ta petite amie peut t&apos;écrire depuis n&apos;importe
                    où (4G/5G/autre ville).
                  </p>
                  <button
                    type="button"
                    className="primary-rose-btn"
                    disabled={busy}
                    onClick={() => handleApplyRemoteConfig('start_tunnel')}
                  >
                    {busy ? 'Démarrage du tunnel...' : '🚀 Activer le Tunnel HTTPS & Générer le QR'}
                  </button>
                </div>
              )}

              {remoteMode === 'supabase' && (
                <div className="form-stack">
                  <p className="subtle-caption" style={{ lineHeight: 1.4 }}>
                    Utilise ton propre projet gratuit <strong>Supabase</strong> (exécute{' '}
                    <code>supabase/schema.sql</code>). Ta petite amie peut t&apos;envoyer un mot
                    même quand ton PC est éteint : le bureau KDE le récupère dès l&apos;allumage.
                  </p>
                  <div>
                    <label className="field-label">Supabase Project URL</label>
                    <input
                      className="text-input"
                      type="url"
                      value={supabaseUrl}
                      onChange={(e) => setSupabaseUrl(e.target.value)}
                      placeholder="https://xyz.supabase.co"
                    />
                  </div>
                  <div>
                    <label className="field-label">Supabase Anon Public Key</label>
                    <input
                      className="text-input"
                      type="password"
                      value={supabaseAnonKey}
                      onChange={(e) => setSupabaseAnonKey(e.target.value)}
                      placeholder="eyJhbGciOiJIUzI1NiIsInR5..."
                    />
                  </div>
                  <div>
                    <label className="field-label">
                      URL publique de la PWA (optionnel, ex: GitHub Pages / Vercel / Tunnel)
                    </label>
                    <input
                      className="text-input"
                      type="url"
                      value={hostedCompanionBaseUrl}
                      onChange={(e) => setHostedCompanionBaseUrl(e.target.value)}
                      placeholder="https://ton-pseudo.github.io/babe-kde"
                    />
                  </div>
                  <button
                    type="button"
                    className="primary-rose-btn"
                    disabled={busy}
                    onClick={() => handleApplyRemoteConfig()}
                  >
                    Enregistrer Cloud 24h/24 &amp; Générer le QR Code
                  </button>
                </div>
              )}

              {remoteMode === 'custom' && (
                <div className="form-stack">
                  <div>
                    <label className="field-label">
                      URL publique vers ton démon (Tailscale Funnel, Ngrok, VPS, domaine perso)
                    </label>
                    <input
                      className="text-input"
                      type="url"
                      value={customPublicUrl}
                      onChange={(e) => setCustomPublicUrl(e.target.value)}
                      placeholder="https://mon-bureau.ts.net"
                    />
                  </div>
                  <button
                    type="button"
                    className="primary-rose-btn"
                    disabled={busy}
                    onClick={() => handleApplyRemoteConfig()}
                  >
                    Appliquer l&apos;URL &amp; Générer le QR Code
                  </button>
                </div>
              )}

              {remoteMode === 'lan' && (
                <button
                  type="button"
                  className="primary-rose-btn"
                  disabled={busy}
                  onClick={() => handleApplyRemoteConfig()}
                >
                  Activer le mode Wi-Fi Local &amp; Générer le QR Code
                </button>
              )}

              {/* Aperçu du QR Code généré localement (aucune donnée envoyée à un service tiers) */}
              <div
                style={{
                  background: '#FAF5F7',
                  color: '#221A23',
                  borderRadius: 20,
                  padding: 16,
                  textAlign: 'center',
                  border: '3px solid #F2B8CC',
                  marginTop: 6,
                }}
              >
                {qrDataUrl && (
                  <img
                    src={qrDataUrl}
                    alt="QR Code de connexion"
                    style={{ width: 170, height: 170, display: 'block', margin: '0 auto 8px' }}
                  />
                )}
                <div style={{ fontSize: 11, fontWeight: 600, wordBreak: 'break-all' }}>
                  {finalQrUrl}
                </div>
              </div>

              <button
                type="button"
                className="choice-btn selected"
                style={{ width: '100%', padding: 11, textAlign: 'center' }}
                onClick={() => {
                  navigator.clipboard.writeText(finalQrUrl);
                  showToast('📋 Lien copié ! Envoie-le à ta petite amie par message.');
                }}
              >
                📋 Copier le lien d&apos;invitation à envoyer à ta petite amie
              </button>
            </div>
          )}
        </section>

        {/* Colonne Aperçu : Rendu exact de la carte KDE "Le mot de ce matin" */}
        <section className="preview-column">
          <div className="morning-preview-card">
            <div className="preview-top-row">
              <div className="brand-row">
                <span className="heart-icon-box">♡</span>
                <span className="kicker">TOI &amp; MOI</span>
              </div>
              <span className="time-pill">
                {deliveryMode === 'now' ? "Aujourd'hui" : `Programmé · ${scheduledTime}`}
              </span>
            </div>

            <h2 className="preview-serif-title">Le mot de ce matin</h2>
            <p className="subtle-caption">{senderNote}</p>

            <blockquote className="preview-quote">« {body} »</blockquote>

            <div className="preview-footer">
              <span>À garder près de soi.</span>
              <span>
                {daemonState?.latestMessage
                  ? `Actuel sur le PC : ${daemonState.latestMessage.timeBadge}`
                  : 'Aperçu en direct'}
              </span>
            </div>
          </div>
        </section>
      </main>
    </div>
  );
}
