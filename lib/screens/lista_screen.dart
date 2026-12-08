import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/prestamos_service.dart';

class ListaScreen extends StatefulWidget {
  const ListaScreen({super.key, this.service});

  final PrestamosRepository? service;

  @override
  State<ListaScreen> createState() => _ListaScreenState();
}

class _ListaScreenState extends State<ListaScreen> {
  static const Duration _cascadeStepDelay = Duration(milliseconds: 75);
  static const Duration _itemAnimDuration = Duration(milliseconds: 380);

  late final PrestamosRepository _service = widget.service ?? PrestamosService();
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  final List<Prestamo> _items = [];
  final Set<String> _initialBatchIds = {};
  final Set<String> _animatedIds = {};

  StreamSubscription<List<Prestamo>>? _subscription;
  List<Prestamo> _latestSnapshot = const [];
  bool _loading = true;
  bool _cargandoIniciales = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _subscription = _service.prestamosStream().listen(
      _onData,
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = error;
        });
      },
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _onData(List<Prestamo> nextItems) {
    if (!mounted) return;
    _latestSnapshot = nextItems;
    _error = null;

    if (_loading) {
      _loading = false;
      _items
        ..clear()
        ..addAll(nextItems);
      _initialBatchIds
        ..clear()
        ..addAll(nextItems.map((e) => e.id));
      setState(() {});
      return;
    }

    _syncItems(nextItems);
  }

  void _syncItems(List<Prestamo> nextItems) {
    final nextIds = nextItems.map((e) => e.id).toSet();

    for (var i = _items.length - 1; i >= 0; i--) {
      if (!nextIds.contains(_items[i].id)) {
        final removed = _items.removeAt(i);
        _animatedIds.remove(removed.id);
        _listKey.currentState?.removeItem(
          i,
          (context, animation) => _buildRemovedItem(removed, animation),
          duration: _itemAnimDuration,
        );
      }
    }

    for (var i = 0; i < nextItems.length; i++) {
      final incoming = nextItems[i];
      final existingIndex = _items.indexWhere((e) => e.id == incoming.id);
      if (existingIndex == -1) {
        _animatedIds.add(incoming.id);
        _items.insert(i, incoming);
        _listKey.currentState?.insertItem(i, duration: _itemAnimDuration);
      } else if (existingIndex == i) {
        _items[i] = incoming;
      } else {
        final moved = _items.removeAt(existingIndex);
        _listKey.currentState?.removeItem(
          existingIndex,
          (_, _) => const SizedBox.shrink(),
          duration: Duration.zero,
        );
        _items.insert(i, incoming.id == moved.id ? incoming : moved);
        _listKey.currentState?.insertItem(i, duration: Duration.zero);
      }
    }

    setState(() {});
  }

  String _fmt(DateTime? d) {
    if (d == null) return '-';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<bool> _confirmar(BuildContext context) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar préstamo'),
        content: const Text('¿Seguro que deseas eliminarlo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _eliminarPorBoton(Prestamo item) async {
    if (!await _confirmar(context)) return;
    if (!mounted) return;
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index != -1) {
      final removed = _items.removeAt(index);
      _animatedIds.remove(removed.id);
      _listKey.currentState?.removeItem(
        index,
        (context, animation) => _buildRemovedItem(removed, animation),
        duration: _itemAnimDuration,
      );
      setState(() {});
    }
    await _ejecutarEliminacion(item.id);
  }

  Future<void> _eliminarPorSwipe(Prestamo item) async {
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index != -1) {
      _items.removeAt(index);
      _animatedIds.remove(item.id);
      _listKey.currentState?.removeItem(
        index,
        (_, _) => const SizedBox.shrink(),
        duration: Duration.zero,
      );
      setState(() {});
    }
    await _ejecutarEliminacion(item.id);
  }

  Future<void> _ejecutarEliminacion(String id) async {
    try {
      await _service.eliminar(id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
      _syncItems(_latestSnapshot);
    }
  }

  Future<void> _marcarDevuelto(Prestamo item, bool valor) async {
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index != -1) {
      setState(() {
        _items[index] = _items[index].copyWith(devuelto: valor);
      });
    }
    try {
      await _service.marcarDevuelto(item.id, valor);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al actualizar: $e')));
      _syncItems(_latestSnapshot);
    }
  }

  Widget _buildRemovedItem(Prestamo item, Animation<double> animation) {
    final slideOut = Tween<Offset>(
      begin: const Offset(1.0, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeInCubic));

    final fadeOut = CurvedAnimation(parent: animation, curve: Curves.easeOut);
    final collapse = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.15, 1.0, curve: Curves.easeInOutCubic),
    );

    return SizeTransition(
      sizeFactor: collapse,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: fadeOut,
        child: SlideTransition(
          position: slideOut,
          child: _PrestamoCardContent(prestamo: item, formatDate: _fmt),
        ),
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    int index,
    Animation<double> animation,
  ) {
    final item = _items[index];
    final shouldCascade =
        _initialBatchIds.contains(item.id) && !_animatedIds.contains(item.id);
    final delay = Duration(
      milliseconds: math.min(index, 12) * _cascadeStepDelay.inMilliseconds,
    );

    final insertSlide = Tween<Offset>(
      begin: const Offset(-0.45, 0.0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
    final insertFade = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOut,
    );
    final insertSize = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );

    return SizeTransition(
      sizeFactor: insertSize,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: insertFade,
        child: SlideTransition(
          position: insertSlide,
          child: _CascadePrestamoCard(
            key: ValueKey(item.id),
            prestamo: item,
            animateOnMount: shouldCascade,
            cascadeDelay: delay,
            onEntranceStarted: () => _animatedIds.add(item.id),
            formatDate: _fmt,
            onToggleDevuelto: (valor) => _marcarDevuelto(item, valor),
            onDeletePressed: () => _eliminarPorBoton(item),
            confirmDismiss: () => _confirmar(context),
            onDismissed: () => _eliminarPorSwipe(item),
          ),
        ),
      ),
    );
  }

  Future<void> _cargarPrestamosIniciales() async {
    setState(() => _cargandoIniciales = true);
    try {
      final agregados = await _service.cargarPrestamosIniciales();
      if (!mounted) return;
      final mensaje = agregados > 0
          ? 'Se agregaron $agregados préstamos correctamente.'
          : 'Los 15 préstamos ya estaban registrados.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(mensaje)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al cargar préstamos: $e')));
    } finally {
      if (mounted) setState(() => _cargandoIniciales = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Préstamos'),
        actions: [
          IconButton(
            tooltip: 'Cargar los 15 préstamos',
            onPressed: _cargandoIniciales ? null : _cargarPrestamosIniciales,
            icon: _cargandoIniciales
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.playlist_add),
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Stack(
          children: [
            AnimatedList(
              key: _listKey,
              padding: const EdgeInsets.all(12),
              initialItemCount: _items.length,
              itemBuilder: _buildItem,
            ),
            IgnorePointer(
              ignoring: _items.isNotEmpty,
              child: AnimatedOpacity(
                opacity: _items.isEmpty ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 240),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Aún no hay préstamos'),
                      const SizedBox(height: 16),
                      FilledButton.tonalIcon(
                        onPressed: _cargandoIniciales
                            ? null
                            : _cargarPrestamosIniciales,
                        icon: const Icon(Icons.playlist_add),
                        label: const Text('Cargar los 15 préstamos'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CascadePrestamoCard extends StatefulWidget {
  const _CascadePrestamoCard({
    super.key,
    required this.prestamo,
    required this.animateOnMount,
    required this.cascadeDelay,
    required this.onEntranceStarted,
    required this.formatDate,
    required this.onToggleDevuelto,
    required this.onDeletePressed,
    required this.confirmDismiss,
    required this.onDismissed,
  });

  final Prestamo prestamo;
  final bool animateOnMount;
  final Duration cascadeDelay;
  final VoidCallback onEntranceStarted;
  final String Function(DateTime?) formatDate;
  final ValueChanged<bool> onToggleDevuelto;
  final VoidCallback onDeletePressed;
  final Future<bool> Function() confirmDismiss;
  final VoidCallback onDismissed;

  @override
  State<_CascadePrestamoCard> createState() => _CascadePrestamoCardState();
}

class _CascadePrestamoCardState extends State<_CascadePrestamoCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  late final Animation<double> _size;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(-0.45, 0.0),
      end: Offset.zero,
    ).animate(curved);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _size = curved;

    widget.onEntranceStarted();
    if (widget.animateOnMount) {
      if (widget.cascadeDelay == Duration.zero) {
        _controller.forward();
      } else {
        _delayTimer = Timer(widget.cascadeDelay, () {
          if (mounted) _controller.forward();
        });
      }
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;

    return SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: Dismissible(
            key: ValueKey('dismiss_${widget.prestamo.id}'),
            direction: DismissDirection.startToEnd,
            movementDuration: const Duration(milliseconds: 250),
            resizeDuration: const Duration(milliseconds: 260),
            confirmDismiss: (_) => widget.confirmDismiss(),
            onDismissed: (_) => widget.onDismissed(),
            background: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: color.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: color.onErrorContainer),
                  const SizedBox(width: 8),
                  Text(
                    'Eliminar',
                    style: TextStyle(
                      color: color.onErrorContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            child: _PrestamoCardContent(
              prestamo: widget.prestamo,
              formatDate: widget.formatDate,
              onToggleDevuelto: widget.onToggleDevuelto,
              onDeletePressed: widget.onDeletePressed,
            ),
          ),
        ),
      ),
    );
  }
}

class _PrestamoCardContent extends StatelessWidget {
  const _PrestamoCardContent({
    required this.prestamo,
    required this.formatDate,
    this.onToggleDevuelto,
    this.onDeletePressed,
  });

  final Prestamo prestamo;
  final String Function(DateTime?) formatDate;
  final ValueChanged<bool>? onToggleDevuelto;
  final VoidCallback? onDeletePressed;

  @override
  Widget build(BuildContext context) {
    final devuelto = prestamo.devuelto;
    return Card(
      child: ListTile(
        leading: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            devuelto ? Icons.check_circle : Icons.schedule,
            key: ValueKey(devuelto),
            color: devuelto ? Colors.green : Colors.orange,
          ),
        ),
        title: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 200),
          style: DefaultTextStyle.of(context).style.merge(
                Theme.of(context).textTheme.titleMedium?.copyWith(
                      decoration: devuelto ? TextDecoration.lineThrough : null,
                    ),
              ),
          child: Text(prestamo.libro),
        ),
        subtitle: Text(
          'Prestado a: ${prestamo.prestatario}\n'
          '${formatDate(prestamo.fechaPrestamo)} → ${formatDate(prestamo.fechaDevolucion)}',
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: devuelto,
              onChanged: onToggleDevuelto == null
                  ? null
                  : (v) => onToggleDevuelto!(v ?? false),
            ),
            IconButton(
              tooltip: 'Eliminar préstamo',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDeletePressed,
            ),
          ],
        ),
      ),
    );
  }
}
