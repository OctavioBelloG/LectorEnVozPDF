import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/book.dart';
import '../../providers/providers.dart';
import '../shell/app_shell.dart';
import 'book_actions.dart';
import 'book_tile.dart';

enum LibraryFilter {
  all('Todos'),
  inProgress('En progreso'),
  notStarted('Sin empezar'),
  finished('Terminados');

  const LibraryFilter(this.label);
  final String label;

  bool matches(Book b) => switch (this) {
        all => true,
        inProgress => b.isReady && b.isStarted && !b.finished,
        notStarted => !b.isStarted && !b.finished,
        finished => b.finished,
      };
}

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  var _filter = LibraryFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final books = ref.watch(booksProvider);
    final query = _search.text.trim().toLowerCase();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Biblioteca',
                          style: theme.textTheme.headlineMedium),
                    ),
                    FilledButton.icon(
                      onPressed: () => BookActions.import(context, ref),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Importar'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Buscar por título…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in LibraryFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.label),
                            selected: _filter == f,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
          ...books.when(
            loading: () => const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('Error: $e')),
              ),
            ],
            data: (all) {
              final list = all
                  .where(_filter.matches)
                  .where((b) =>
                      query.isEmpty || b.title.toLowerCase().contains(query))
                  .toList();
              if (list.isEmpty) {
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(
                      message: all.isEmpty
                          ? 'Tu biblioteca está vacía.\nImporta un PDF para empezar.'
                          : 'Ningún libro coincide.',
                    ),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                      20, 0, 20, AppShell.insetOf(context)),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => BookTile(
                      key: ValueKey(list[i].id),
                      book: list[i],
                      accentIndex: list[i].id,
                    ),
                  ),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: EdgeInsets.fromLTRB(32, 0, 32, AppShell.insetOf(context)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_stories_outlined, size: 56, color: muted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center,
              style: TextStyle(color: muted)),
        ],
      ),
    );
  }
}
