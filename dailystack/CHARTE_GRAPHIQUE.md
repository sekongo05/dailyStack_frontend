# Charte Graphique Officielle — DailyStack

> **Identité visuelle v2.0 — « Cobalt & Flamme »**
> *Construire sa maîtrise technique brique par brique, chaque jour.*

---

## 1. Concept & Symbolique du Logo

L'emblème **DailyStack** fusionne les deux piliers du produit en un signe géométrique unique, lisible de `16×16 px` (favicon) jusqu'à `1024×1024 px` (App Store / Play Store) :

1. **L'Empilement Ascendant (*The Stack*)** :
   Deux chevrons/losanges isométriques superposés en **Bleu Cobalt** représentent les couches d'architecture logicielle (Backend, Base de données, Conteneurs, Cloud) qui s'accumulent solidement jour après jour.
2. **La Flamme Géométrique (*Daily Spark*)** :
   Au sommet de la pile, une flamme stylisée facettée en dégradé **Orange Vif → Ambre Or** incarne la régularité quotidienne (*streak*), l'énergie d'apprentissage et l'étincelle de compréhension.

```text
            /\          <-- Flamme Ambre / Orange (#FBBF24 -> #EA580C)
           /  \             Énergie quotidienne & série (Daily)
          / /\ \
          \ \/ /
        .-'    '-.      <-- Strate 2 : Cobalt Lumineux (#3B82F6 -> #2563EB)
      .'          '.        Progression active
      '.          .'
        '-.    .-'
      .-'        '-.    <-- Strate 1 : Cobalt Profond (#1D4ED8 -> #1E3A8A)
    .'              '.      Fondations d'ingénierie (Stack)
    '.              .'
      '-.        .-'
```

---

## 2. Palette Chromatique Officielle

### Couleurs de Marque (Logo & Accents Primaires)
| Rôle | Nom | Code Hex | Usage |
|---|---|---|---|
| **Primaire** | **Cobalt Royal** | `#1D4ED8` | Boutons principaux, liens actifs, états sélectionnés, strate centrale |
| **Primaire Clair** | **Cobalt Lumineux** | `#3B82F6` | Mode sombre, reflets supérieurs de la pile, focus |
| **Primaire Sombre** | **Cobalt Abysse** | `#1E3A8A` | Socle inférieur du logo, états pressés |
| **Surface Marque** | **Brume Cobalt** | `#EFF6FF` | Fonds de badges et cartes mises en avant (mode clair) |
| **Accent Flamme** | **Orange Vif** | `#F97316` | Flamme de série (*streak*), badges d'élan quotidien, base de la flamme du logo |
| **Cœur d'Étincelle** | **Ambre Or** | `#FBBF24` | Pointe lumineuse de la flamme du logo, récompenses |
| **Fond d'Emblème** | **Nuit Cobalt** | `#0B132B` | Arrière-plan officiel de l'icône d'application (Android, iOS, PWA) |

### Couleurs Métier & Sémantiques
| Rôle | Code Hex | Usage |
|---|---|---|
| **Domaine Backend** | `#059669` | Badges et repères visuels du parcours Backend / Java |
| **Domaine DevOps** | `#0284C7` | Badges et repères visuels du parcours DevOps / Cloud |
| **Succès** | `#059669` | Bonne réponse QCM, leçon validée |
| **Avertissement** | `#D97706` | Révision échue, flamme en danger |
| **Erreur** | `#DC2626` | Mauvaise réponse, alerte critique |

---

## 3. Proportions & Règles de Construction du Logo

- **Conteneur d'application (`AppLogo` & App Icons)** :
  - Carré aux coins adoucis (`borderRadius = 26 %` de la taille dans l'UI Flutter ; masque système natif sur iOS/Android).
  - Fond dégradé radial/linéaire subtil **Nuit Cobalt** (`#111C38` en haut → `#090F20` en bas) avec liseré intérieur `#1E3A6E` (`1.2 px`).
- **Zone de sécurité (*Safe Zone*)** :
  - Marges minimales de **16 %** tout autour du symbole (portées à **20 %** sur les icônes Android/PWA `maskable` pour éviter toute coupure circulaire).
- **Interdits** :
  - Ne jamais écraser les proportions du symbole ni modifier l'ordre chromatique (Cobalt en base, Ambre/Orange au sommet).
  - Ne jamais placer la flamme Ambre sur un fond jaune/blanc sans le conteneur Nuit Cobalt (perte de contraste).
  - Sur iOS (`AppIcon.appiconset`), conserver un fond **100 % opaque** (aucune transparence alpha).

---

## 4. Typographie

- **Titres & Interface** : `Plus Jakarta Sans` / `Inter` (via `google_fonts`), graisse `700`–`800` avec chasse légèrement resserrée (`letterSpacing: -0.5` à `-0.8`) pour l'affichage de la marque **DailyStack**.
- **Blocs de code & Schémas** : Police à chasse fixe (`JetBrains Mono` / monospace système) garantissant l'alignement des extraits Java, YAML, SQL et schémas ASCII.

---

## 5. Déclinaisons Techniques dans le Projet

- **Widget Vectoriel Flutter** : `AppLogo` dans `lib/core/widgets/ui.dart` (`CustomPainter` vectoriel net à toutes les tailles : `40px`, `46px`, `52px`, `64px`, `88px`).
- **Master Asset** : `assets/images/app_logo.png` (`1024×1024 px`).
- **Android** : `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`.
- **iOS** : `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png` (15 tailles normalisées, opaques).
- **Web / PWA** : `web/favicon.png`, `web/icons/Icon-192.png`, `web/icons/Icon-512.png`, `web/icons/Icon-maskable-192.png`, `web/icons/Icon-maskable-512.png`, `web/manifest.json` et `web/index.html`.
