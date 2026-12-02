import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import '../../shared/widgets/floating_nav_bar.dart';
import '../../shared/widgets/mini_player.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../settings/settings_screen.dart';

/// Pestaña seleccionada del shell (permite que Inicio abra la Biblioteca).
final shellTabProvider = NotifierProvider<ShellTab, int>(ShellTab.new);

class ShellTab extends Notifier<int> {
  @override
  int build() => 0;
  void select(int i) => state = i;
}

/// Contenedor principal con las 3 pestañas, el mini-reproductor y la barra
/// flotante.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  /// Espacio al fondo de cada pestaña para que la barra flotante no tape
  /// contenido (sin mini-reproductor).
  static const bottomInset = 110.0;

  /// Espacio inferior real, contando el mini-reproductor si está visible.
  static double insetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ShellInset>()?.value ??
      bottomInset;

  static const _items = [
    FloatingNavItem(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Inicio',
    ),
    FloatingNavItem(
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      label: 'Biblioteca',
    ),
    FloatingNavItem(
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: 'Ajustes',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(shellTabProvider);
    final hasBook =
        ref.watch(readerStateProvider.select((s) => s.valueOrNull?.hasBook)) ??
            false;
    final inset = bottomInset + (hasBook ? MiniPlayer.height + 10 : 0);

    return Scaffold(
      extendBody: true,
      body: _ShellInset(
        value: inset,
        child: IndexedStack(
          index: index,
          children: const [HomeScreen(), LibraryScreen(), SettingsScreen()],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasBook) ...[
              const MiniPlayer(),
              const SizedBox(height: 10),
            ],
            FloatingNavBar(
              items: _items,
              currentIndex: index,
              onTap: ref.read(shellTabProvider.notifier).select,
            ),
          ],
        ),
      ),
    );
  }
}

class _ShellInset extends InheritedWidget {
  const _ShellInset({required this.value, required super.child});
  final double value;

  @override
  bool updateShouldNotify(_ShellInset old) => old.value != value;
}
