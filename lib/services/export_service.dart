import 'dart:io';

import '../config/odp_export_settings_store.dart';
import '../models/trek.dart';
import 'book/book_export_service.dart';
import 'book/book_model.dart';
import 'utils/filename_utils.dart';

/// Façade de l'export du livre d'un trek au format ODP.
///
/// Elle ne conserve que le chargement des réglages utilisateur : la génération
/// elle-même est déléguée à [BookExportService].
class ExportService {
  static final ExportService _instance = ExportService._internal();

  factory ExportService() => _instance;

  ExportService._internal();

  final BookExportService _bookExportService = BookExportService();

  /// Génère le livre du trek et retourne le fichier ODP écrit sur disque.
  ///
  /// [onProgress] reçoit l'avancement (photos préparées, étapes de mise en
  /// page). [shouldCancel] est interrogé entre deux lots de photos : dès qu'il
  /// retourne `true`, [BookExportCancelled] est levée.
  Future<File> exportTrekToOdp(
    Trek trek, {
    BookExportProgress? onProgress,
    bool Function()? shouldCancel,
  }) async {
    final settings = await OdpExportSettingsStore.load();
    return _bookExportService.export(
      trek,
      imageSettings: settings,
      onProgress: onProgress,
      shouldCancel: shouldCancel,
    );
  }

  /// Récupère les paramètres d'export image actuels.
  Future<OdpImageSettings> getImageSettings() async {
    return OdpExportSettingsStore.load();
  }

  /// Sauvegarde les paramètres d'export image.
  Future<void> setImageSettings(OdpImageSettings settings) async {
    await OdpExportSettingsStore.save(settings);
  }

  /// Nettoie une chaîne de caractères pour être utilisée comme nom de fichier.
  static String sanitizeFilename(String input) {
    return FilenameUtils.sanitizeFilename(input);
  }
}
