import 'package:flutter_test/flutter_test.dart';

import 'package:les_baroudeurs/services/book/book_layout.dart';
import 'package:les_baroudeurs/services/book/book_model.dart';
import 'package:les_baroudeurs/services/book/book_slide.dart';
import 'package:les_baroudeurs/services/book/book_theme.dart';

BookPhoto _photo(
  String href, {
  int width = 1600,
  int height = 1200,
  String caption = '',
}) {
  return BookPhoto(
    href: href,
    mimeType: 'image/jpeg',
    dimensions: ImageDimensions(width, height),
    caption: caption,
  );
}

BookChapter _chapter({
  int numeroJour = 1,
  String summary = 'Résumé du jour.',
  BookPhoto? cover,
  List<BookPhoto> photos = const <BookPhoto>[],
}) {
  return BookChapter(
    numeroJour: numeroJour,
    dateLabel: 'lundi 1 juillet 2024',
    fromToLabel: 'Col A → Col B',
    summary: summary,
    cover: cover,
    photos: photos,
  );
}

TrekBook _book({List<BookChapter> chapters = const <BookChapter>[], String preambule = ''}) {
  return TrekBook(
    title: 'Traversée des Bauges',
    subtitle: 'Bauges · France',
    periodLabel: 'du 1 au 3 juillet 2024',
    preambule: preambule,
    chapters: chapters,
  );
}

int _countTexts(List<BookSlide> slides, String needle) {
  var count = 0;
  for (final slide in slides) {
    for (final box in slide.boxes) {
      if (box is BookText && box.text.contains(needle)) {
        count++;
      }
    }
  }
  return count;
}

List<BookImage> _images(List<BookSlide> slides) {
  final images = <BookImage>[];
  for (final slide in slides) {
    for (final box in slide.boxes) {
      if (box is BookImage) {
        images.add(box);
      }
    }
  }
  return images;
}

void main() {
  final format = BookTheme.classic.format;
  final page = BookRect.fromPage(format.widthCm, format.heightCm);

  group('Structure du livre', () {
    test('couverture, chapitre, page photo puis page de fin', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(photos: <BookPhoto>[_photo('Pictures/jour_1_photo_1.jpg')]),
      ]));

      expect(slides.map((s) => s.name).toList(), <String>[
        'couverture',
        'chapitre_1',
        'jour_1_photo_1',
        'fin',
      ]);
    });

    test('la page préambule n\'existe que si le préambule est renseigné', () {
      final sans = BookLayout.build(_book());
      expect(sans.map((s) => s.name), isNot(contains('preambule')));

      final avec = BookLayout.build(_book(preambule: 'Un mot avant de partir.'));
      expect(avec.map((s) => s.name), contains('preambule'));
      expect(_countTexts(avec, 'Un mot avant de partir.'), 1);
    });

    test('un jour sans photo garde sa page de chapitre', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(summary: 'Journée de repos.', photos: const <BookPhoto>[]),
      ]));

      expect(slides.map((s) => s.name).toList(), <String>[
        'couverture',
        'chapitre_1',
        'fin',
      ]);
      expect(_images(slides), isEmpty);
      expect(_countTexts(slides, 'Journée de repos.'), 1);
    });

    test('la photo de couverture du jour n\'est pas publiée deux fois', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(
          cover: _photo('Pictures/jour_1_photo_1.jpg'),
          photos: <BookPhoto>[
            _photo('Pictures/jour_1_photo_2.jpg'),
            _photo('Pictures/jour_1_photo_3.jpg'),
          ],
        ),
      ]));

      expect(slides.map((s) => s.name).toList(), <String>[
        'couverture',
        'chapitre_1',
        'jour_1_photo_1',
        'jour_1_photo_2',
        'fin',
      ]);

      final hrefs = _images(slides).map((i) => i.href).toList();
      expect(hrefs, <String>[
        'Pictures/jour_1_photo_1.jpg',
        'Pictures/jour_1_photo_2.jpg',
        'Pictures/jour_1_photo_3.jpg',
      ]);
    });

    test('le résumé du jour apparaît une seule fois, la légende une seule fois', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(
          summary: 'Beau temps sur la crête.',
          photos: <BookPhoto>[
            _photo('Pictures/jour_1_photo_1.jpg', caption: 'Le refuge'),
            _photo('Pictures/jour_1_photo_2.jpg'),
          ],
        ),
      ]));

      expect(_countTexts(slides, 'Beau temps sur la crête.'), 1);
      expect(_countTexts(slides, 'Le refuge'), 1);
    });
  });

  group('Géométrie des pages', () {
    test('aucune boîte ne sort de la page, quel que soit le ratio', () {
      final ratios = <List<int>>[
        <int>[4000, 1000],
        <int>[1600, 900],
        <int>[1600, 1200],
        <int>[1000, 1000],
        <int>[1200, 1600],
        <int>[1080, 1920],
        <int>[900, 2000],
        <int>[400, 3000],
      ];

      for (final ratio in ratios) {
        final slides = BookLayout.build(_book(
          preambule: 'Préambule suffisamment long pour tenir sur la page.',
          chapters: <BookChapter>[
            _chapter(
              cover: _photo('Pictures/jour_1_photo_1.jpg',
                  width: ratio[0], height: ratio[1]),
              photos: <BookPhoto>[
                _photo('Pictures/jour_1_photo_2.jpg',
                    width: ratio[0], height: ratio[1], caption: 'Légende'),
              ],
            ),
          ],
        ));

        for (final slide in slides) {
          for (final box in slide.boxes) {
            expect(
              box.rect.isInside(page),
              isTrue,
              reason: 'ratio $ratio : ${slide.name} sort de la page '
                  '(${box.rect.xCm},${box.rect.yCm} '
                  '${box.rect.widthCm}x${box.rect.heightCm})',
            );
          }
        }
      }
    });

    test('le ratio de la photo est conservé', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(photos: <BookPhoto>[
          _photo('Pictures/jour_1_photo_1.jpg', width: 1080, height: 1920),
        ]),
      ]));

      final image = _images(slides).single;
      expect(
        image.rect.widthCm / image.rect.heightCm,
        closeTo(1080 / 1920, 0.001),
      );
    });

    test('la photo paysage est centrée horizontalement dans sa zone', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(photos: <BookPhoto>[
          _photo('Pictures/jour_1_photo_1.jpg', width: 1600, height: 1000),
        ]),
      ]));

      final image = _images(slides).single;
      final margeGauche = image.rect.xCm - format.marginLeftCm;
      final margeDroite = format.widthCm - format.marginRightCm - image.rect.rightCm;
      expect(margeGauche, closeTo(margeDroite, 0.001));
    });

    test('fitImage respecte la zone, les plafonds et le ratio', () {
      const zone = BookRect(xCm: 2, yCm: 3, widthCm: 17, heightCm: 24);

      final plain = BookLayout.fitImage(zone, 0.5, OdpImageSettings.defaults);
      expect(plain.isInside(zone), isTrue);
      expect(plain.widthCm / plain.heightCm, closeTo(0.5, 0.001));

      const smallCaps = OdpImageSettings(maxWidthCm: 6.0, maxHeightCm: 4.0);
      final capped = BookLayout.fitImage(zone, 1.0, smallCaps);
      expect(capped.widthCm, lessThanOrEqualTo(6.0));
      expect(capped.heightCm, lessThanOrEqualTo(4.0));
      expect(capped.widthCm / capped.heightCm, closeTo(1.0, 0.001));

      const hugeCaps = OdpImageSettings(maxWidthCm: 100.0, maxHeightCm: 100.0);
      final clamped = BookLayout.fitImage(zone, 2.0, hugeCaps);
      expect(clamped.isInside(zone), isTrue);
      expect(clamped.rightCm, closeTo(zone.rightCm, 0.001));
    });

    test('un ratio absent retombe sur un carré sans déborder', () {
      const zone = BookRect(xCm: 1, yCm: 1, widthCm: 10, heightCm: 10);
      final rect = BookLayout.fitImage(zone, 0, OdpImageSettings.defaults);
      expect(rect.isInside(zone), isTrue);
      expect(rect.widthCm, closeTo(10, 0.001));
    });
  });

  group('Numérotation', () {
    test('les pages de contenu sont numérotées, pas la couverture', () {
      final slides = BookLayout.build(_book(
        preambule: 'Préambule.',
        chapters: <BookChapter>[
          _chapter(photos: <BookPhoto>[_photo('Pictures/jour_1_photo_1.jpg')]),
        ],
      ));

      final total = slides.length;
      for (var i = 0; i < slides.length; i++) {
        final slide = slides[i];
        final numeros = slide.boxes
            .whereType<BookText>()
            .where((t) => t.style == BookTextStyle.pageNumber)
            .toList();
        if (slide.name == 'couverture' || slide.name == 'fin') {
          expect(numeros, isEmpty);
        } else {
          expect(numeros, hasLength(1), reason: 'page ${slide.name}');
          expect(numeros.single.text, '${i + 1} / $total');
        }
      }
    });
  });

  group('Contenu des pages', () {
    test('le chapitre porte le numéro du jour, le trajet et la date', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(numeroJour: 4),
      ]));

      expect(_countTexts(slides, 'Jour 4'), 1);
      expect(_countTexts(slides, 'Col A → Col B'), 1);
      expect(_countTexts(slides, 'lundi 1 juillet 2024'), 1);
    });

    test('la couverture porte le titre et le sous-titre du trek', () {
      final slides = BookLayout.build(_book());
      final cover = slides.first;

      expect(_countTexts(<BookSlide>[cover], 'Traversée des Bauges'), 1);
      expect(_countTexts(<BookSlide>[cover], 'Bauges · France'), 1);
      expect(_countTexts(<BookSlide>[cover], 'du 1 au 3 juillet 2024'), 1);
      expect(_countTexts(<BookSlide>[cover], 'Vol. xx'), 0);
    });

    test('les noms de pages sont uniques', () {
      final slides = BookLayout.build(_book(chapters: <BookChapter>[
        _chapter(photos: <BookPhoto>[
          _photo('Pictures/jour_1_photo_1.jpg'),
          _photo('Pictures/jour_1_photo_2.jpg'),
        ]),
        _chapter(numeroJour: 2, photos: <BookPhoto>[
          _photo('Pictures/jour_2_photo_1.jpg'),
        ]),
      ]));

      final names = slides.map((s) => s.name).toList();
      expect(names.toSet().length, names.length);
    });
  });
}
