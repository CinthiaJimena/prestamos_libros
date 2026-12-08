import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prestamos_libros/screens/home_screen.dart';
import 'package:prestamos_libros/screens/lista_screen.dart';
import 'package:prestamos_libros/screens/login_screen.dart';
import 'package:prestamos_libros/screens/registro_screen.dart';
import 'package:prestamos_libros/services/prestamos_service.dart';

class _FakePrestamosRepository implements PrestamosRepository {
  _FakePrestamosRepository(List<Prestamo> initial)
    : _items = List<Prestamo>.from(initial) {
    _controller.onListen = () => _controller.add(List<Prestamo>.from(_items));
  }

  final StreamController<List<Prestamo>> _controller =
      StreamController<List<Prestamo>>.broadcast();
  final List<Prestamo> _items;
  final List<String> deletedIds = [];

  @override
  Stream<List<Prestamo>> prestamosStream() => _controller.stream;

  @override
  Future<void> eliminar(String id) async {
    deletedIds.add(id);
    _items.removeWhere((e) => e.id == id);
    _controller.add(List<Prestamo>.from(_items));
  }

  @override
  Future<void> marcarDevuelto(String id, bool valor) async {
    final idx = _items.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(devuelto: valor);
      _controller.add(List<Prestamo>.from(_items));
    }
  }

  @override
  Future<int> cargarPrestamosIniciales() async => 0;

  void dispose() {
    _controller.close();
  }
}

List<Prestamo> _samplePrestamos() => [
  Prestamo(
    id: '1',
    libro: 'Cien años de soledad',
    autor: 'Gabriel García Márquez',
    prestatario: 'Ana',
    telefono: '5512345678',
    fechaPrestamo: DateTime(2026, 11, 1),
    fechaDevolucion: DateTime(2026, 11, 15),
    devuelto: false,
    createdAt: DateTime(2026, 11, 3),
  ),
  Prestamo(
    id: '2',
    libro: 'Pedro Páramo',
    autor: 'Juan Rulfo',
    prestatario: 'Luis',
    telefono: '5587654321',
    fechaPrestamo: DateTime(2026, 11, 2),
    fechaDevolucion: DateTime(2026, 11, 16),
    devuelto: false,
    createdAt: DateTime(2026, 11, 2),
  ),
  Prestamo(
    id: '3',
    libro: 'Rayuela',
    autor: 'Julio Cortázar',
    prestatario: 'Sofía',
    telefono: '5511223344',
    fechaPrestamo: DateTime(2026, 11, 3),
    fechaDevolucion: DateTime(2026, 11, 17),
    devuelto: true,
    createdAt: DateTime(2026, 11, 1),
  ),
];

void main() {
  Widget createApp() => const MaterialApp(home: HomeScreen());

  testWidgets('muestra las acciones principales', (tester) async {
    await tester.pumpWidget(createApp());

    expect(find.text('Control de préstamos'), findsOneWidget);
    expect(find.text('Registrar préstamo'), findsOneWidget);
    expect(find.text('Ver préstamos'), findsOneWidget);
    expect(find.text('Cargar los 15 préstamos'), findsOneWidget);
  });

  testWidgets('permite cargar los 15 préstamos desde HomeScreen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(onLoadInitialLoans: () async => 15),
      ),
    );

    await tester.tap(find.text('Cargar los 15 préstamos'));
    await tester.pumpAndSettle();

    expect(
      find.text('Se agregaron 15 préstamos correctamente.'),
      findsOneWidget,
    );
  });

  testWidgets('abre el formulario para registrar un préstamo', (tester) async {
    await tester.pumpWidget(createApp());
    await tester.tap(find.text('Registrar préstamo'));
    await tester.pumpAndSettle();

    expect(find.byType(RegistroScreen), findsOneWidget);
    expect(find.text('Libro *'), findsOneWidget);
    expect(find.text('Prestado a *'), findsOneWidget);
  });

  testWidgets('permite cambiar entre iniciar sesión y crear cuenta', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('Iniciar sesión'), findsNWidgets(2));
    await tester.ensureVisible(find.text('¿No tienes cuenta? Regístrate'));
    await tester.tap(find.text('¿No tienes cuenta? Regístrate'));
    await tester.pumpAndSettle();

    expect(find.text('Crear cuenta'), findsNWidgets(2));
    expect(find.text('Confirmar contraseña'), findsOneWidget);
  });

  testWidgets('valida campos vacíos y alterna visibilidad en LoginScreen', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.widgetWithText(FilledButton, 'Iniciar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('Ingresa tu correo electrónico'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña'), findsOneWidget);

    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(find.byTooltip('Ocultar contraseña'), findsOneWidget);
  });

  testWidgets('muestra y ejecuta el botón de acceso con Google', (
    tester,
  ) async {
    var googleCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onGoogleSignIn: () async {
            googleCalled = true;
          },
        ),
      ),
    );

    expect(find.text('Continuar con Google'), findsOneWidget);
    await tester.ensureVisible(find.text('Continuar con Google'));
    await tester.tap(find.text('Continuar con Google'));
    await tester.pump();

    expect(googleCalled, isTrue);
  });

  testWidgets('despliega los préstamos en cascada hacia la derecha', (
    tester,
  ) async {
    final repo = _FakePrestamosRepository(_samplePrestamos());
    addTearDown(repo.dispose);

    await tester.pumpWidget(MaterialApp(home: ListaScreen(service: repo)));
    await tester.pump();

    // Avanza ligeramente para iniciar el primer elemento antes que el tercero.
    await tester.pump(const Duration(milliseconds: 30));

    final firstCardStartX = tester
        .getTopLeft(find.text('Cien años de soledad'))
        .dx;
    final thirdCardStart = find.text('Rayuela');
    expect(thirdCardStart, findsOneWidget);

    await tester.pumpAndSettle();

    final firstCardFinalX = tester
        .getTopLeft(find.text('Cien años de soledad'))
        .dx;
    expect(firstCardFinalX, greaterThan(firstCardStartX));
  });

  testWidgets(
    'al eliminar un préstamo se desplaza a la derecha y los de abajo suben',
    (tester) async {
      final repo = _FakePrestamosRepository(_samplePrestamos());
      addTearDown(repo.dispose);

      await tester.pumpWidget(MaterialApp(home: ListaScreen(service: repo)));
      await tester.pump();
      await tester.pumpAndSettle();

      final top1 = tester.getTopLeft(find.text('Cien años de soledad'));
      final top2 = tester.getTopLeft(find.text('Pedro Páramo'));
      expect(top2.dy, greaterThan(top1.dy));

      await tester.tap(find.byTooltip('Eliminar préstamo').first);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));

      final mid1 = tester.getTopLeft(find.text('Cien años de soledad'));
      final mid2 = tester.getTopLeft(find.text('Pedro Páramo'));
      expect(mid1.dx, greaterThan(top1.dx));
      expect(mid2.dy, lessThan(top2.dy));

      await tester.pumpAndSettle();

      expect(repo.deletedIds, ['1']);
      expect(find.text('Cien años de soledad'), findsNothing);
      final final2 = tester.getTopLeft(find.text('Pedro Páramo'));
      expect(final2.dy, moreOrLessEquals(top1.dy, epsilon: 1.0));
    },
  );
}
