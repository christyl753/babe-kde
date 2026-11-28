# ♡ Toi & moi · Notre petit univers — Environnement KDE Plasma 6

Environnement complet et sur mesure pour **KDE Plasma 6** (optimisé pour **Nobara Linux / Fedora KDE**), conçu pour reproduire au pixel près les maquettes **« Toi & moi · Notre petit univers »**, sans éléments parasites ni fausses intégrations.

---

## ✨ Aperçu des Maquettes de Référence

| Maquette 01 — Menu KDE · Toi & moi | Maquette 02 — Bureau KDE · Notre petit univers | Maquette 03 — Messages du matin |
| :---: | :---: | :---: |
| ![Menu KDE](./maquette/01%20-%20Menu%20KDE%20·%20Toi%20&%20moi.png) | ![Bureau KDE](./maquette/02%20-%20Bureau%20KDE%20·%20Notre%20petit%20univers.png) | ![Messages du matin](./maquette/03%20-%20Bureau%20KDE%20·%20Toi%20&%20moi,%20messages%20du%20matin.png) |

---

## 🧩 Architecture Refondue

1. **6 Plasmoids natifs KDE Plasma 6 (`plasmoids/`)** avec moteur d'icônes vectorielles fines (`VectorIcon.qml`) et mise à l'échelle responsive multi-résolution :
   - `org.babe.toiEtMoi.launcher` : **Menu KDE « Toi & moi »** ouvrable à la fois au clic sur le cœur rose **et via la touche Windows (`Meta` / `Super`)**. Affiche la vraie photo préférée choisie (sans diaporama forcé), les 6 essentiels détectés sur le système (Brave/Firefox, Dolphin, Konsole, VLC/Elisa, Gwenview, Réglages), le catalogue réel de toutes les applications installées sur Linux, l'accès à `~/Images/Nos souvenirs` et les actions de session Plasma.
   - `org.babe.toiEtMoi.dock` : **Barre Dock inférieure flottante** fidèle aux maquettes 02 & 03 (raccourcis vectoriels avec indicateur rose de fenêtre active, sélecteur central **« 01 Notre espace | 02 »** relié à KWin, statut réseau/volume PipeWire/batterie, horloge 24h française et bouton Afficher le bureau).
   - `org.babe.toiEtMoi.header` : **En-tête éditorial** (*« Un peu de nous, partout. »* en `Playfair Display`) + grande horloge alignée sur la colonne droite.
   - `org.babe.toiEtMoi.morningmessage` : **« Le mot de ce matin »** & **« Relier nos appareils »** avec historique et vrai QR code natif KDE (`org.kde.prison`).
   - `org.babe.toiEtMoi.photoframe` : **« LE PLUS BEAU DU DÉCOR — Nous, tout simplement. »** synchronisé directement avec `~/Images/Nos souvenirs`.
   - `org.babe.toiEtMoi.music` : **Mini-lecteur musical** connecté en direct à MPRIS2 / `playerctl`.
2. **Organisation en 2 Bureaux Virtuels KWin** :
   - **Bureau `01 · Notre espace`** : dédié au tableau de bord éditorial (anciens widgets tiers et icônes du bureau masqués proprement sans toucher à tes fichiers dans `~/Bureau`).
   - **Bureau `02`** : espace de travail épuré libre de tout widget pour tes fenêtres et projets.
3. **Thème KDE Plasma 6 complet (`kde-theme/`)** :
   - Vrai thème SVG `ToiEtMoi` (`widgets/panel-background.svg`, `dialogs/background.svg`, `plasmarc`), palette `ToiEtMoi.colors`, fond 4K `NotrePetitUnivers` et téléchargement automatique de la police **Playfair Display**.
4. **Démon local autonome & Web App Mobile Compagnon (`sync-daemon/` + `companion-app/`)** :
   - `babe-kde-syncd` (100 % bibliothèque standard Python 3, zéro dépendance cloud inutile) sert directement la PWA mobile compilée et l'API locale sur `http://<IP_PC>:8765` (Wi-Fi local ou Tailscale) et délivre à l'heure prévue les mots du matin programmés.

---

## 🚀 Installation en une seule commande (Nobara / Fedora KDE Plasma 6)

```bash
chmod +x scripts/install-kde.sh scripts/uninstall-kde.sh scripts/configure-plasma-exact.py
./scripts/install-kde.sh
```

Le script installe les polices, le thème SVG, les 6 plasmoids, compile l'application mobile, démarre le service `babe-kde-syncd`, nettoie l'ancien agencement et verrouille automatiquement le cadrage exact selon la résolution de ton écran.

### Désinstallation

```bash
./scripts/uninstall-kde.sh
```


---

## 🌐 Écrire les messages à distance (instance configurable par chaque utilisateur)

Aucun serveur n'est imposé ni payé par l'auteur du projet : **chaque personne qui clone le dépôt choisit son propre moyen de connexion**. Une fois la configuration faite, le **QR code** (et le lien à copier) est généré automatiquement dans le bouton **« Relier nos appareils »** du widget *Le mot de ce matin*.

| Mode | Fonctionne PC éteint ? | Ce qu'il faut |
| --- | :---: | --- |
| 🏠 **Wi-Fi local** | ❌ | Rien (même réseau) |
| 🌐 **Tunnel HTTPS (1 clic)** | ❌ | `cloudflared` (gratuit, sans compte) — génère une URL `https://….trycloudflare.com` |
| ☁️ **Cloud 24h/24 (Supabase perso)** | ✅ | Un projet Supabase gratuit **à toi** + exécuter [`supabase/schema.sql`](supabase/schema.sql) |
| 🔗 **URL personnalisée** | selon l'hébergement | Tailscale Funnel, Ngrok, VPS ou domaine perso |

### Configurer

- **Depuis le bureau KDE** : widget *Le mot de ce matin* → **Relier nos appareils** → choisir le mode → le QR code se met à jour.
- **Depuis le terminal** :
  ```bash
  ./scripts/configure-remote.sh
  ```
  (affiche aussi le QR code dans le terminal si `qrencode` est installé)
- **Démarrer directement en mode tunnel** : `python3 ~/.local/share/babe-kde/bin/babe_kde_syncd.py --start-tunnel`

### Sécurité

- Le **code couple est obligatoire** pour envoyer un message ou une photo (régénérable via « ↻ Nouveau code »).
- La **configuration** (`/api/remote-config`) n'est acceptée **que depuis le PC lui-même** : les requêtes relayées par un tunnel sont refusées.
- En mode Supabase, la clé *anon* est incluse dans le lien d'invitation : ne partage ce lien qu'avec ta partenaire.
