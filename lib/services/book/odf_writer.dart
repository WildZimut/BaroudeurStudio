import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'book_model.dart';
import 'book_slide.dart';
import 'book_theme.dart';

/// Métadonnées du document généré.
class OdfMeta {
  final String title;
  final String creator;
  final String generator;
  final DateTime date;

  const OdfMeta({
    required this.title,
    required this.date,
    this.creator = 'BaroudeurStudio',
    this.generator = 'BaroudeurStudio',
  });
}

/// Parties XML d'un document ODP complet, prêtes à être archivées.
class OdfDocument {
  final String contentXml;
  final String stylesXml;
  final String metaXml;
  final String manifestXml;

  const OdfDocument({
    required this.contentXml,
    required this.stylesXml,
    required this.metaXml,
    required this.manifestXml,
  });

  static const String mimetype =
      'application/vnd.oasis.opendocument.presentation';

  static const String version = '1.2';
}

/// Écrit un document ODF Presentation à partir de pages et d'un thème.
///
/// Toutes les pages sont produites par le code : aucun modèle binaire n'est
/// requis, et la géométrie vient uniquement de [BookSlide].
class OdfWriter {
  static const String graphicStyleText = 'grText';
  static const String graphicStyleImage = 'grImage';
  static const String graphicStyleRule = 'grRule';
  static const String drawingPageStyle = 'dp1';
  static const String pageLayoutName = 'PM1';
  static const String masterPageName = 'Standard';

  static const String _namespaces =
      'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
      'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" '
      'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
      'xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0" '
      'xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" '
      'xmlns:xlink="http://www.w3.org/1999/xlink" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:meta="urn:oasis:names:tc:opendocument:xmlns:meta:1.0" '
      'xmlns:number="urn:oasis:names:tc:opendocument:xmlns:datastyle:1.0" '
      'xmlns:presentation="urn:oasis:names:tc:opendocument:xmlns:presentation:1.0" '
      'xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"';

  static const String _header =
      '<?xml version="1.0" encoding="UTF-8"?>\n';

  static OdfDocument build({
    required List<BookSlide> slides,
    required BookTheme theme,
    required List<BookImageAsset> images,
    required OdfMeta meta,
  }) {
    return OdfDocument(
      contentXml: _contentXml(slides, theme),
      stylesXml: _stylesXml(theme),
      metaXml: _metaXml(meta),
      manifestXml: _manifestXml(images),
    );
  }

  static String escape(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _cm(double value) => '${value.toStringAsFixed(3)}cm';

  static String _alignValue(BookTextAlign align) {
    switch (align) {
      case BookTextAlign.left:
        return 'start';
      case BookTextAlign.center:
        return 'center';
      case BookTextAlign.right:
        return 'end';
      case BookTextAlign.justify:
        return 'justify';
    }
  }

  static String _contentXml(List<BookSlide> slides, BookTheme theme) {
    final buffer = StringBuffer();
    buffer.write(_header);
    buffer.write('<office:document-content $_namespaces '
        'office:version="${OdfDocument.version}">');
    buffer.write('<office:automatic-styles>');
    buffer.write('<style:style style:name="$graphicStyleText" '
        'style:family="graphic">'
        '<style:graphic-properties draw:stroke="none" draw:fill="none" '
        'draw:auto-grow-height="false" draw:auto-grow-width="false" '
        'draw:textarea-vertical-align="top" '
        'draw:textarea-horizontal-align="left" fo:padding="0cm"/>'
        '<style:paragraph-properties style:writing-mode="lr-tb"/>'
        '</style:style>');
    buffer.write('<style:style style:name="$graphicStyleImage" '
        'style:family="graphic">'
        '<style:graphic-properties draw:stroke="none" draw:fill="none" '
        'draw:auto-grow-height="false" draw:auto-grow-width="false"/>'
        '<style:paragraph-properties style:writing-mode="lr-tb"/>'
        '</style:style>');
    buffer.write('<style:style style:name="$graphicStyleRule" '
        'style:family="graphic">'
        '<style:graphic-properties draw:stroke="none" draw:fill="solid" '
        'draw:fill-color="${theme.ruleColor}" '
        'draw:auto-grow-height="false" draw:auto-grow-width="false"/>'
        '<style:paragraph-properties style:writing-mode="lr-tb"/>'
        '</style:style>');
    buffer.write('<style:style style:name="$drawingPageStyle" '
        'style:family="drawing-page">'
        '<style:drawing-page-properties '
        'presentation:background-visible="true" '
        'presentation:background-objects-visible="true" '
        'presentation:display-footer="false" '
        'presentation:display-page-number="false" '
        'presentation:display-date-time="false" '
        'draw:fill="solid" draw:fill-color="${theme.backgroundColor}"/>'
        '</style:style>');
    buffer.write('</office:automatic-styles>');
    buffer.write('<office:body><office:presentation>');
    for (final slide in slides) {
      buffer.write(_page(slide, theme));
    }
    buffer.write('</office:presentation></office:body>');
    buffer.write('</office:document-content>');
    return buffer.toString();
  }

  static String _page(BookSlide slide, BookTheme theme) {
    final buffer = StringBuffer();
    buffer.write('<draw:page draw:name="${escape(slide.name)}" '
        'draw:style-name="$drawingPageStyle" '
        'draw:master-page-name="$masterPageName">');
    for (final box in slide.boxes) {
      if (box is BookText) {
        buffer.write(_textFrame(box, theme));
      } else if (box is BookImage) {
        buffer.write(_imageFrame(box));
      } else if (box is BookRule) {
        buffer.write(_ruleFrame(box));
      }
    }
    buffer.write('</draw:page>');
    return buffer.toString();
  }

  static String _frameGeometry(BookRect rect) {
    return 'svg:x="${_cm(rect.xCm)}" svg:y="${_cm(rect.yCm)}" '
        'svg:width="${_cm(rect.widthCm)}" svg:height="${_cm(rect.heightCm)}"';
  }

  static String _textFrame(BookText box, BookTheme theme) {
    final spec = theme.spec(box.style);
    return '<draw:frame draw:style-name="$graphicStyleText" '
        'draw:text-style-name="${spec.name}" draw:layer="layout" '
        '${_frameGeometry(box.rect)}>'
        '<draw:text-box>${_paragraphs(box.text, spec.name)}</draw:text-box>'
        '</draw:frame>';
  }

  static String _imageFrame(BookImage box) {
    return '<draw:frame draw:style-name="$graphicStyleImage" '
        'draw:layer="layout" ${_frameGeometry(box.rect)}>'
        '<draw:image xlink:href="${escape(box.href)}" '
        'xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad" '
        'draw:mime-type="${escape(box.mimeType)}">'
        '<text:p/></draw:image></draw:frame>';
  }

  static String _ruleFrame(BookRule box) {
    return '<draw:rect draw:style-name="$graphicStyleRule" '
        'draw:layer="layout" ${_frameGeometry(box.rect)}>'
        '<text:p/></draw:rect>';
  }

  static String _paragraphs(String text, String styleName) {
    final normalized =
        text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    final buffer = StringBuffer();
    for (final line in normalized.split('\n')) {
      buffer.write('<text:p text:style-name="$styleName">');
      buffer.write(_inline(line));
      buffer.write('</text:p>');
    }
    return buffer.toString();
  }

  static String _inline(String line) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < line.length) {
      final char = line[i];
      if (char == '\t') {
        buffer.write('<text:tab/>');
        i++;
        continue;
      }
      if (char == ' ') {
        var spaces = 0;
        while (i < line.length && line[i] == ' ') {
          spaces++;
          i++;
        }
        if (spaces > 1) {
          buffer.write('<text:s text:c="$spaces"/>');
        } else {
          buffer.write(' ');
        }
        continue;
      }
      final start = i;
      while (i < line.length && line[i] != ' ' && line[i] != '\t') {
        i++;
      }
      buffer.write(escape(line.substring(start, i)));
    }
    return buffer.toString();
  }

  static String _stylesXml(BookTheme theme) {
    final buffer = StringBuffer();
    buffer.write(_header);
    buffer.write('<office:document-styles $_namespaces '
        'office:version="${OdfDocument.version}">');
    final fontName = escape(theme.fontFamily);
    buffer.write('<office:font-face-decls>');
    buffer.write('<style:font-face style:name="$fontName" '
        'svg:font-family="&apos;$fontName&apos;" '
        'style:font-family-generic="swiss" style:font-pitch="variable"/>');
    buffer.write('</office:font-face-decls>');
    buffer.write('<office:styles>');
    buffer.write('<style:default-style style:family="graphic">'
        '<style:graphic-properties draw:stroke="none" draw:fill="none"/>'
        '</style:default-style>');
    buffer.write('<style:default-style style:family="paragraph">'
        '<style:text-properties style:font-name="${escape(theme.fontFamily)}" '
        'fo:font-size="12pt"/></style:default-style>');
    for (final style in theme.styles.keys) {
      final spec = theme.spec(style);
      final weight = spec.bold ? 'bold' : 'normal';
      final fontStyle = spec.italic ? 'italic' : 'normal';
      final sizePt = spec.sizePt.toStringAsFixed(1);
      final align = _alignValue(spec.align);
      buffer.write('<style:style style:name="${spec.name}" '
          'style:family="paragraph">');
      buffer.write('<style:paragraph-properties '
          'fo:text-align="$align" '
          'fo:line-height="${spec.lineHeightPercent}%" '
          'fo:margin-top="0cm" fo:margin-bottom="0cm"/>');
      buffer.write('<style:text-properties '
          'style:font-name="$fontName" '
          'fo:font-size="${sizePt}pt" '
          'fo:font-weight="$weight" '
          'fo:font-style="$fontStyle" '
          'fo:color="${spec.color}"/>');
      buffer.write('</style:style>');
    }
    buffer.write('</office:styles>');
    buffer.write('<office:automatic-styles>');
    buffer.write('<style:page-layout style:name="$pageLayoutName">'
        '<style:page-layout-properties '
        'fo:page-width="${_cm(theme.format.widthCm)}" '
        'fo:page-height="${_cm(theme.format.heightCm)}" '
        'style:print-orientation="portrait" fo:margin="0cm"/>'
        '</style:page-layout>');
    buffer.write('</office:automatic-styles>');
    buffer.write('<office:master-styles>');
    buffer.write('<style:master-page style:name="$masterPageName" '
        'style:page-layout-name="$pageLayoutName"/>');
    buffer.write('</office:master-styles>');
    buffer.write('</office:document-styles>');
    return buffer.toString();
  }

  static String _metaXml(OdfMeta meta) {
    final iso = meta.date.toUtc().toIso8601String();
    final buffer = StringBuffer();
    buffer.write(_header);
    buffer.write('<office:document-meta $_namespaces '
        'office:version="${OdfDocument.version}">');
    buffer.write('<office:meta>');
    buffer.write('<meta:generator>${escape(meta.generator)}</meta:generator>');
    buffer.write('<dc:title>${escape(meta.title)}</dc:title>');
    buffer.write('<dc:creator>${escape(meta.creator)}</dc:creator>');
    buffer.write('<meta:creation-date>$iso</meta:creation-date>');
    buffer.write('<dc:date>$iso</dc:date>');
    buffer.write('</office:meta>');
    buffer.write('</office:document-meta>');
    return buffer.toString();
  }

  static String _manifestXml(List<BookImageAsset> images) {
    final buffer = StringBuffer();
    buffer.write(_header);
    buffer.write('<manifest:manifest '
        'xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" '
        'manifest:version="${OdfDocument.version}">');
    buffer.write('<manifest:file-entry manifest:full-path="/" '
        'manifest:version="${OdfDocument.version}" '
        'manifest:media-type="${OdfDocument.mimetype}"/>');
    buffer.write('<manifest:file-entry manifest:full-path="content.xml" '
        'manifest:media-type="text/xml"/>');
    buffer.write('<manifest:file-entry manifest:full-path="styles.xml" '
        'manifest:media-type="text/xml"/>');
    buffer.write('<manifest:file-entry manifest:full-path="meta.xml" '
        'manifest:media-type="text/xml"/>');
    for (final image in images) {
      buffer.write('<manifest:file-entry '
          'manifest:full-path="${escape(image.href)}" '
          'manifest:media-type="${escape(image.mimeType)}"/>');
    }
    buffer.write('</manifest:manifest>');
    return buffer.toString();
  }
}

/// Assemble l'archive ZIP du document ODP.
class OdfPackage {
  static Archive buildArchive({
    required OdfDocument document,
    required List<BookImageAsset> images,
  }) {
    final archive = Archive();

    final mimetypeData = Uint8List.fromList(utf8.encode(OdfDocument.mimetype));
    final mimetypeFile =
        ArchiveFile('mimetype', mimetypeData.length, mimetypeData);
    mimetypeFile.compress = false;
    archive.addFile(mimetypeFile);

    _addXml(archive, 'META-INF/manifest.xml', document.manifestXml);
    _addXml(archive, 'content.xml', document.contentXml);
    _addXml(archive, 'styles.xml', document.stylesXml);
    _addXml(archive, 'meta.xml', document.metaXml);

    for (final image in images) {
      archive.addFile(
        ArchiveFile(image.href, image.bytes.length, image.bytes),
      );
    }

    return archive;
  }

  static Uint8List encode(Archive archive) {
    final data = ZipEncoder().encode(archive);
    if (data == null) {
      throw StateError("Échec de l'encodage de l'archive ODP");
    }
    return Uint8List.fromList(data);
  }

  static void _addXml(Archive archive, String name, String xml) {
    final data = Uint8List.fromList(utf8.encode(xml));
    archive.addFile(ArchiveFile(name, data.length, data));
  }
}
