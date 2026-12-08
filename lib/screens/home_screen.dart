import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/prestamos_service.dart';
import 'lista_screen.dart';
import 'registro_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.userEmail, this.onLoadInitialLoans});

  final String? userEmail;
  final Future<int> Function()? onLoadInitialLoans;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _cargandoIniciales = false;

  Future<void> _cargarPrestamosIniciales() async {
    setState(() => _cargandoIniciales = true);
    try {
      final loader =
          widget.onLoadInitialLoans ??
          () => PrestamosService().cargarPrestamosIniciales();
      final agregados = await loader();
      if (!mounted) return;
      final mensaje = agregados > 0
          ? 'Se agregaron $agregados préstamos correctamente.'
          : 'Los 15 préstamos ya estaban registrados.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cargar préstamos: $e')),
      );
    } finally {
      if (mounted) setState(() => _cargandoIniciales = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final email = widget.userEmail?.trim();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Préstamos de Libros'),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              try {
                await AuthService.instance.signOut();
              } on FirebaseAuthException catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('No se pudo cerrar sesión: ${error.message}'),
                  ),
                );
              }
            },
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.menu_book_rounded, size: 96, color: color.primary),
                const SizedBox(height: 16),
                Text(
                  'Control de préstamos',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (email != null && email.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Chip(
                      avatar: const Icon(
                        Icons.account_circle_outlined,
                        size: 18,
                      ),
                      label: Text(email),
                    ),
                  ),
                ],
                const SizedBox(height: 36),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Registrar préstamo'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RegistroScreen()),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.list_alt),
                  label: const Text('Ver préstamos'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ListaScreen()),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  icon: _cargandoIniciales
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.playlist_add),
                  label: const Text('Cargar los 15 préstamos'),
                  onPressed:
                      _cargandoIniciales ? null : _cargarPrestamosIniciales,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
