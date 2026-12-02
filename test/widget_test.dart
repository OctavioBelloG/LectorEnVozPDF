import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lector/app.dart';
import 'package:lector/core/theme/theme_controller.dart';
import 'package:lector/data/models/book.dart';
import 'package:lector/data/repositories/stats_repository.dart';
import 'package:lector/providers/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('El shell muestra las 3 pestañas y alterna el tema',
      (tester) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'light'});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        // Sin SQLite en tests de widgets: biblioteca y estadísticas vacías.
        booksProvider.overrideWith((ref) => Stream.value(const <Book>[])),
        statsProvider
            .overrideWith((ref) => Stream.value(ListeningStats.empty)),
      ],
      child: const LectorApp(),
    ));

    await tester.pump();
    expect(find.text('Continuar escuchando'), findsOneWidget);
    expect(find.text('Aún no hay libros'), findsOneWidget);
    expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
        Brightness.light);

    await tester.tap(find.byTooltip('Cambiar a modo oscuro'));
    await tester.pumpAndSettle();
    expect(prefs.getString('theme_mode'), 'dark');

    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();
    expect(find.text('Tema'), findsOneWidget);
    expect(find.text('Estadísticas'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Biblioteca'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu biblioteca está vacía'), findsOneWidget);
  });
}
