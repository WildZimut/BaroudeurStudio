import 'book_model.dart';
import 'book_slide.dart';
import 'book_theme.dart';

/// Mise en page du livre : transforme un [TrekBook] en pages positionnées.
///
/// Le calcul est purement arithmétique (aucune IO, aucune dépendance à
/// Flutter), ce qui permet de le tester page par page et de garantir
/// qu'aucune boîte ne sort de la page.
class BookLayout {
  static const double _ruleHeightCm = 0.08;
  static const double _summaryHeightCm = 6.0;

  static List<BookSlide> build(
    TrekBook book, {
    BookTheme theme = BookTheme.classic,
    OdpImageSettings imageSettings = OdpImageSettings.defaults,
  }) {
    final slides = <BookSlide>[];

    slides.add(_cover(book, theme));

    if (book.hasPreambule) {
      slides.add(_preambule(book, theme));
    }

    for (var i = 0; i < book.chapters.length; i++) {
      final chapter = book.chapters[i];
      slides.add(_chapterIntro(chapter, theme, imageSettings, chapterIndex: i + 1));
      for (var p = 0; p < chapter.photos.length; p++) {
        slides.add(_photoPage(
          chapter.photos[p],
          theme,
          imageSettings,
          slideName: 'jour_${i + 1}_photo_${p + 1}',
        ));
      }
    }

    slides.add(_endPage(book, theme));

    return _withPageNumbers(slides, theme);
  }

  /// Zone occupée par une image : proportion conservée, centrée, jamais
  /// débordante, et plafonnée par les réglages utilisateur.
  static BookRect fitImage(
    BookRect zone,
    double ratio,
    OdpImageSettings settings,
  ) {
    final safeRatio = ratio > 0 ? ratio : 1.0;
    final zoneWidth = zone.widthCm > 0 ? zone.widthCm : 0.01;
    final zoneHeight = zone.heightCm > 0 ? zone.heightCm : 0.01;

    var widthCm = zoneWidth;
    var heightCm = widthCm / safeRatio;
    if (heightCm > zoneHeight) {
      heightCm = zoneHeight;
      widthCm = heightCm * safeRatio;
    }

    if (settings.maxWidthCm > 0 && widthCm > settings.maxWidthCm) {
      widthCm = settings.maxWidthCm;
      heightCm = widthCm / safeRatio;
    }
    if (settings.maxHeightCm > 0 && heightCm > settings.maxHeightCm) {
      heightCm = settings.maxHeightCm;
      widthCm = heightCm * safeRatio;
    }

    if (widthCm > zoneWidth) {
      widthCm = zoneWidth;
      heightCm = widthCm / safeRatio;
    }
    if (heightCm > zoneHeight) {
      heightCm = zoneHeight;
      widthCm = heightCm * safeRatio;
    }

    return BookRect(
      xCm: zone.xCm + (zoneWidth - widthCm) / 2,
      yCm: zone.yCm + (zoneHeight - heightCm) / 2,
      widthCm: widthCm,
      heightCm: heightCm,
    );
  }

  static List<BookSlide> _withPageNumbers(
    List<BookSlide> slides,
    BookTheme theme,
  ) {
    final format = theme.format;
    final total = slides.length;
    final result = <BookSlide>[];
    for (var i = 0; i < total; i++) {
      final slide = slides[i];
      if (!slide.numbered) {
        result.add(slide);
        continue;
      }
      result.add(slide.withBox(BookText(
        rect: BookRect(
          xCm: format.widthCm - format.marginRightCm - 4.0,
          yCm: format.contentBottomCm + 0.35,
          widthCm: 4.0,
          heightCm: 0.7,
        ),
        text: '${i + 1} / $total',
        style: BookTextStyle.pageNumber,
      )));
    }
    return result;
  }

  static BookSlide _cover(TrekBook book, BookTheme theme) {
    final format = theme.format;
    final left = format.marginLeftCm;
    final width = format.contentWidthCm;
    final boxes = <BookBox>[];

    boxes.add(BookText(
      rect: BookRect(xCm: left, yCm: 4.0, widthCm: width, heightCm: 1.2),
      text: 'LES BAROUDEURS',
      style: BookTextStyle.coverKicker,
    ));

    const titleTop = 6.6;
    const titleHeight = 6.0;
    boxes.add(BookText(
      rect: BookRect(
        xCm: left,
        yCm: titleTop,
        widthCm: width,
        heightCm: titleHeight,
      ),
      text: book.title,
      style: BookTextStyle.coverTitle,
    ));

    var y = titleTop + titleHeight + 0.6;
    if (book.hasSubtitle) {
      boxes.add(BookText(
        rect: BookRect(xCm: left, yCm: y, widthCm: width, heightCm: 1.0),
        text: book.subtitle,
        style: BookTextStyle.coverSubtitle,
      ));
      y += 1.2;
    }
    if (book.hasPeriod) {
      boxes.add(BookText(
        rect: BookRect(xCm: left, yCm: y, widthCm: width, heightCm: 0.9),
        text: book.periodLabel,
        style: BookTextStyle.coverPeriod,
      ));
      y += 1.2;
    }

    const ruleWidth = 6.0;
    boxes.add(BookRule(rect: BookRect(
      xCm: left + (width - ruleWidth) / 2,
      yCm: y,
      widthCm: ruleWidth,
      heightCm: _ruleHeightCm,
    )));

    boxes.add(BookText(
      rect: BookRect(
        xCm: left,
        yCm: format.contentBottomCm - 1.0,
        widthCm: width,
        heightCm: 0.8,
      ),
      text: 'Carnet de randonnée',
      style: BookTextStyle.coverFooter,
    ));

    return BookSlide(name: 'couverture', boxes: boxes);
  }

  static BookSlide _preambule(TrekBook book, BookTheme theme) {
    final format = theme.format;
    final left = format.marginLeftCm;
    final width = format.contentWidthCm;
    final top = format.marginTopCm;
    final bodyTop = top + 2.1;

    return BookSlide(
      name: 'preambule',
      numbered: true,
      boxes: <BookBox>[
        BookText(
          rect: BookRect(xCm: left, yCm: top, widthCm: width, heightCm: 1.4),
          text: 'Préambule',
          style: BookTextStyle.sectionTitle,
        ),
        BookRule(rect: BookRect(
          xCm: left,
          yCm: top + 1.7,
          widthCm: width,
          heightCm: _ruleHeightCm,
        )),
        BookText(
          rect: BookRect(
            xCm: left,
            yCm: bodyTop,
            widthCm: width,
            heightCm: format.contentBottomCm - bodyTop,
          ),
          text: book.preambule,
          style: BookTextStyle.body,
        ),
      ],
    );
  }

  static BookSlide _chapterIntro(
    BookChapter chapter,
    BookTheme theme,
    OdpImageSettings imageSettings, {
    required int chapterIndex,
  }) {
    final format = theme.format;
    final left = format.marginLeftCm;
    final width = format.contentWidthCm;
    final top = format.marginTopCm;
    final boxes = <BookBox>[];

    boxes.add(BookText(
      rect: BookRect(xCm: left, yCm: top, widthCm: width, heightCm: 1.4),
      text: 'Jour ${chapter.numeroJour}',
      style: BookTextStyle.pageTitle,
    ));

    var y = top + 1.6;
    if (chapter.fromToLabel.trim().isNotEmpty) {
      boxes.add(BookText(
        rect: BookRect(xCm: left, yCm: y, widthCm: width, heightCm: 0.9),
        text: chapter.fromToLabel,
        style: BookTextStyle.pageSubtitle,
      ));
      y += 1.1;
    }
    if (chapter.dateLabel.trim().isNotEmpty) {
      boxes.add(BookText(
        rect: BookRect(xCm: left, yCm: y, widthCm: width, heightCm: 0.7),
        text: chapter.dateLabel,
        style: BookTextStyle.pageDate,
      ));
      y += 0.9;
    }

    boxes.add(BookRule(rect: BookRect(
      xCm: left,
      yCm: y + 0.15,
      widthCm: width,
      heightCm: _ruleHeightCm,
    )));
    y += 0.5;

    if (chapter.hasSummary) {
      boxes.add(BookText(
        rect: BookRect(
          xCm: left,
          yCm: y,
          widthCm: width,
          heightCm: _summaryHeightCm,
        ),
        text: chapter.summary,
        style: BookTextStyle.body,
      ));
      y += _summaryHeightCm;
    }

    final imageTop = y + 0.3;
    final cover = chapter.cover;
    if (cover != null) {
      final zone = BookRect(
        xCm: left,
        yCm: imageTop,
        widthCm: width,
        heightCm: format.contentBottomCm - imageTop,
      );
      boxes.add(_imageBox(cover, zone, imageSettings));
    }

    return BookSlide(
      name: 'chapitre_$chapterIndex',
      boxes: boxes,
      numbered: true,
    );
  }

  static BookSlide _photoPage(
    BookPhoto photo,
    BookTheme theme,
    OdpImageSettings imageSettings, {
    required String slideName,
  }) {
    final format = theme.format;
    final left = format.marginLeftCm;
    final width = format.contentWidthCm;
    final top = format.marginTopCm;
    final boxes = <BookBox>[];

    final captionHeight = photo.hasCaption ? 2.0 : 0.0;
    final zone = BookRect(
      xCm: left,
      yCm: top,
      widthCm: width,
      heightCm: format.contentBottomCm - top - captionHeight,
    );
    boxes.add(_imageBox(photo, zone, imageSettings));

    if (photo.hasCaption) {
      boxes.add(BookText(
        rect: BookRect(
          xCm: left,
          yCm: format.contentBottomCm - captionHeight + 0.2,
          widthCm: width,
          heightCm: captionHeight - 0.2,
        ),
        text: photo.caption,
        style: BookTextStyle.caption,
      ));
    }

    return BookSlide(name: slideName, boxes: boxes, numbered: true);
  }

  static BookSlide _endPage(TrekBook book, BookTheme theme) {
    final format = theme.format;
    final left = format.marginLeftCm;
    final width = format.contentWidthCm;
    final center = format.heightCm / 2;

    return BookSlide(
      name: 'fin',
      boxes: <BookBox>[
        BookText(
          rect: BookRect(
            xCm: left,
            yCm: center - 2.0,
            widthCm: width,
            heightCm: 2.4,
          ),
          text: 'Fin du carnet',
          style: BookTextStyle.endTitle,
        ),
        BookText(
          rect: BookRect(
            xCm: left,
            yCm: center + 0.8,
            widthCm: width,
            heightCm: 1.0,
          ),
          text: book.title,
          style: BookTextStyle.coverSubtitle,
        ),
        BookText(
          rect: BookRect(
            xCm: left,
            yCm: format.contentBottomCm - 1.0,
            widthCm: width,
            heightCm: 0.8,
          ),
          text: book.footerLabel,
          style: BookTextStyle.coverFooter,
        ),
      ],
    );
  }

  static BookImage _imageBox(
    BookPhoto photo,
    BookRect zone,
    OdpImageSettings settings,
  ) {
    final ratio = photo.dimensions?.aspectRatio ?? 1.0;
    return BookImage(
      rect: fitImage(zone, ratio, settings),
      href: photo.href,
      mimeType: photo.mimeType,
    );
  }
}
