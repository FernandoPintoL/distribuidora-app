import 'package:flutter/material.dart';
import '../../../../models/models.dart';
import '../../../../widgets/map_location_selector.dart';
import '../../../products/widgets/rangos_precio.dart';
import '../../../visitas/widgets/orden_piezas.dart' show AvanceVisitas;
import '../../widgets/prestamo_piezas.dart';

/// Cuántas ventas ya se atendieron y, si son todas, qué falta.
class AvanceEntrega extends StatelessWidget {
  final int hechas;
  final int total;

  const AvanceEntrega({super.key, required this.hechas, required this.total});

  @override
  Widget build(BuildContext context) {
    final completo = hechas >= total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          completo
              ? 'Todas atendidas: falta cerrar la entrega'
              : '$hechas de $total atendidas',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: completo ? RangoEnCarrito.verde(context) : null,
          ),
        ),
        const SizedBox(height: 6),
        AvanceVisitas(hechas: hechas, total: total),
      ],
    );
  }
}

extension VentaEnMapa on Venta {
  bool get tieneMapa =>
      direccionCliente?.latitud != null && direccionCliente?.longitud != null;
}

/// Las ventas en el mapa; al tocar una se abre.
void verVentasEnMapa(BuildContext context, Iterable<Venta> ventas) {
  final puntos = ventas.where((venta) => venta.tieneMapa).toList();
  if (puntos.isEmpty) {
    avisarPrestamo(
      context,
      'Ninguna venta de esta entrega tiene ubicación',
      error: true,
    );
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (mapa) => MapLocationSelector(
        // Solo para mirar: no se elige ninguna ubicación
        onLocationSelected: (_, _, _) => Navigator.pop(mapa),
        additionalLocations: [
          for (final venta in puntos)
            MapLocation(
              latitude: venta.direccionCliente!.latitud!,
              longitude: venta.direccionCliente!.longitud!,
              title: venta.cliente?.nombre ?? 'Venta #${venta.id}',
              subtitle: venta.numero,
              razonSocial: venta.cliente?.razonSocial,
              telefono: venta.cliente?.telefono,
              ventaId: venta.id,
              markerColor: venta.estadoLogisticoColor,
            ),
        ],
        onVentaSelected: (id) => Navigator.pushReplacementNamed(
          mapa,
          '/venta-detalle',
          arguments: id,
        ),
      ),
    ),
  );
}

/// Chofer y entregador de una entrega, en una línea si son la misma persona.
abstract final class EntregaPersonas {
  /// Sin [usuarioId], todos; con él, se omite lo que hace esa persona.
  static List<Widget> datos(Entrega entrega, {int? usuarioId}) {
    final chofer = entrega.chofer;
    final choferNombre = chofer?.nombreCompleto ?? '';
    final entregador = entrega.entregador ?? '';
    final choferId = chofer?.id;
    // Por id; el detalle trae solo el nombre del entregador
    final mismo =
        choferNombre.isNotEmpty &&
        (entrega.entregadorId != null
            ? entrega.entregadorId == choferId
            : entregador == choferNombre);
    final yo = usuarioId != null;

    if (mismo) {
      if (yo && choferId == usuarioId) return const [];
      return [
        PrestamoDato(
          Icons.badge_outlined,
          'Chofer y entregador: $choferNombre',
        ),
      ];
    }
    return [
      if (choferNombre.isNotEmpty && !(yo && choferId == usuarioId))
        PrestamoDato(Icons.badge_outlined, 'Chofer: $choferNombre'),
      if (entregador.isNotEmpty && !(yo && entrega.entregadorId == usuarioId))
        PrestamoDato(Icons.person_outline, 'Entregador: $entregador'),
    ];
  }
}
