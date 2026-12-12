import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../../config/app_config.dart';
import '../../db/database_helper.dart';
import '../../models/jour_trek.dart';
import '../../models/media.dart';
import '../../models/trek.dart';
import '../utils/filename_utils.dart';
import 'book_layout.dart';
import 'book_model.dart';
import 'book_theme.dart';
import 'odf_writer.dart';

/// Progression de l'export : [done] étapes sur [total].
typedef BookExportProgress = void Function(int done, int total);

/// Levée quand l'utilisateur annule l'export en cours.
class BookExportCancelled implements Exception {
  const BookExportCancelled();

  @override
  String toString() => 'Export annulé';
}

/// Génère le livre ODP d'un trek sans passer par un modèle binaire.
///
/// Le service ne fait que de l'orchestration : lecture en base, préparation
/// des images dans un isolate, délégation de la mise en page à [BookLayout]
/// et de l'écriture à [OdfWriter].
class BookExportService {
  static const int maxImagePixelSize = 1800;
  static const int imageBatchSize = 4;

  Future<File> export(
    Trek trek, {
    OdpImageSettings imageSettings = OdpImageSettings.defaults,
    BookExportProgress? onProgress,
    bool Function()? shouldCancel,
  }) async {
    final trekId = trek.id;
    if (trekId == null) {
      throw StateError('Le trek doit être enregistré avant export.');
    }

    final jours = await DatabaseHelper.instance.getJoursForTrek(trekId);
    final slots = <_PhotoSlot>[];
    for (var ji = 0; ji < jours.length; ji++) {
      final jourId = jours[ji].id;
      if (jourId == null) continue;
      final medias = await DatabaseHelper.instance.getMediasForJour(jourId);
      final photos = medias.where((m) => m.type == MediaType.photo).toList();
      for (var pi = 0; pi < photos.length; pi++) {
        final photo = photos[pi];
        slots.add(_PhotoSlot(
          jourIndex: ji,
          media: photo,
          baseHref: 'Pictures/jour_${ji + 1}_photo_${pi + 1}',
          caption: (photo.legende ?? '').trim(),
          isCover: photo.estCouverture,
        ));
      }
    }

    final totalSteps = slots.length + 2;
    var doneSteps = 0;
    onProgress?.call(doneSteps, totalSteps);

    final assets = <BookImageAsset>[];
    for (var start = 0; start < slots.length; start += imageBatchSize) {
      if (shouldCancel?.call() ?? false) {
        throw const BookExportCancelled();
      }
      final end = start + imageBatchSize < slots.length
          ? start + imageBatchSize
          : slots.length;
      final batch = slots.sublist(start, end);
      final jobs = <_ImageJob>[];
      for (var bi = 0; bi < batch.length; bi++) {
        final slot = batch[bi];
        final file = File(slot.media.cheminFichier);
        if (!await file.exists()) {
          debugPrint('Photo introuvable, ignorée : ${slot.media.cheminFichier}');
          continue;
        }
        try {
          final bytes = await file.readAsBytes();
          jobs.add(_ImageJob(
            index: bi,
            bytes: bytes,
            maxPixelSize: maxImagePixelSize,
            quality: AppConfig.imageCompressionQuality,
          ));
        } catch (error) {
          debugPrint(
            'Lecture impossible : ${slot.media.cheminFichier} ($error)',
          );
        }
      }
      if (jobs.isNotEmpty) {
        final results = await compute(_runImageBatch, jobs);
        for (final result in results) {
          final slot = batch[result.index];
          slot.bytes = result.bytes;
          slot.mimeType = result.mimeType;
          slot.extension = result.extension;
          slot.dimensions = result.width > 0 && result.height > 0
              ? ImageDimensions(result.width, result.height)
              : null;
          assets.add(BookImageAsset(
            href: slot.href,
            mimeType: slot.mimeType,
            bytes: result.bytes,
          ));
        }
      }
      doneSteps += batch.length;
      onProgress?.call(doneSteps, totalSteps);
    }

    if (shouldCancel?.call() ?? false) {
      throw const BookExportCancelled();
    }

    final chapters = <BookChapter>[];
    for (var ji = 0; ji < jours.length; ji++) {
      final jour = jours[ji];
      final jourSlots =
          slots.where((slot) => slot.jourIndex == ji && slot.loaded).toList();
      BookPhoto? cover;
      final photos = <BookPhoto>[];
      for (final slot in jourSlots) {
        final photo = BookPhoto(
          href: slot.href,
          mimeType: slot.mimeType,
          dimensions: slot.dimensions,
          caption: slot.caption,
        );
        if (slot.isCover && cover == null) {
          cover = photo;
        } else {
          photos.add(photo);
        }
      }
      chapters.add(BookChapter(
        numeroJour: jour.numeroJour,
        dateLabel: _dateLabel(jour.date),
        fromToLabel: _fromToLabel(jour),
        summary: _summary(jour),
        cover: cover,
        photos: photos,
      ));
    }

    doneSteps++;
    onProgress?.call(doneSteps, totalSteps);

    final book = TrekBook(
      title: trek.titre,
      subtitle: _subtitle(trek),
      periodLabel: _period(trek),
      preambule: trek.preambule,
      chapters: chapters,
    );

    const theme = BookTheme.classic;
    final slides = BookLayout.build(
      book,
      theme: theme,
      imageSettings: imageSettings,
    );
    final document = OdfWriter.build(
      slides: slides,
      theme: theme,
      images: assets,
      meta: OdfMeta(title: trek.titre, date: DateTime.now()),
    );
    final archive = OdfPackage.buildArchive(
      document: document,
      images: assets,
    );
    final data = OdfPackage.encode(archive);

    doneSteps++;
    onProgress?.call(doneSteps, totalSteps);

    final directory = await getApplicationDocumentsDirectory();
    final filename = FilenameUtils.generateExportFilename(trek.titre, 'odp');
    final file = File('${directory.path}/$filename');
    await file.writeAsBytes(data);
    return file;
  }

  static String _summary(JourTrek jour) {
    if (jour.resume.trim().isNotEmpty) {
      return jour.resume;
    }
    return jour.texteGenereIA ?? '';
  }

  static String _fromToLabel(JourTrek jour) {
    final depart = jour.lieuDepart.trim();
    final arrivee = jour.lieuArrivee.trim();
    if (depart.isEmpty && arrivee.isEmpty) {
      return '';
    }
    if (depart.isEmpty) {
      return arrivee;
    }
    if (arrivee.isEmpty) {
      return depart;
    }
    return '$depart → $arrivee';
  }

  static String _dateLabel(String iso) {
    final date = DateTime.tryParse(iso);
    if (date == null) {
      return iso;
    }
    try {
      return DateFormat('EEEE d MMMM yyyy', 'fr').format(date);
    } catch (error) {
      debugPrint('Dates françaises indisponibles, repli numérique : $error');
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  static String _shortDate(DateTime date) {
    try {
      return DateFormat('d MMMM yyyy', 'fr').format(date);
    } catch (_) {
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  static String _subtitle(Trek trek) {
    final parts = <String>[];
    if (trek.region.trim().isNotEmpty) {
      parts.add(trek.region.trim());
    }
    if (trek.pays.trim().isNotEmpty) {
      parts.add(trek.pays.trim());
    }
    return parts.join(' · ');
  }

  static String _period(Trek trek) {
    final debut = DateTime.tryParse(trek.dateDebut);
    final fin = DateTime.tryParse(trek.dateFin);
    if (debut == null && fin == null) {
      return '';
    }
    if (debut == null) {
      return fin == null ? '' : _shortDate(fin);
    }
    if (fin == null) {
      return _shortDate(debut);
    }
    if (debut.year == fin.year &&
        debut.month == fin.month &&
        debut.day == fin.day) {
      return _shortDate(debut);
    }
    return 'du ${_shortDate(debut)} au ${_shortDate(fin)}';
  }
}

class _PhotoSlot {
  final int jourIndex;
  final Media media;
  final String baseHref;
  final String caption;
  final bool isCover;
  Uint8List? bytes;
  String mimeType;
  String extension;
  ImageDimensions? dimensions;

  _PhotoSlot({
    required this.jourIndex,
    required this.media,
    required this.baseHref,
    required this.caption,
    required this.isCover,
    this.mimeType = 'image/jpeg',
    this.extension = 'jpg',
  });

  bool get loaded => bytes != null;

  String get href => '$baseHref.$extension';
}

class _ImageJob {
  final int index;
  final Uint8List bytes;
  final int maxPixelSize;
  final int quality;

  const _ImageJob({
    required this.index,
    required this.bytes,
    required this.maxPixelSize,
    required this.quality,
  });
}

class _ImageResult {
  final int index;
  final Uint8List bytes;
  final int width;
  final int height;
  final String mimeType;
  final String extension;

  const _ImageResult({
    required this.index,
    required this.bytes,
    required this.width,
    required this.height,
    required this.mimeType,
    required this.extension,
  });
}

class _ImageFormat {
  final String mimeType;
  final String extension;

  const _ImageFormat(this.mimeType, this.extension);
}

List<_ImageResult> _runImageBatch(List<_ImageJob> jobs) {
  final results = <_ImageResult>[];
  for (final job in jobs) {
    try {
      final decoded = img.decodeImage(job.bytes);
      if (decoded == null) {
        final format = _detectImageFormat(job.bytes);
        results.add(_ImageResult(
          index: job.index,
          bytes: job.bytes,
          width: 0,
          height: 0,
          mimeType: format.mimeType,
          extension: format.extension,
        ));
        continue;
      }
      final width = decoded.width;
      final height = decoded.height;
      var image = decoded;
      final longestSide = width > height ? width : height;
      if (longestSide > job.maxPixelSize) {
        final scale = job.maxPixelSize / longestSide;
        image = img.copyResize(
          decoded,
          width: (width * scale).round(),
          height: (height * scale).round(),
        );
      }
      results.add(_ImageResult(
        index: job.index,
        bytes: Uint8List.fromList(img.encodeJpg(image, quality: job.quality)),
        width: width,
        height: height,
        mimeType: 'image/jpeg',
        extension: 'jpg',
      ));
    } catch (_) {
      final format = _detectImageFormat(job.bytes);
      results.add(_ImageResult(
        index: job.index,
        bytes: job.bytes,
        width: 0,
        height: 0,
        mimeType: format.mimeType,
        extension: format.extension,
      ));
    }
  }
  return results;
}

_ImageFormat _detectImageFormat(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    return const _ImageFormat('image/png', 'png');
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return const _ImageFormat('image/jpeg', 'jpg');
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46) {
    return const _ImageFormat('image/gif', 'gif');
  }
  if (bytes.length >= 12 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return const _ImageFormat('image/webp', 'webp');
  }
  if (bytes.length >= 12 &&
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    if (brand == 'heic' ||
        brand == 'heix' ||
        brand == 'hevc' ||
        brand == 'mif1' ||
        brand == 'msf1') {
      return const _ImageFormat('image/heic', 'heic');
    }
    return const _ImageFormat('image/heif', 'heif');
  }
  if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
    return const _ImageFormat('image/bmp', 'bmp');
  }
  if (bytes.length >= 4 &&
      ((bytes[0] == 0x49 && bytes[1] == 0x49 && bytes[2] == 0x2A) ||
          (bytes[0] == 0x4D && bytes[1] == 0x4D && bytes[2] == 0x00))) {
    return const _ImageFormat('image/tiff', 'tiff');
  }
  return const _ImageFormat('application/octet-stream', 'bin');
}
