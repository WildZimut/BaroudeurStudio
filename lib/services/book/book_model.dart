import 'dart:typed_data';

/// Dimensions d'une image, en pixels.
class ImageDimensions {
  final int width;
  final int height;

  const ImageDimensions(this.width, this.height);

  double get aspectRatio => height > 0 ? width / height : 1.0;

  bool get isLandscape => width > height;

  bool get isValid => width > 0 && height > 0;
}

/// Réglages de dimensionnement des images du livre.
///
/// [maxWidthCm] et [maxHeightCm] plafonnent la taille d'affichage d'une image.
/// L'image est toujours centrée et contenue dans sa zone de page : ces valeurs
/// ne peuvent jamais la faire déborder.
class OdpImageSettings {
  final double minHeightCm;
  final double minWidthCm;
  final double maxWidthCm;
  final double maxHeightCm;

  const OdpImageSettings({
    this.minHeightCm = 8.0,
    this.minWidthCm = 13.0,
    this.maxWidthCm = 18.0,
    this.maxHeightCm = 20.0,
  });

  static const OdpImageSettings defaults = OdpImageSettings();

  OdpImageSettings copyWith({
    double? minHeightCm,
    double? minWidthCm,
    double? maxWidthCm,
    double? maxHeightCm,
  }) {
    return OdpImageSettings(
      minHeightCm: minHeightCm ?? this.minHeightCm,
      minWidthCm: minWidthCm ?? this.minWidthCm,
      maxWidthCm: maxWidthCm ?? this.maxWidthCm,
      maxHeightCm: maxHeightCm ?? this.maxHeightCm,
    );
  }
}

/// Format d'une page du livre et marges, en centimètres.
class BookFormat {
  final double widthCm;
  final double heightCm;
  final double marginTopCm;
  final double marginBottomCm;
  final double marginLeftCm;
  final double marginRightCm;

  const BookFormat({
    required this.widthCm,
    required this.heightCm,
    this.marginTopCm = 1.5,
    this.marginBottomCm = 1.5,
    this.marginLeftCm = 1.6,
    this.marginRightCm = 1.6,
  });

  static const BookFormat a4Portrait = BookFormat(
    widthCm: 21.0,
    heightCm: 29.7,
  );

  double get contentWidthCm => widthCm - marginLeftCm - marginRightCm;

  double get contentHeightCm => heightCm - marginTopCm - marginBottomCm;

  double get contentBottomCm => heightCm - marginBottomCm;
}

/// Image prête à être archivée dans le document ODP.
class BookImageAsset {
  final String href;
  final String mimeType;
  final Uint8List bytes;

  const BookImageAsset({
    required this.href,
    required this.mimeType,
    required this.bytes,
  });
}

/// Photo d'un jour, telle que publiée dans le livre.
class BookPhoto {
  final String href;
  final String mimeType;
  final ImageDimensions? dimensions;
  final String caption;

  const BookPhoto({
    required this.href,
    required this.mimeType,
    this.dimensions,
    this.caption = '',
  });

  bool get hasCaption => caption.trim().isNotEmpty;
}

/// Un jour du trek devient un chapitre du livre.
class BookChapter {
  final int numeroJour;
  final String dateLabel;
  final String fromToLabel;
  final String summary;
  final BookPhoto? cover;
  final List<BookPhoto> photos;

  const BookChapter({
    required this.numeroJour,
    required this.dateLabel,
    required this.fromToLabel,
    required this.summary,
    this.cover,
    this.photos = const <BookPhoto>[],
  });

  bool get hasSummary => summary.trim().isNotEmpty;
}

/// Contenu complet du livre, indépendant de toute mise en page et de tout format.
class TrekBook {
  final String title;
  final String subtitle;
  final String periodLabel;
  final String preambule;
  final List<BookChapter> chapters;
  final String footerLabel;

  const TrekBook({
    required this.title,
    this.subtitle = '',
    this.periodLabel = '',
    this.preambule = '',
    this.chapters = const <BookChapter>[],
    this.footerLabel = 'BaroudeurStudio',
  });

  bool get hasPreambule => preambule.trim().isNotEmpty;

  bool get hasSubtitle => subtitle.trim().isNotEmpty;

  bool get hasPeriod => periodLabel.trim().isNotEmpty;
}
