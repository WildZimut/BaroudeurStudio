import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:les_baroudeurs/models/trek.dart';
import 'package:les_baroudeurs/models/jour_trek.dart';
import 'package:les_baroudeurs/screens/atelier_screen.dart';

void main() {
  final book = Carnet(
    Trek(
      id: 1,
      titre: 'Le Queyras en solo',
      dateDebut: '2026-07-01',
      dateFin: '2026-07-02',
      region: 'Hautes-Alpes',
      pays: 'France',
    ),
    [
      JourTrek(
        id: 11,
        trekId: 1,
        numeroJour: 1,
        date: '2026-07-01',
        lieuDepart: 'Ceillac',
        lieuArrivee: 'Saint-Véran',
        resume: 'En route !',
        distanceKm: 12,
      ),
      JourTrek(
        id: 12,
        trekId: 1,
        numeroJour: 2,
        date: '2026-07-02',
        distanceKm: 8,
      ),
    ],
    {},
  );
  for (final width in [360, 412, 1200]) {
    testWidgets('Accueil sur $width pixels', (tester) async {
      tester.view.physicalSize = Size(width.toDouble(), 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: AtelierScreen(loader: () async => [book])),
      );
      await tester.pumpAndSettle();
      expect(find.text('Le Queyras en solo'), findsOneWidget);
      expect(find.textContaining('20 km'), findsOneWidget);
      expect(find.text('1 / 2 jours renseignés'), findsOneWidget);
      expect(find.text('À renseigner'), findsNWidgets(2));
      expect(find.text('Ceillac – Saint-Véran'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byTooltip('Vue en liste'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Vue en liste'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Vue en grille'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('Aucune donnée de démonstration injectée', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: AtelierScreen(loader: () async => [])),
    );
    await tester.pumpAndSettle();
    expect(find.text('Créer un trek'), findsOneWidget);
    expect(find.text('Importer un carnet .bwzt'), findsOneWidget);
    expect(find.text('Le Queyras en solo'), findsNothing);
  });
}
