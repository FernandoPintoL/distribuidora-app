import 'package:flutter_test/flutter_test.dart';
import 'package:distribuidora/models/prestamo_cliente.dart';
import 'package:distribuidora/models/prestamo_evento.dart';
import 'package:distribuidora/models/prestamo_proveedor.dart';
import 'package:distribuidora/screens/chofer/widgets/prestamo_vista.dart';

void main() {
  final tipos = <String, dynamic Function(Map<String, dynamic>)>{
    'cliente': PrestamoCliente.fromJson,
    'evento': PrestamoEvento.fromJson,
    'proveedor': PrestamoProveedor.fromJson,
  };

  for (final MapEntry(key: tipo, value: leer) in tipos.entries) {
    test('la referencia del servidor llega a la vista ($tipo)', () {
      String referencia(Map<String, dynamic> json) =>
          PrestamoVista(leer({'id': 1, ...json}), tipo).referencia;

      expect(referencia({'referencia': ' ANT-0045 '}), 'ANT-0045');
      // Sin referencia, o con un servidor que todavía no la manda
      expect(referencia({'referencia': null}), '');
      expect(referencia({}), '');
    });
  }
}
