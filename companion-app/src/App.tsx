import React, { useEffect, useState } from 'react';
import {
  compressImageFile,
  DaemonStateResponse,
  fetchDaemonState,
  getInitialPairingCode,
  sendMorningMessage,
  uploadSouvenirPhoto,
} from './lib/syncService';

export default function App() {
  const [pairingCode, setPairingCode] = useState<string>(() => getInitialPairingCode());
  const [connected, setConnected] = useState<boolean>(false);
  const [daemonState, setDaemonState] = useState<DaemonStateResponse | null>(null);
  const [activeTab, setActiveTab] = useState<'morning' | 'souvenirs'>('morning');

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

  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<{ text: string; isError?: boolean } | null>(null);

  const showToast = (text: string, isError = false) => {
    setNotice({ text, isError });
    window.setTimeout(() => setNotice(null), 4200);
  };

  const refreshState = async () => {
    try {
      const st = await fetchDaemonState();
      setDaemonState(st);
      setConnected(true);
    } catch {
      setConnected(false);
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
      setDaemonState(updated);
      setConnected(true);
      showToast(
        deliveryMode === 'now'
          ? 'Ton mot doux est affiché sur son bureau KDE.'
          : `Ton mot doux est programmé pour ${scheduledTime}.`
      );
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Bureau KDE injoignable sur le réseau.', true);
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
      setDaemonState(updated);
      setConnected(true);
      showToast('Photo ajoutée à « Nos souvenirs » sur son bureau KDE.');
    } catch (err) {
      showToast(err instanceof Error ? err.message : 'Envoi de la photo impossible.', true);
    } finally {
      setBusy(false);
      e.target.value = '';
    }
  };

  return (
    <div className="companion-page">
      {notice && (
        <div className={`toast-banner ${notice.isError ? 'error' : ''}`}>
          {notice.text}
        </div>
      )}

      <main className="companion-grid">
        {/* Colonne Mobile : Compositeur épuré fidèle à l'univers Toi & moi */}
        <section className="card-shell">
          <header className="shell-header">
            <div className="brand-row">
              <span className="heart-icon-box">♡</span>
              <div>
                <h1 className="serif-brand">Toi &amp; moi</h1>
                <p className="subtle-caption">Application compagnon · Bureau KDE</p>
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

          <nav className="tab-switcher">
            <button
              type="button"
              className={`tab-btn ${activeTab === 'morning' ? 'active' : ''}`}
              onClick={() => setActiveTab('morning')}
            >
              Le mot du matin
            </button>
            <button
              type="button"
              className={`tab-btn ${activeTab === 'souvenirs' ? 'active' : ''}`}
              onClick={() => setActiveTab('souvenirs')}
            >
              Nos souvenirs
            </button>
          </nav>

          {activeTab === 'morning' ? (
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
          ) : (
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
                <input type="file" accept="image/*" hidden onChange={handlePhotoChange} disabled={busy} />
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
