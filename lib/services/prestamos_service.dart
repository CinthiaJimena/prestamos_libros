import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class Prestamo {
  const Prestamo({
    required this.id,
    required this.libro,
    required this.autor,
    required this.prestatario,
    required this.telefono,
    required this.fechaPrestamo,
    required this.fechaDevolucion,
    required this.devuelto,
    required this.createdAt,
  });

  final String id;
  final String libro;
  final String autor;
  final String prestatario;
  final String telefono;
  final DateTime? fechaPrestamo;
  final DateTime? fechaDevolucion;
  final bool devuelto;
  final DateTime? createdAt;

  factory Prestamo.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Prestamo(
      id: doc.id,
      libro: (d['libro'] as String?) ?? '',
      autor: (d['autor'] as String?) ?? '',
      prestatario: (d['prestatario'] as String?) ?? '',
      telefono: (d['telefono'] as String?) ?? '',
      fechaPrestamo: (d['fechaPrestamo'] as Timestamp?)?.toDate(),
      fechaDevolucion: (d['fechaDevolucion'] as Timestamp?)?.toDate(),
      devuelto: d['devuelto'] == true,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Prestamo copyWith({bool? devuelto}) {
    return Prestamo(
      id: id,
      libro: libro,
      autor: autor,
      prestatario: prestatario,
      telefono: telefono,
      fechaPrestamo: fechaPrestamo,
      fechaDevolucion: fechaDevolucion,
      devuelto: devuelto ?? this.devuelto,
      createdAt: createdAt,
    );
  }
}

abstract class PrestamosRepository {
  Stream<List<Prestamo>> prestamosStream();
  Future<void> marcarDevuelto(String id, bool valor);
  Future<void> eliminar(String id);
  Future<int> cargarPrestamosIniciales();
}

class PrestamosService implements PrestamosRepository {
  final CollectionReference<Map<String, dynamic>> _col = FirebaseFirestore
      .instance
      .collection('prestamos');

  String get _ownerUid {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Debes iniciar sesión para acceder a los préstamos.');
    }
    return user.uid;
  }

  Future<void> agregar({
    required String libro,
    required String autor,
    required String prestatario,
    required String telefono,
    required DateTime fechaPrestamo,
    required DateTime fechaDevolucion,
  }) {
    return _col.add({
      'libro': libro.trim(),
      'autor': autor.trim(),
      'prestatario': prestatario.trim(),
      'telefono': telefono.trim(),
      'fechaPrestamo': Timestamp.fromDate(fechaPrestamo),
      'fechaDevolucion': Timestamp.fromDate(fechaDevolucion),
      'devuelto': false,
      'createdAt': FieldValue.serverTimestamp(),
      'ownerUid': _ownerUid,
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> stream() =>
      _col.where('ownerUid', isEqualTo: _ownerUid).snapshots();

  @override
  Stream<List<Prestamo>> prestamosStream() {
    return stream().map((snap) {
      final items = snap.docs.map(Prestamo.fromSnapshot).toList();
      items.sort((a, b) {
        final aCreated = a.createdAt;
        final bCreated = b.createdAt;
        if (aCreated == null && bCreated != null) return 1;
        if (bCreated == null && aCreated != null) return -1;
        final cmp = (aCreated != null && bCreated != null)
            ? bCreated.compareTo(aCreated)
            : 0;
        if (cmp != 0) return cmp;
        final aFecha = a.fechaPrestamo;
        final bFecha = b.fechaPrestamo;
        if (aFecha != null && bFecha != null) {
          return aFecha.compareTo(bFecha);
        }
        return a.id.compareTo(b.id);
      });
      return items;
    });
  }

  @override
  Future<void> marcarDevuelto(String id, bool valor) =>
      _col.doc(id).update({'devuelto': valor});

  @override
  Future<void> eliminar(String id) => _col.doc(id).delete();

  static final List<Map<String, Object>> _prestamosIniciales = [
    {
      'libro': 'Cien años de soledad',
      'autor': 'Gabriel García Márquez',
      'prestatario': 'Carlos Ramírez Soto',
      'telefono': '4271234501',
      'fechaPrestamo': DateTime(2026, 11, 2),
      'fechaDevolucion': DateTime(2026, 11, 16),
    },
    {
      'libro': 'El laberinto de la soledad',
      'autor': 'Octavio Paz',
      'prestatario': 'Ana Lucía Torres',
      'telefono': '4271234502',
      'fechaPrestamo': DateTime(2026, 11, 3),
      'fechaDevolucion': DateTime(2026, 11, 17),
    },
    {
      'libro': 'Pedro Páramo',
      'autor': 'Juan Rulfo',
      'prestatario': 'Miguel Ángel Herrera',
      'telefono': '4421234503',
      'fechaPrestamo': DateTime(2026, 11, 4),
      'fechaDevolucion': DateTime(2026, 11, 18),
    },
    {
      'libro': 'Don Quijote de la Mancha',
      'autor': 'Miguel de Cervantes',
      'prestatario': 'Fernanda Morales Díaz',
      'telefono': '4271234504',
      'fechaPrestamo': DateTime(2026, 11, 5),
      'fechaDevolucion': DateTime(2026, 11, 19),
    },
    {
      'libro': 'El principito',
      'autor': 'Antoine de Saint-Exupéry',
      'prestatario': 'Luis Enrique Vargas',
      'telefono': '4421234505',
      'fechaPrestamo': DateTime(2026, 11, 6),
      'fechaDevolucion': DateTime(2026, 11, 20),
    },
    {
      'libro': '1984',
      'autor': 'George Orwell',
      'prestatario': 'Daniela Cruz Medina',
      'telefono': '4271234506',
      'fechaPrestamo': DateTime(2026, 11, 9),
      'fechaDevolucion': DateTime(2026, 11, 23),
    },
    {
      'libro': 'Rayuela',
      'autor': 'Julio Cortázar',
      'prestatario': 'Jorge Alberto Núñez',
      'telefono': '4421234507',
      'fechaPrestamo': DateTime(2026, 11, 10),
      'fechaDevolucion': DateTime(2026, 11, 24),
    },
    {
      'libro': 'La sombra del viento',
      'autor': 'Carlos Ruiz Zafón',
      'prestatario': 'Paola Jiménez Ruiz',
      'telefono': '4271234508',
      'fechaPrestamo': DateTime(2026, 11, 11),
      'fechaDevolucion': DateTime(2026, 11, 25),
    },
    {
      'libro': 'Crónica de una muerte anunciada',
      'autor': 'Gabriel García Márquez',
      'prestatario': 'Ricardo Salazar Peña',
      'telefono': '4421234509',
      'fechaPrestamo': DateTime(2026, 11, 12),
      'fechaDevolucion': DateTime(2026, 11, 26),
    },
    {
      'libro': 'Como agua para chocolate',
      'autor': 'Laura Esquivel',
      'prestatario': 'Valeria Castillo Ortega',
      'telefono': '4271234510',
      'fechaPrestamo': DateTime(2026, 11, 13),
      'fechaDevolucion': DateTime(2026, 11, 27),
    },
    {
      'libro': 'Fahrenheit 451',
      'autor': 'Ray Bradbury',
      'prestatario': 'Emiliano Guerrero Lara',
      'telefono': '4421234511',
      'fechaPrestamo': DateTime(2026, 11, 16),
      'fechaDevolucion': DateTime(2026, 11, 30),
    },
    {
      'libro': 'El túnel',
      'autor': 'Ernesto Sabato',
      'prestatario': 'Sofía Navarro Becerra',
      'telefono': '4271234512',
      'fechaPrestamo': DateTime(2026, 11, 17),
      'fechaDevolucion': DateTime(2026, 12, 1),
    },
    {
      'libro': 'Ficciones',
      'autor': 'Jorge Luis Borges',
      'prestatario': 'Andrés Mendoza Rivas',
      'telefono': '4421234513',
      'fechaPrestamo': DateTime(2026, 11, 18),
      'fechaDevolucion': DateTime(2026, 12, 2),
    },
    {
      'libro': 'Los de abajo',
      'autor': 'Mariano Azuela',
      'prestatario': 'Karen Itzel Ibarra',
      'telefono': '4271234514',
      'fechaPrestamo': DateTime(2026, 11, 19),
      'fechaDevolucion': DateTime(2026, 12, 3),
    },
    {
      'libro': 'Aura',
      'autor': 'Carlos Fuentes',
      'prestatario': 'Diego Armando Franco',
      'telefono': '4421234515',
      'fechaPrestamo': DateTime(2026, 11, 20),
      'fechaDevolucion': DateTime(2026, 12, 4),
    },
  ];

  /// Carga en lote los 15 préstamos iniciales para el usuario autenticado,
  /// omitiendo registros que ya existan con el mismo libro y prestatario.
  @override
  Future<int> cargarPrestamosIniciales() async {
    final uid = _ownerUid;
    final existentes = await _col.where('ownerUid', isEqualTo: uid).get();
    final clavesExistentes = existentes.docs.map((doc) {
      final data = doc.data();
      return '${data['libro'] ?? ''}|${data['prestatario'] ?? ''}';
    }).toSet();

    final batch = FirebaseFirestore.instance.batch();
    var agregados = 0;
    for (final item in _prestamosIniciales) {
      final clave = '${item['libro']}|${item['prestatario']}';
      if (clavesExistentes.contains(clave)) continue;
      final docRef = _col.doc();
      batch.set(docRef, {
        'libro': item['libro'],
        'autor': item['autor'],
        'prestatario': item['prestatario'],
        'telefono': item['telefono'],
        'fechaPrestamo': Timestamp.fromDate(item['fechaPrestamo']! as DateTime),
        'fechaDevolucion': Timestamp.fromDate(
          item['fechaDevolucion']! as DateTime,
        ),
        'devuelto': false,
        'createdAt': FieldValue.serverTimestamp(),
        'ownerUid': uid,
      });
      agregados++;
    }

    if (agregados > 0) {
      await batch.commit();
    }
    return agregados;
  }
}
