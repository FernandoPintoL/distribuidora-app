import 'package:flutter/widgets.dart';

/// Navegación al carrito sin apilar copias.
///
/// Si ya hay un CarritoScreen abierto debajo (p. ej. editando una proforma:
/// carrito → botón + → productos), "ir al carrito" vuelve a ese en lugar de
/// abrir otro encima. Así hay un solo carrito y el aviso de "descartar cambios"
/// solo aparece al salir de verdad del carrito.
class NavegacionCarrito {
  NavegacionCarrito._();

  static int _abiertos = 0;

  /// Lo llama CarritoScreen en initState / dispose.
  static void registrarAbierto() => _abiertos++;
  static void registrarCerrado() => _abiertos = _abiertos > 0 ? _abiertos - 1 : 0;

  static bool get hayCarritoAbierto => _abiertos > 0;

  static void abrir(BuildContext context) {
    if (hayCarritoAbierto) {
      Navigator.of(context).popUntil(ModalRoute.withName('/carrito'));
    } else {
      Navigator.of(context).pushNamed('/carrito');
    }
  }
}
