import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:provider/provider.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../../services/location_service.dart';
import '../../cliente/widgets/home/filtro_chip.dart';
import 'prestamo_piezas.dart' show avisarPrestamo;

/// Desde dónde se ordenan las ventas, de la más cercana a la más lejana.
enum Cerca {
  almacen('Cerca del almacén', 'del almacén', Icons.warehouse_outlined),
  mi('Cerca de mí', 'de ti', Icons.my_location);

  final String nombre;
  final String de;
  final IconData icono;
  const Cerca(this.nombre, this.de, this.icono);

  /// El punto desde donde medir; si no se pudo saber, avisa y da null.
  Future<LatLng?> ubicar(BuildContext context) async {
    final LatLng? desde;
    if (this == almacen) {
      desde = await context.read<EntregaProvider>().obtenerPuntoSalida();
    } else {
      final yo = await LocationService().getCurrentLocation(
        accuracy: LocationAccuracy.high,
        timeout: const Duration(seconds: 8),
      );
      desde = yo == null ? null : LatLng(yo.latitude, yo.longitude);
    }
    if (desde == null && context.mounted) {
      avisarPrestamo(
        context,
        this == almacen
            ? 'No se pudo obtener la ubicación del almacén'
            : 'No se pudo saber dónde estás. Activa la ubicación del teléfono',
        error: true,
      );
    }
    return desde;
  }
}

/// Una venta con su número en el orden y, si es por cercanía, a cuántos metros
/// queda en línea recta.
typedef Parada = ({int numero, Venta venta, int? metros});

/// Las [ventas], que deben tener ubicación, de la más cercana a la más lejana.
/// En línea recta: es inmediato y no se paga a Google.
List<Parada> paradasPorCercania(Iterable<Venta> ventas, LatLng desde) {
  LatLng lugar(Venta venta) => LatLng(
    venta.direccionCliente!.latitud!,
    venta.direccionCliente!.longitud!,
  );
  final porMetros = [
    for (final venta in ventas)
      (
        venta,
        Geolocator.distanceBetween(
          desde.latitude,
          desde.longitude,
          lugar(venta).latitude,
          lugar(venta).longitude,
        ).round(),
      ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  final paradas = <Parada>[];
  for (final (venta, metros) in porMetros) {
    final anterior = paradas.lastOrNull;
    // Las del mismo lugar son una sola parada
    final numero = anterior == null
        ? 1
        : lugar(anterior.venta) == lugar(venta)
        ? anterior.numero
        : anterior.numero + 1;
    paradas.add((numero: numero, venta: venta, metros: metros));
  }
  return paradas;
}

/// Píldoras para ordenar por cercanía.
class CercaFiltro extends StatelessWidget {
  final Cerca? elegida;

  /// null = apagadas, mientras se averigua la ubicación.
  final ValueChanged<Cerca>? onElegir;

  const CercaFiltro({super.key, required this.elegida, required this.onElegir});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final cerca in Cerca.values)
          FiltroChip(
            nombre: cerca.nombre,
            icono: cerca.icono,
            activo: cerca == elegida,
            onTap: () => onElegir?.call(cerca),
          ),
      ],
    ),
  );
}
