# ♡ Toi & moi · Notre petit univers — Environnement KDE Plasma 6 & App Compagnon

Un environnement de bureau complet pour **KDE Plasma 6** (optimisé et testé pour **Nobara Linux / Fedora KDE**) reproduisant fidèlement le design éditorial des maquettes **« Toi & moi · Notre petit univers »**, accompagné de son **démon de synchronisation** et de sa **Web App / PWA Mobile compagnon** permettant d'envoyer des **messages personnalisés dès le matin** et de partager un **diaporama / album photo** (Album perso mobile, **Google Photos** et dossier local `~/Images/Nos souvenirs`).

---

## ✨ Aperçu des Maquettes & Composants

| Maquette 01 — Menu KDE · Toi & moi | Maquette 02 — Bureau KDE · Notre petit univers | Maquette 03 — Messages du matin |
| :---: | :---: | :---: |
| ![Menu KDE](./maquette/01%20-%20Menu%20KDE%20·%20Toi%20&%20moi.png) | ![Bureau KDE](./maquette/02%20-%20Bureau%20KDE%20·%20Notre%20petit%20univers.png) | ![Messages du matin](./maquette/03%20-%20Bureau%20KDE%20·%20Toi%20&%20moi,%20messages%20du%20matin.png) |

---

## 🧩 Ce qui est inclus dans ce dépôt

1. **5 Plasmoids natifs KDE Plasma 6 (`plasmoids/`)** :
   - `org.babe.toiEtMoi.launcher` : **Menu d'applications KDE « Toi & moi »** avec bouton cœur rose dans le dock, cadre photo ovale à gauche (*« Votre photo préférée, ici »*), recherche d'applications, grille des favoris (*Firefox, Dolphin, Konsole, Elisa, Gwenview, Réglages*), accès rapide à *Nos souvenirs* et boutons de session Plasma (*Verrouiller, Veille, Éteindre*).
   - `org.babe.toiEtMoi.photoframe` : **Cadre Photo Diaporama & Album Perso** (*« LE PLUS BEAU DU DÉCOR — Nous, tout simplement. »*) avec lecture/pause du diaporama, légendes personnalisées et galerie modale plein écran filtrable par source (*App Mobile*, *Google Photos*, *Dossier Images*).
   - `org.babe.toiEtMoi.morningmessage` : **Widget « Le mot de ce matin » & « Relier nos appareils »** affichant le message quotidien envoyé depuis le téléphone, l'historique *« Tous les messages »* et le QR Code d'appairage.
   - `org.babe.toiEtMoi.header` : **En-tête éditorial** (*« Un peu de nous, partout. »*) + grande horloge avec sous-titre dynamique selon le moment de la journée.
   - `org.babe.toiEtMoi.music` : **Mini-lecteur musical** (*« Votre playlist à deux — Elisa »*) connecté à `playerctl` / MPRIS2.
2. **Thème KDE Plasma 6 (`kde-theme/`)** :
   - Jeu de couleurs `ToiEtMoi.colors`, fond d'écran 4K velouté prune/rose poudré `NotrePetitUnivers` et script d'agencement automatique `apply-layout.js`.
3. **Démon de synchronisation (`sync-daemon/`)** :
   - Service utilisateur `babe-kde-syncd` (API locale port `8765` + pont Cloud Supabase + extracteur d'album partagé **Google Photos** + surveillance de `~/Images/Nos souvenirs`).
   - Gestion des **messages programmés** pour le réveil (ex. écrit la veille, affiché à `07:30` avec notification KDE).
4. **Application Mobile Compagnon & Simulateur KDE Live (`companion-app/`)** :
   - PWA React/TypeScript permettant d'écrire ou programmer le mot du matin, d'envoyer des photos souvenirs, de lier un album partagé Google Photos, et de prévisualiser le bureau KDE en direct dans le navigateur.

---

## 🚀 Installation rapide sur Nobara Linux (Fedora KDE Plasma 6)

Sur ton système **Nobara Linux (KDE Plasma 6)**, ouvre un terminal et exécute :

```bash
git clone https://github.com/christyl753/babe-kde.git
cd babe-kde
chmod +x scripts/install-kde.sh
./scripts/install-kde.sh
```

### Appliquer la disposition complète du bureau (optionnel)

Pour placer automatiquement tous les widgets et configurer la barre inférieure flottante :

```bash
qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat kde-theme/layout-script/apply-layout.js)"
```

Ou ajoute-les manuellement : **Clic droit sur le bureau → Entrer en mode édition → Ajouter des composants graphiques → Recherche « Toi & moi »**.

---

## 📱 Lancer l'Application Mobile Compagnon (et le Simulateur Live)

```bash
cd companion-app
npm install
npm run dev
```

Ouvre ensuite `http://localhost:5173` (ou l'adresse IP locale de ton PC Nobara depuis un téléphone sur le même Wi-Fi, ou déploie `companion-app` sur Vercel/Netlify/Cloudflare Pages avec `supabase/schema.sql`).
