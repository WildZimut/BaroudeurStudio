import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../models/trek.dart';
import '../services/book/book_export_service.dart';
import '../services/export_service.dart';
import '../services/utils/filename_utils.dart';

/// Bouton pour exporter un trek au format ODP (OpenDocument Presentation).
///
/// La génération se fait sans modèle binaire : la mise en page est calculée
/// page par page (voir `BookLayout`) puis écrite en ODF (voir `OdfWriter`).
class ExportOdpButton extends StatelessWidget {
  final Trek trek;
  final VoidCallback? onExportComplete;

  const ExportOdpButton({
    super.key,
    required this.trek,
    this.onExportComplete,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.slideshow),
      tooltip: 'Exporter en ODP (LibreOffice)',
      onPressed: () => _exportToOdp(context),
    );
  }

  Future<void> _exportToOdp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final progress = ValueNotifier<double>(0);
    var cancelled = false;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _ExportProgressDialog(
        progress: progress,
        onCancel: () => cancelled = true,
      ),
    );

    try {
      final exportFile = await ExportService().exportTrekToOdp(
        trek,
        onProgress: (done, total) {
          final ratio = total <= 0 ? 0.0 : done / total;
          progress.value = ratio > 1.0 ? 1.0 : ratio;
        },
        shouldCancel: () => cancelled,
      );

      _closeDialog(navigator);
      await _saveFileWithDialog(context, exportFile);
      if (context.mounted) {
        onExportComplete?.call();
      }
    } on BookExportCancelled {
      _closeDialog(navigator);
      messenger.showSnackBar(
        const SnackBar(content: Text('Export annulé.')),
      );
    } catch (error) {
      _closeDialog(navigator);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la génération : $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      progress.dispose();
    }
  }

  void _closeDialog(NavigatorState navigator) {
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  /// Enregistre le fichier généré : "Enregistrer sous" sur Windows, partage
  /// sur mobile.
  Future<void> _saveFileWithDialog(BuildContext context, File exportFile) async {
    final fileName = exportFile.path.split(Platform.pathSeparator).last;
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;

    final dotIndex = fileName.lastIndexOf('.');
    final baseName = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
    final extension =
        dotIndex > 0 ? fileName.substring(dotIndex + 1) : 'odp';
    final sanitizedFileName =
        '${FilenameUtils.sanitizeFilename(baseName)}.$extension';

    if (isWindows) {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Enregistrer le fichier ODP',
        fileName: sanitizedFileName,
        bytes: await exportFile.readAsBytes(),
        allowedExtensions: [extension],
      );

      if (savePath != null) {
        final savedFile = File(savePath);
        await savedFile.writeAsBytes(await exportFile.readAsBytes());

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Fichier ODP enregistré : '
                '${savePath.split(Platform.pathSeparator).last}',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } else {
      await _showExportResultDialog(context, exportFile);
    }
  }

  Future<void> _showExportResultDialog(
    BuildContext context,
    File exportFile,
  ) async {
    final fileName = exportFile.path.split('/').last;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Livre généré'),
        content: Text(
          'Fichier : $fileName\n\n'
          'Document A4 portrait (21 × 29,7 cm), '
          'prêt à ouvrir dans LibreOffice Impress.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Fermer'),
          ),
          if (!kIsWeb && defaultTargetPlatform != TargetPlatform.windows)
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Partager'),
            ),
        ],
      ),
    );

    if (result == true) {
      await Share.shareXFiles([XFile(exportFile.path)]);
    }
  }
}

class _ExportProgressDialog extends StatelessWidget {
  final ValueListenable<double> progress;
  final VoidCallback onCancel;

  const _ExportProgressDialog({
    required this.progress,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Génération du livre'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Préparation des photos et mise en page…'),
          const SizedBox(height: 16),
          ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (context, value, child) {
              return LinearProgressIndicator(value: value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onCancel,
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}
