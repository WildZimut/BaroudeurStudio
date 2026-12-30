import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../db/database_helper.dart';
import '../models/jour_trek.dart';
import '../models/totaux_trek.dart';
import '../models/trek.dart';
import '../trek_preparation/screens/liste_materiel_list_screen.dart';
import '../trip_planner/screens/voyage_list_screen.dart';
import 'jour_form_screen.dart';
import 'trek_detail_screen.dart';
import 'trek_form_screen.dart';
import 'trek_list_screen.dart';

const _pine = Color(0xff245844);
const _ink = Color(0xff163c30);
const _paper = Color(0xfffcfbf7);
const _heading = TextStyle(
  fontFamily: 'Lora',
  fontWeight: FontWeight.bold,
  fontSize: 23,
);

class Carnet {
  final Trek trek;
  final List<JourTrek> days;
  final Map<int, String> covers;
  const Carnet(this.trek, this.days, this.covers);

  static Future<List<Carnet>> load() async {
    return read(await DatabaseHelper.instance.database);
  }

  static Future<List<Carnet>> read(Database db) {
    return db.transaction((tx) async {
      final treks = await tx.query(
        'treks',
        orderBy: 'date_debut DESC, id DESC',
      );
      final days = <int, List<JourTrek>>{};
      final covers = <int, Map<int, String>>{};
      for (final row in await tx.query(
        'jours',
        orderBy: 'numero_jour ASC, id ASC',
      )) {
        final day = JourTrek.fromMap(row);
        (days[day.trekId] ??= []).add(day);
      }
      // Read only paths. Prefer the chapter cover, then the earliest picture.
      final images = await tx.rawQuery('''
        SELECT j.trek_id, m.jour_id, m.chemin_fichier
        FROM medias m JOIN jours j ON j.id=m.jour_id
        WHERE m.type='photo'
        ORDER BY m.est_couverture DESC, m.date_ajout ASC, m.id ASC
      ''');
      for (final row in images) {
        (covers[row['trek_id'] as int] ??= {}).putIfAbsent(
          row['jour_id'] as int,
          () => row['chemin_fichier'] as String,
        );
      }
      return [
        for (final t in treks.map(Trek.fromMap))
          Carnet(t, days[t.id] ?? const [], covers[t.id] ?? const {}),
      ];
    });
  }
}

class AtelierScreen extends StatefulWidget {
  final Future<List<Carnet>> Function()? loader;
  const AtelierScreen({super.key, this.loader});
  @override
  State<AtelierScreen> createState() => _AtelierScreenState();
}

class _AtelierScreenState extends State<AtelierScreen> {
  late Future<List<Carnet>> _data;
  final _journal = GlobalKey();
  final _scroll = ScrollController();
  int? _active;
  bool _list = false;

  @override
  void initState() {
    super.initState();
    _data = (widget.loader ?? Carnet.load)();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _data = (widget.loader ?? Carnet.load)();
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) {
      _reload();
    }
  }

  void _top() {
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  Widget _menu(bool drawer, Carnet? current) {
    Widget item(
      IconData icon,
      String name,
      VoidCallback action, {
      bool selected = false,
    }) =>
        ListTile(
          leading: Icon(icon),
          title: Text(name),
          selected: selected,
          selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: () {
            if (drawer) {
              Navigator.pop(context);
            }
            action();
          },
        );
    Widget label(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(15, 24, 0, 8),
          child: Text(
            s,
            style: const TextStyle(
              fontSize: 13,
              letterSpacing: 1.4,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const Center(
              child: Text(
                'Les Baroudeurs',
                style: TextStyle(
                  fontFamily: 'Caveat',
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            label('LA SÉRIE'),
            item(
              Icons.auto_stories_outlined,
              'Mes treks',
              () => _open(const TrekListScreen()),
            ),
            item(
              Icons.add,
              'Nouveau trek',
              () => _open(const TrekFormScreen()),
            ),
            if (current != null) ...[
              label('LE TOME'),
              item(
                Icons.dashboard_outlined,
                'Vue d’ensemble',
                _top,
                selected: true,
              ),
              item(Icons.menu_book, 'Journal de bord', () {
                final target = _journal.currentContext;
                if (target != null) {
                  Scrollable.ensureVisible(
                    target,
                    duration: const Duration(milliseconds: 260),
                  );
                }
              }),
              item(
                Icons.edit_note,
                'Fiche et export',
                () => _open(TrekDetailScreen(trek: current.trek)),
              ),
            ],
            label('PRÉPARATION'),
            item(
              Icons.map_outlined,
              'Voyages',
              () => _open(const VoyageListScreen()),
            ),
            item(
              Icons.backpack_outlined,
              'Matériel',
              () => _open(const ListeMaterielListScreen()),
            ),
            label('OUTILS'),
            item(
              Icons.history,
              'Accueil classique',
              () => _open(const TrekListScreen()),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Carnet>>(
        future: _data,
        builder: (context, state) {
          final wide = MediaQuery.sizeOf(context).width >= 960;
          final books = state.data ?? const <Carnet>[];
          final current = books.isEmpty
              ? null
              : books.firstWhere(
                  (b) => b.trek.id == _active,
                  orElse: () => books.first,
                );
          return Scaffold(
            drawer: wide ? null : Drawer(child: _menu(true, current)),
            appBar: AppBar(
              title: const Text(
                'BaroudeurStudio',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              actions: [
                if (books.length > 1)
                  PopupMenuButton<int>(
                    tooltip: 'Changer de trek',
                    icon: const Icon(Icons.auto_stories_outlined),
                    initialValue: current?.trek.id,
                    onSelected: (id) {
                      setState(() => _active = id);
                      _top();
                    },
                    itemBuilder: (_) => [
                      for (final b in books)
                        PopupMenuItem(
                            value: b.trek.id, child: Text(b.trek.titre)),
                    ],
                  ),
                IconButton(
                  tooltip: 'Nouveau trek',
                  onPressed: () => _open(const TrekFormScreen()),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            body: SafeArea(
              child: Row(
                children: [
                  if (wide) SizedBox(width: 246, child: _menu(false, current)),
                  Expanded(
                    child: state.hasError
                        ? Center(
                            child: FilledButton(
                              onPressed: _reload,
                              child:
                                  const Text('Réessayer de charger les treks'),
                            ),
                          )
                        : !state.hasData
                            ? const Center(child: CircularProgressIndicator())
                            : SingleChildScrollView(
                                controller: _scroll,
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 1330),
                                    child: Padding(
                                      padding: EdgeInsets.all(wide ? 30 : 16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          _banner(current),
                                          if (current == null) ...[
                                            const SizedBox(height: 16),
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _open(const TrekListScreen()),
                                              icon: const Icon(
                                                Icons.file_open_outlined,
                                              ),
                                              label: const Text(
                                                'Importer un carnet .bwzt',
                                              ),
                                            ),
                                          ] else ...[
                                            const SizedBox(height: 24),
                                            const Text(
                                              'Avancement du tome',
                                              style: _heading,
                                            ),
                                            const SizedBox(height: 12),
                                            _progress(current),
                                            const SizedBox(height: 20),
                                            Row(
                                              key: _journal,
                                              children: [
                                                const Expanded(
                                                  child: Text(
                                                    'Journal de bord',
                                                    style: _heading,
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip: _list
                                                      ? 'Vue en grille'
                                                      : 'Vue en liste',
                                                  icon: Icon(
                                                    _list
                                                        ? Icons.grid_view
                                                        : Icons
                                                            .view_list_outlined,
                                                  ),
                                                  onPressed: () => setState(
                                                      () => _list = !_list),
                                                ),
                                                IconButton(
                                                  tooltip:
                                                      'Ajouter une journée',
                                                  icon: const Icon(
                                                    Icons.add_circle_outline,
                                                  ),
                                                  onPressed: () => _open(
                                                    JourFormScreen(
                                                      trekId: current.trek.id!,
                                                      trekDateDebut: current
                                                          .trek.dateDebut,
                                                      suggestedNumero: current
                                                              .days.isEmpty
                                                          ? 1
                                                          : current.days.last
                                                                  .numeroJour +
                                                              1,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            if (current.days.isEmpty)
                                              const Text(
                                                'Ajoute une première journée pour commencer ton journal.',
                                              ),
                                            LayoutBuilder(
                                              builder: (_, box) {
                                                final n = _list
                                                    ? 1
                                                    : (box.maxWidth / 285)
                                                        .floor()
                                                        .clamp(1, 3);
                                                return Wrap(
                                                  spacing: 16,
                                                  runSpacing: 16,
                                                  children: [
                                                    for (final day
                                                        in current.days)
                                                      SizedBox(
                                                        width: (box.maxWidth -
                                                                16 * (n - 1)) /
                                                            n,
                                                        child:
                                                            _day(current, day),
                                                      ),
                                                  ],
                                                );
                                              },
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _banner(Carnet? book) {
    final t = book?.trek;
    final totals = TotauxTrek.depuisJours(book?.days ?? []);
    final km = t?.distanceKm ?? totals.distanceKm;
    final up = t?.denivelePositifM ?? totals.denivelePositifM;
    final location = [
      t?.region ?? '',
      t?.pays ?? '',
    ].where((v) => v.isNotEmpty).join(', ');
    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/atelier/queyras.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(.54, 0),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xfffff6df),
                    const Color(0xfffff6df).withAlpha(216),
                    Colors.transparent,
                  ],
                  stops: const [0, .48, 1],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FractionallySizedBox(
              widthFactor: .78,
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LES BAROUDEURS',
                    style: TextStyle(
                      letterSpacing: 1.6,
                      color: _pine,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t?.titre ?? 'Ton premier carnet',
                    style: _heading.copyWith(
                      fontSize: 31,
                      height: 1.1,
                      color: _ink,
                    ),
                  ),
                  if (location.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        location,
                        style: const TextStyle(color: _ink),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (t != null)
                    Text(
                      [
                        '${totals.nombreJours} jour${totals.nombreJours > 1 ? 's' : ''}',
                        if (km != null)
                          '${NumberFormat('#,##0.#', 'fr').format(km)} km',
                        if (up != null) '$up m D+',
                      ].join('   ·   '),
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _pine,
                      foregroundColor: _paper,
                    ),
                    onPressed: () => _open(
                      t == null
                          ? const TrekFormScreen()
                          : TrekDetailScreen(trek: t),
                    ),
                    child: Text(t == null ? 'Créer un trek' : 'Fiche du trek'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress(Carnet book) {
    final written = book.days
        .where(
          (d) =>
              d.resume.trim().isNotEmpty ||
              (d.texteGenereIA ?? '').trim().isNotEmpty,
        )
        .length;
    return LayoutBuilder(
      builder: (_, box) {
        final compact = box.maxWidth < 520;
        Widget tile(IconData icon, String title, String value, double? ratio) =>
            SizedBox(
              width: compact ? box.maxWidth : (box.maxWidth - 24) / 3,
              child: Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(value),
                      if (ratio != null) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(value: ratio),
                      ],
                    ],
                  ),
                ),
              ),
            );
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            tile(
              Icons.edit_outlined,
              'Textes',
              '$written / ${book.days.length} jours renseignés',
              book.days.isEmpty ? null : written / book.days.length,
            ),
            tile(Icons.brush_outlined, 'Illustrations', 'À renseigner', null),
            tile(Icons.description_outlined, 'Pages', 'À renseigner', null),
          ],
        );
      },
    );
  }

  Widget _day(Carnet book, JourTrek day) {
    final path = book.covers[day.id];
    Widget artwork() => Image.asset(
          'assets/atelier/art3.webp',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        );
    final image = path == null
        ? artwork()
        : Image.file(
            File(path),
            cacheWidth: 800,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stack) => artwork(),
          );
    final route = [
      day.lieuDepart,
      day.lieuArrivee,
    ].where((s) => s.isNotEmpty).join(' – ');
    final info = Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Jour ${day.numeroJour}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            route.isEmpty ? day.date : route,
            style: _heading.copyWith(fontSize: 18),
          ),
          if (day.resume.trim().isNotEmpty)
            Text(day.resume, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(
          JourFormScreen(
            trekId: book.trek.id!,
            jour: day,
            trekDateDebut: book.trek.dateDebut,
          ),
        ),
        child: _list
            ? Row(
                children: [
                  SizedBox(width: 88, height: 102, child: image),
                  Expanded(child: info),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 148, child: image),
                  info,
                ],
              ),
      ),
    );
  }
}
