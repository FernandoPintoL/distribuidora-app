import 'package:flutter/material.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../products/widgets/rangos_precio.dart';
import '../helpers/estado_cliente.dart';
import '../helpers/formatters.dart';
import 'pedido_estado_etiqueta.dart';
import 'pedido_piezas.dart';

/// Los pasos desde que el cliente pide hasta que recibe, y por cuál va.
class RecorridoPedido extends StatelessWidget {
  final EstadoCliente estado;
  final int pedidoId;
  final DateTime? pedidoFecha;

  /// null = todavía es solo un pedido.
  final int? compraId;
  final DateTime? compraFecha;
  final bool retiro;

  const RecorridoPedido({
    super.key,
    required this.estado,
    required this.pedidoId,
    this.pedidoFecha,
    this.compraId,
    this.compraFecha,
    required this.retiro,
  });

  static String _con(String texto, DateTime? fecha) =>
      fecha == null ? texto : '$texto · ${PedidosFormatters.dia(fecha)}';

  @override
  Widget build(BuildContext context) {
    final pasos = [
      ('Pedido enviado', _con('Pedido #$pedidoId', pedidoFecha)),
      (
        'Aprobado',
        compraId == null
            ? 'Pasa a ser tu compra'
            : _con('Ya es tu compra #$compraId', compraFecha),
      ),
      retiro
          ? ('Listo para retirar', 'Te esperamos con tus productos')
          : ('En tránsito', 'Sale en el vehículo de reparto'),
      (
        retiro ? 'Retirado' : 'Entregado',
        retiro ? 'Te llevas tus productos' : 'Recibes tus productos',
      ),
    ];
    // Si se cortó, lo que seguía ya no va a pasar
    final cuantos = estado.problema ? estado.paso + 1 : pasos.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          for (final (i, (titulo, detalle)) in pasos.take(cuantos).indexed)
            _buildPaso(
              context,
              i,
              i == estado.paso ? estado.texto : titulo,
              // Lo que se espera de un paso sobra cuando ya se llegó a él
              i <= estado.paso && (i > 1 || i == 1 && compraId == null)
                  ? null
                  : detalle,
              ultimo: i == cuantos - 1,
            ),
        ],
      ),
    );
  }

  Widget _buildPaso(
    BuildContext context,
    int i,
    String titulo,
    String? detalle, {
    required bool ultimo,
  }) {
    final suave = HomeEstilo.textoSuave(context);
    final verde = RangoEnCarrito.verde(context);
    final actual = i == estado.paso;
    final hecho = i < estado.paso || (actual && estado.terminado);
    final (icono, color, lectura) = hecho
        ? (Icons.check_circle, verde, 'Hecho')
        : actual && estado.problema
        ? (Icons.cancel, PedidoAviso.rojo(context), 'Con problema')
        : actual
        ? (
            Icons.radio_button_checked,
            EstadoEtiqueta.colorDe(estado.color),
            'Ahora',
          )
        : (Icons.radio_button_unchecked, suave, 'Falta');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Icon(icono, size: 22, color: color, semanticLabel: lectura),
              if (!ultimo)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: i < estado.paso ? verde : HomeEstilo.borde(context),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1, bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: actual ? FontWeight.w700 : FontWeight.w500,
                      color: actual && estado.problema
                          ? color
                          : i > estado.paso
                          ? suave
                          : null,
                    ),
                  ),
                  if (detalle != null)
                    Text(detalle, style: TextStyle(fontSize: 13, color: suave)),
                  if (actual && estado.ayuda != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        estado.ayuda!,
                        style: const TextStyle(fontSize: 14, height: 1.4),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
