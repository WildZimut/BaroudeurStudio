# Génération du livre (ODP) — BaroudeurStudio

> Dernière mise à jour : 2026-07-20
> Remplace l'ancien guide « Export ODP » qui décrivait la génération à partir
> d'un modèle binaire (`assets/templates/template_baroudeurstudio.odp`).

---

## 1. Principe : plus de modèle binaire

Le livre n'est plus produit en clonant des pages d'un `.odp` de référence et
en remplaçant des `{{PLACEHOLDERS}}`. Chaque page est calculée puis écrite en
ODF par le code.

```
Trek + jours + photos (SQLite)
        │
        ▼
BookExportService        lecture, images, orchestration      lib/services/book/book_export_service.dart
        │
        ▼  TrekBook (contenu)
BookLayout               géométrie des pages                 lib/services/book/book_layout.dart
        │
        ▼  List<BookSlide> (boîtes positionnées en cm)
OdfWriter                content.xml, styles.xml, meta, manifest
        │
        ▼  OdfDocument
OdfPackage               archive ZIP conforme (mimetype non compressé)
        │
        ▼
Documents/<titre>.odp
```

Conséquences directes :

- plus de couplage à la position des pages d'un fichier binaire ;
- la mise en page est testable sans ouvrir LibreOffice ;
- la géométrie garantit qu'aucune boîte ne sort de la page ;
- ajouter une variante (2 photos par page, sommaire, profil altimétrique)
  revient à écrire du calcul, sans éditer un binaire dans Git.

## 2. Les quatre couches

| Couche | Fichier | Rôle | Dépendances |
|---|---|---|---|
| Modèle | `book_model.dart` | `TrekBook`, `BookChapter`, `BookPhoto`, `BookImageAsset`, `BookFormat`, `OdpImageSettings` | aucune |
| Pages | `book_slide.dart` | `BookSlide`, `BookBox` (`BookText`, `BookImage`, `BookRule`), `BookRect` en cm | aucune |
| Thème | `book_theme.dart` | `BookTheme` : format, police, couleurs, styles de paragraphe | aucune |
| Mise en page | `book_layout.dart` | `BookLayout.build()` et `BookLayout.fitImage()` | modèle + pages + thème |
| Écriture ODF | `odf_writer.dart` | `OdfWriter.build()` et `OdfPackage` | `archive` |
| Orchestration | `book_export_service.dart` | base de données, images, progression, écriture du fichier | Flutter (`compute`), `image`, `intl` |

La mise en page et l'écriture ODF n'importent ni Flutter ni `dart:io` : elles
sont testables en pur Dart.

## 3. Invariants à respecter

1. **Aucune boîte hors page.** Toute boîte produite par `BookLayout` doit
   rester dans le rectangle `(0,0) → (largeur, hauteur)` du format. Le test
   `test/book_layout_test.dart` vérifie une matrice de ratios d'images.
2. **Ratio d'image conservé.** `BookLayout.fitImage()` fait un `contain` :
   l'image est agrandie jusqu'à toucher sa zone, puis plafonnée par
   `maxWidthCm` / `maxHeightCm`, puis recentrée. Elle ne peut jamais déborder.
3. **Pas de doublon de contenu.** Le résumé du jour n'apparaît que sur la page
   de chapitre ; la photo de couverture du jour n'est pas republiée comme page
   photo ; les légendes ne sont écrites qu'une fois.
4. **Numérotation visible.** Les numéros sont des zones de texte
   (`BookTextStyle.pageNumber`) et non des champs de bas de page : ils
   s'impriment et se voient dans tous les lecteurs.
5. **XML valide.** Tout texte passe par `OdfWriter.escape()` ; les sauts de
   ligne deviennent des `<text:p>`, les espaces multiples des `<text:s>`, les
   tabulations des `<text:tab/>`.
6. **Archive conforme ODF.** `mimetype` est le premier fichier et n'est pas
   compressé ; `META-INF/manifest.xml` déclare tous les fichiers, images
   comprises, avec leur type MIME réel.

## 4. Structure ODF produite

```
mimetype                     application/vnd.oasis.opendocument.presentation (stocké)
META-INF/manifest.xml        déclare content/styles/meta + chaque Pictures/...
content.xml                  styles automatiques (grText, grImage, grRule, dp1) + draw:page
styles.xml                   police, styles de paragraphe, page-layout A4, master-page
meta.xml                     titre, créateur, dates
Pictures/jour_<j>_photo_<n>.<ext>
```

Chaque page est un `<draw:page draw:name="…" draw:master-page-name="Standard">`
contenant des `draw:frame` (texte, image) et des `draw:rect` (filets).

## 5. Espaces de noms

`content.xml` et `styles.xml` déclarent les préfixes utilisés : `office`,
`style`, `text`, `draw`, `fo`, `xlink`, `dc`, `meta`, `number`,
`presentation`, `svg`. Tout préfixe ajouté doit être déclaré dans
`OdfWriter._namespaces`, sinon LibreOffice refuse le fichier. Le test
`test/odf_writer_test.dart` vérifie que chaque préfixe employé est déclaré.

## 6. Images

- Redimensionnement à 1800 px sur le plus grand côté (`maxImagePixelSize`),
  encodage JPEG avec `AppConfig.imageCompressionQuality`.
- Décodage, redimensionnement et encodage se font **une seule fois**, dans un
  isolate, par lots de 4 photos : l'interface reste fluide et la mémoire reste
  bornée.
- Les dimensions d'origine sont renvoyées par le même passage, ce qui évite un
  second décodage pour connaître le ratio.
- Une image indécodable (HEIC d'origine, fichier exotique) est archivée telle
  quelle avec son type MIME réel, détecté par signature binaire. LibreOffice
  peut ne pas l'afficher : convertir le HEIC à l'import reste à faire (voir
  `media_storage_service.dart`).

## 7. Ajouter une mise en page

1. Construire les boîtes dans `BookLayout` (`BookText`, `BookImage`,
   `BookRule`) en partant de `theme.format` : marges et zone de contenu.
2. Ne jamais positionner une boîte hors de `(0,0) → (w,h)`.
3. Ajouter un test dans `test/book_layout_test.dart` : nombre de pages,
   contenus présents une seule fois, boîtes contenues dans la page.
4. Si un nouveau style de texte est nécessaire, l'ajouter à
   `BookTextStyle` **et** à `BookTheme.classic.styles` (le writer échoue
   volontairement si un style est absent du thème).

## 8. Vérifications

```bash
flutter analyze --no-fatal-infos
flutter test
```

Contrôle manuel d'un fichier généré :

```bash
unzip -l livre.odp            # mimetype en tête
unzip -p livre.odp mimetype   # doit être présent et non compressé
```

## 9. Historique

| Date | Modification |
|---|---|
| 2026-07-20 | Génération sans modèle : `BookLayout` + `OdfWriter`, suppression du `.odp` de référence |
| 2026-07-20 | Correctifs : page « Vol. xx », préambule vide, photo de couverture dupliquée, résumé dupliqué, date manquante, images débordantes, numéros de page invisibles, type MIME des images |
