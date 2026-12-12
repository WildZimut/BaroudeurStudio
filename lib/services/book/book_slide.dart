/// Rectangles en centimètres, avec origine en haut à gauche de la page.
class BookRect {
  final double xCm;
  final double yCm;
  final double widthCm;
  final double heightCm;

  const BookRect({
    required this.xCm,
    required this.yCm,
    required this.widthCm,
    required this.heightCm,
  });

  double get rightCm => xCm + widthCm;

  double get bottomCm => yCm + heightCm;

  bool isInside(BookRect other, {double toleranceCm = 0.001}) {
    return xCm >= other.xCm - toleranceCm &&
        yCm >= other.yCm - toleranceCm &&
        rightCm <= other.rightCm + toleranceCm &&
        bottomCm <= other.bottomCm + toleranceCm;
  }

  static BookRect fromPage(double widthCm, double heightCm) {
    return BookRect(xCm: 0, yCm: 0, widthCm: widthCm, heightCm: heightCm);
  }
}

/// Styles de texte du livre, résolus par le thème.
enum BookTextStyle {
  coverKicker,
  coverTitle,
  coverSubtitle,
  coverPeriod,
  coverFooter,
  sectionTitle,
  pageTitle,
  pageSubtitle,
  pageDate,
  body,
  caption,
  pageNumber,
  endTitle,
}

/// Boîte positionnée sur une page du livre.
abstract class BookBox {
  final BookRect rect;

  const BookBox(this.rect);
}

/// Bloc de texte multiligne (chaque ligne du texte devient un paragraphe ODF).
class BookText extends BookBox {
  final String text;
  final BookTextStyle style;

  const BookText({
    required BookRect rect,
    required this.text,
    required this.style,
  }) : super(rect);
}

/// Image référencée par son chemin dans l'archive (`Pictures/...`).
class BookImage extends BookBox {
  final String href;
  final String mimeType;

  const BookImage({
    required BookRect rect,
    required this.href,
    required this.mimeType,
  }) : super(rect);
}

/// Filet horizontal plein, pour séparer des blocs.
class BookRule extends BookBox {
  const BookRule({required BookRect rect}) : super(rect);
}

/// Page du livre : une page de présentation ODF (`draw:page`).
class BookSlide {
  final String name;
  final List<BookBox> boxes;
  final bool numbered;

  const BookSlide({
    required this.name,
    required this.boxes,
    this.numbered = false,
  });

  BookSlide withBox(BookBox box) {
    return BookSlide(
      name: name,
      boxes: <BookBox>[...boxes, box],
      numbered: numbered,
    );
  }
}
