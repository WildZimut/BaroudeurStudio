import 'package:flutter_test/flutter_test.dart';
import 'package:les_baroudeurs/db/database_helper.dart';
import 'package:les_baroudeurs/screens/atelier_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('Le journal respecte le trek, l’ordre et la couverture locale',
      () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db =
        await DatabaseHelper.instance.ouvrirPourTest(inMemoryDatabasePath);
    addTearDown(db.close);
    for (final id in [1, 2]) {
      await db.insert('treks', {
        'id': id,
        'titre': 'Trek $id',
        'region': 'Alpes',
        'pays': 'France',
        'date_debut': '2026-07-01',
        'date_fin': '2026-07-02'
      });
    }
    for (final n in [2, 1]) {
      await db.insert('jours', {
        'id': n,
        'trek_id': 1,
        'numero_jour': n,
        'date': '2026-07-0$n',
        'lieu_depart': 'A',
        'lieu_arrivee': 'B',
        'texte_genere_ia': 'Récit $n'
      });
    }
    for (final n in [0, 1]) {
      await db.insert('medias', {
        'jour_id': 1,
        'type': 'photo',
        'chemin_fichier': '$n.jpg',
        'date_ajout': '2026-07-01',
        'est_couverture': n
      });
    }
    final books = await Carnet.read(db);
    expect(books.first.days, isEmpty);
    expect(books.first.covers, isEmpty);
    expect(books.last.days.map((d) => d.numeroJour), [1, 2]);
    expect(books.last.days.first.texteGenereIA, 'Récit 1');
    expect(books.last.covers, {1: '1.jpg'});
  });
}
