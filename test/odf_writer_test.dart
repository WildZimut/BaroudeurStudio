import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:les_baroudeurs/services/book/book_layout.dart';
import 'package:les_baroudeurs/services/book/book_model.dart';
import 'package:les_baroudeurs/services/book/book_slide.dart';
import 'package:les_baroudeurs/services/book/book_theme.dart';
import 'package:les_baroudeurs/services/book/odf_writer.dart';

const String _jpgHref = 'Pictures/jour_1_photo_1.jpg';
const String _pngHref = 'Pictures/jour_1_photo_2.png';

Uint8List _bytes(int seed) {
  return Uint8List.fromList(
    List<int>.generate(32, (index) => (index * seed) % 256),
  );
}

List<BookImageAsset> _assets() {
  return <BookImageAsset>[
    BookImageAsset(href: _jpgHref, mimeType: 'image/jpeg', bytes: _bytes(3)),
    BookImageAsset(href: _pngHref, mimeType: 'image/png', bytes: _bytes(7)),
  ];
}

TrekBook _book({String preambule = 'Préambule.\nDeuxième ligne.'}) {
  return TrekBook(
    title: 'Traversée & <baroudeurs>',
    subtitle: 'Bauges · France',
    periodLabel: 'du 1 au 3 juillet 2024',
    preambule: preambule,
    chapters: <BookChapter>[
      BookChapter(
        numeroJour: 1,
        dateLabel: 'lundi 1 juillet 2024',
        fromToLabel: 'Col A → Col B',
        summary: 'Résumé avec des "guillemets" et l\'été.',
        cover: const BookPhoto(
          href: _jpgHref,
          mimeType: 'image/jpeg',
          dimensions: ImageDimensions(1600, 1200),
        ),
        photos: const <BookPhoto>[
          BookPhoto(
            href: _pngHref,
            mimeType: 'image/png',
            dimensions: ImageDimensions(1200, 1600),
            caption: 'Le refuge',
          ),
        ],
      ),
    ],
  );
}

List<BookSlide> _slides({String preambule = 'Préambule.\nDeuxième ligne.'}) {
  return BookLayout.build(_book(preambule: preambule));
}

OdfDocument _document({
  List<BookSlide>? slides,
  List<BookImageAsset>? images,
  String title = 'Traversée & <baroudeurs>',
}) {
  return OdfWriter.build(
    slides: slides ?? _slides(),
    theme: BookTheme.classic,
    images: images ?? _assets(),
    meta: OdfMeta(title: title, date: DateTime.utc(2024, 7, 20)),
  );
}

int _findTagEnd(String xml, int from) {
  var quote = '';
  for (var i = from + 1; i < xml.length; i++) {
    final char = xml[i];
    if (quote.isNotEmpty) {
      if (char == quote) {
        quote = '';
      }
      continue;
    }
    if (char == '"' || char == "'") {
      quote = char;
      continue;
    }
    if (char == '>') {
      return i;
    }
  }
  return -1;
}

String _tagName(String tag) {
  final space = tag.indexOf(RegExp(r'\s'));
  return space < 0 ? tag : tag.substring(0, space);
}

void _expectWellFormed(String xml, String label) {
  final stack = <String>[];
  var i = 0;
  while (i < xml.length) {
    final lt = xml.indexOf('<', i);
    if (lt < 0) break;
    if (xml.startsWith('<?', lt)) {
      final end = xml.indexOf('?>', lt);
      expect(end, greaterThan(lt), reason: '$label : instruction non fermée');
      i = end + 2;
      continue;
    }
    if (xml.startsWith('<!--', lt)) {
      final end = xml.indexOf('-->', lt);
      expect(end, greaterThan(lt), reason: '$label : commentaire non fermé');
      i = end + 3;
      continue;
    }
    final gt = _findTagEnd(xml, lt);
    expect(gt, greaterThan(lt), reason: '$label : balise non terminée');
    final tag = xml.substring(lt + 1, gt).trim();
    if (tag.startsWith('/')) {
      final name = tag.substring(1).trim();
      expect(stack, isNotEmpty, reason: '$label : fermeture $name sans ouverture');
      expect(stack.removeLast(), name, reason: '$label : fermeture $name inattendue');
    } else if (!tag.endsWith('/')) {
      stack.add(_tagName(tag));
    }
    i = gt + 1;
  }
  expect(stack, isEmpty, reason: '$label : balises non fermées $stack');
}

void _expectEscaped(String xml, String label) {
  final badAmpersand = RegExp(r'&(?!(amp|lt|gt|quot|apos|#\d+);)');
  expect(badAmpersand.hasMatch(xml), isFalse, reason: '$label : & non échappé');
  expect(xml.contains('{{'), isFalse, reason: '$label : placeholder résiduel');
}

void _expectNamespacesDeclared(String xml, String label) {
  final declared = RegExp(r'xmlns:([A-Za-z0-9]+)="')
      .allMatches(xml)
      .map((match) => match.group(1)!)
      .toSet();
  final usedInTags = RegExp(r'<([A-Za-z0-9]+):')
      .allMatches(xml)
      .map((match) => match.group(1)!)
      .toSet();
  final usedInAttributes = RegExp(r'\s([A-Za-z0-9]+):[A-Za-z0-9-]+="')
      .allMatches(xml)
      .map((match) => match.group(1)!)
      .where((prefix) => prefix != 'xmlns')
      .toSet();

  for (final prefix in <String>[...usedInTags, ...usedInAttributes]) {
    expect(declared, contains(prefix), reason: '$label : $prefix non déclaré');
  }
}

void main() {
  group('XML généré', () {
    test('les quatre parties sont bien formées', () {
      final document = _document();
      _expectWellFormed(document.contentXml, 'content.xml');
      _expectWellFormed(document.stylesXml, 'styles.xml');
      _expectWellFormed(document.metaXml, 'meta.xml');
      _expectWellFormed(document.manifestXml, 'manifest.xml');
    });

    test('aucun caractère à échapper ne fuit et aucun placeholder ne reste', () {
      final document = _document();
      _expectEscaped(document.contentXml, 'content.xml');
      _expectEscaped(document.stylesXml, 'styles.xml');
      _expectEscaped(document.metaXml, 'meta.xml');
      _expectEscaped(document.manifestXml, 'manifest.xml');
    });

    test('tous les préfixes utilisés sont déclarés', () {
      final document = _document();
      _expectNamespacesDeclared(document.contentXml, 'content.xml');
      _expectNamespacesDeclared(document.stylesXml, 'styles.xml');
      _expectNamespacesDeclared(document.metaXml, 'meta.xml');
      _expectNamespacesDeclared(document.manifestXml, 'manifest.xml');
    });

    test('le texte est échappé', () {
      final document = _document();
      expect(
        document.contentXml,
        contains('Traversée &amp; &lt;baroudeurs&gt;'),
      );
    });

    test('les sauts de ligne deviennent des paragraphes', () {
      final document = _document();
      expect(
        document.contentXml,
        contains('Préambule.</text:p><text:p'),
      );
      expect(document.contentXml, contains('Deuxième ligne.'));
    });

    test('les espaces multiples et les tabulations sont conservés', () {
      final slide = BookSlide(
        name: 'test',
        boxes: <BookBox>[
          const BookText(
            rect: BookRect(xCm: 1, yCm: 1, widthCm: 10, heightCm: 2),
            text: 'un  deux\ttrois',
            style: BookTextStyle.body,
          ),
        ],
      );
      final document = _document(slides: <BookSlide>[slide]);
      expect(document.contentXml, contains('un<text:s text:c="2"/>deux'));
      expect(document.contentXml, contains('deux<text:tab/>trois'));
    });

    test('une page par slide, avec des noms uniques', () {
      final slides = _slides();
      final document = _document(slides: slides);

      final pages =
          RegExp(r'<draw:page\s').allMatches(document.contentXml).length;
      expect(pages, slides.length);

      for (final slide in slides) {
        expect(document.contentXml, contains('draw:name="${slide.name}"'));
      }
    });
  });

  group('Manifeste et métadonnées', () {
    test('le manifeste décrit les images et leur type', () {
      final document = _document();
      expect(
        document.manifestXml,
        contains('manifest:full-path="$_jpgHref" manifest:media-type="image/jpeg"'),
      );
      expect(
        document.manifestXml,
        contains('manifest:full-path="$_pngHref" manifest:media-type="image/png"'),
      );
      expect(document.manifestXml, contains(OdfDocument.mimetype));
    });

    test('chaque image du contenu est déclarée dans le manifeste', () {
      final document = _document();
      final hrefs = RegExp(r'xlink:href="([^"]+)"')
          .allMatches(document.contentXml)
          .map((match) => match.group(1)!)
          .toSet();

      expect(hrefs, isNotEmpty);
      for (final href in hrefs) {
        expect(
          document.manifestXml,
          contains('manifest:full-path="$href"'),
          reason: '$href absent du manifeste',
        );
      }
    });

    test('le titre est écrit dans meta.xml', () {
      final document = _document();
      expect(
        document.metaXml,
        contains('<dc:title>Traversée &amp; &lt;baroudeurs&gt;</dc:title>'),
      );
      expect(
        document.metaXml,
        contains('<dc:date>2024-07-20T00:00:00.000Z</dc:date>'),
      );
    });
  });

  group('Archive ODP', () {
    test('mimetype en premier et non compressé, puis les parties XML', () {
      final document = _document();
      final archive =
          OdfPackage.buildArchive(document: document, images: _assets());

      expect(archive.first.name, 'mimetype');
      expect(archive.first.compress, isFalse);

      final names = archive.files.map((file) => file.name).toList();
      expect(names, contains('META-INF/manifest.xml'));
      expect(names, contains('content.xml'));
      expect(names, contains('styles.xml'));
      expect(names, contains('meta.xml'));
      expect(names, contains(_jpgHref));
      expect(names, contains(_pngHref));
    });

    test('le fichier écrit sur disque se relit et reste conforme', () async {
      final directory = await Directory.systemTemp.createTemp('odf_writer_test');
      try {
        final document = _document();
        final data = OdfPackage.encode(
          OdfPackage.buildArchive(document: document, images: _assets()),
        );
        final file = File('${directory.path}/livre.odp');
        await file.writeAsBytes(data);

        final archive = ZipDecoder().decodeBytes(await file.readAsBytes());
        expect(archive.files.first.name, 'mimetype');
        expect(archive.files.first.compress, isFalse);
        expect(
          utf8.decode(archive.files.first.content as List<int>),
          OdfDocument.mimetype,
        );

        final content =
            archive.files.firstWhere((f) => f.name == 'content.xml').content;
        final contentXml = utf8.decode(content as List<int>);
        _expectWellFormed(contentXml, 'content.xml relu');
        expect(contentXml, contains('draw:master-page-name="Standard"'));
        expect(
          utf8.decode(
            archive.files.firstWhere((f) => f.name == 'styles.xml').content
                as List<int>,
          ),
          contains('fo:page-width="21.000cm"'),
        );
      } finally {
        await directory.delete(recursive: true);
      }
    });
  });
}
