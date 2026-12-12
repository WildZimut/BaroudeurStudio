import 'book_model.dart';
import 'book_slide.dart';

/// Alignement horizontal d'un bloc de texte.
enum BookTextAlign { left, center, right, justify }

/// Description d'un style de paragraphe du livre.
class BookTextStyleSpec {
  final String name;
  final double sizePt;
  final bool bold;
  final bool italic;
  final String color;
  final BookTextAlign align;
  final int lineHeightPercent;

  const BookTextStyleSpec({
    required this.name,
    required this.sizePt,
    this.bold = false,
    this.italic = false,
    this.color = '#1F2A24',
    this.align = BookTextAlign.left,
    this.lineHeightPercent = 100,
  });
}

/// Thème complet du livre : format de page, police, couleurs et styles.
class BookTheme {
  final BookFormat format;
  final String fontFamily;
  final String ruleColor;
  final String backgroundColor;
  final Map<BookTextStyle, BookTextStyleSpec> styles;

  const BookTheme({
    required this.format,
    required this.fontFamily,
    required this.ruleColor,
    required this.backgroundColor,
    required this.styles,
  });

  BookTextStyleSpec spec(BookTextStyle style) {
    final spec = styles[style];
    if (spec == null) {
      throw StateError('Style de texte absent du thème: $style');
    }
    return spec;
  }

  static const BookTheme classic = BookTheme(
    format: BookFormat.a4Portrait,
    fontFamily: 'Liberation Sans',
    ruleColor: '#2E7D32',
    backgroundColor: '#FFFFFF',
    styles: <BookTextStyle, BookTextStyleSpec>{
      BookTextStyle.coverKicker: BookTextStyleSpec(
        name: 'BookCoverKicker',
        sizePt: 15,
        bold: true,
        color: '#2E7D32',
        align: BookTextAlign.center,
      ),
      BookTextStyle.coverTitle: BookTextStyleSpec(
        name: 'BookCoverTitle',
        sizePt: 34,
        bold: true,
        align: BookTextAlign.center,
        lineHeightPercent: 115,
      ),
      BookTextStyle.coverSubtitle: BookTextStyleSpec(
        name: 'BookCoverSubtitle',
        sizePt: 16,
        color: '#4A4A4A',
        align: BookTextAlign.center,
      ),
      BookTextStyle.coverPeriod: BookTextStyleSpec(
        name: 'BookCoverPeriod',
        sizePt: 12,
        color: '#6B6B6B',
        align: BookTextAlign.center,
      ),
      BookTextStyle.coverFooter: BookTextStyleSpec(
        name: 'BookCoverFooter',
        sizePt: 10,
        color: '#6B6B6B',
        align: BookTextAlign.center,
      ),
      BookTextStyle.sectionTitle: BookTextStyleSpec(
        name: 'BookSectionTitle',
        sizePt: 22,
        bold: true,
        align: BookTextAlign.left,
      ),
      BookTextStyle.pageTitle: BookTextStyleSpec(
        name: 'BookPageTitle',
        sizePt: 24,
        bold: true,
        align: BookTextAlign.left,
      ),
      BookTextStyle.pageSubtitle: BookTextStyleSpec(
        name: 'BookPageSubtitle',
        sizePt: 13,
        color: '#2E7D32',
        bold: true,
        align: BookTextAlign.left,
      ),
      BookTextStyle.pageDate: BookTextStyleSpec(
        name: 'BookPageDate',
        sizePt: 11,
        italic: true,
        color: '#6B6B6B',
        align: BookTextAlign.left,
      ),
      BookTextStyle.body: BookTextStyleSpec(
        name: 'BookBody',
        sizePt: 12,
        align: BookTextAlign.justify,
        lineHeightPercent: 145,
      ),
      BookTextStyle.caption: BookTextStyleSpec(
        name: 'BookCaption',
        sizePt: 10,
        italic: true,
        color: '#4A4A4A',
        align: BookTextAlign.center,
        lineHeightPercent: 130,
      ),
      BookTextStyle.pageNumber: BookTextStyleSpec(
        name: 'BookPageNumber',
        sizePt: 9,
        color: '#8A8A8A',
        align: BookTextAlign.right,
      ),
      BookTextStyle.endTitle: BookTextStyleSpec(
        name: 'BookEndTitle',
        sizePt: 28,
        bold: true,
        align: BookTextAlign.center,
      ),
    },
  );
}
