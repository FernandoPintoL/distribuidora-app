import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../helpers/formatters.dart';

/// Estado del pedido, con su color.
class PedidoEstadoEtiqueta extends StatelessWidget {
  final Pedido pedido;

  const PedidoEstadoEtiqueta(this.pedido, {super.key});

  /// Si ya es venta importa el estado de la entrega; si no, el del pedido.
  (String, String?) get _estado {
    final logistico =
        pedido.venta?.estadoLogisticoObj ?? pedido.estadoLogistico;
    return logistico != null
        ? (logistico.nombre, logistico.color)
        : (pedido.estadoNombre, pedido.estadoColor);
  }

  static Color color(String? hex) => EstadoEtiqueta.colorDe(hex);

  @override
  Widget build(BuildContext context) {
    final (nombre, color) = _estado;
    return EstadoEtiqueta(nombre, color);
  }
}

/// Un estado con el color que le da el servidor ("#RRGGBB").
class EstadoEtiqueta extends StatelessWidget {
  final String nombre;
  final String? color;

  const EstadoEtiqueta(this.nombre, this.color, {super.key});

  static Color colorDe(String? hex) {
    try {
      return PedidosFormatters.hexToColor(hex ?? '');
    } on FormatException {
      return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final tono = colorDe(color);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tono.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        nombre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          // El color del estado solo no contrasta con su fondo
          color: Color.lerp(tono, oscuro ? Colors.white : Colors.black, 0.45),
        ),
      ),
    );
  }
}
