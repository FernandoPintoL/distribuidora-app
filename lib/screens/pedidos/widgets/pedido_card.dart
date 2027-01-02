import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../ventas/venta_detalle/cliente_avatar_widget.dart';
import '../../products/widgets/rangos_precio.dart';
import '../helpers/estado_cliente.dart';
import '../helpers/formatters.dart';
import 'pedido_estado_etiqueta.dart';
import 'pedido_piezas.dart';

/// Tarjeta de un pedido en la lista.
class PedidoCard extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback onTap;

  /// Muestra de quién es el pedido, su preventista y quién lo creó. Al propio
  /// cliente no le hace falta.
  final bool conCliente;

  const PedidoCard({
    super.key,
    required this.pedido,
    required this.onTap,
    this.conCliente = false,
  });

  String get _entrega {
    final hora = pedido.horaEntregaSolicitada ?? '';
    return '${pedido.tipoEntrega == 'PICKUP' ? 'Retiro' : 'Entrega'}: '
        '${PedidosFormatters.dia(pedido.fechaEntregaSolicitada!)}'
        '${hora.length >= 5 ? ', ${hora.substring(0, 5)}' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final n = pedido.cantidadItems;
    final entrega = pedido.venta?.entrega;
    // Al cliente se le muestra como compra desde que se aprueba
    final compra = conCliente ? null : EstadoCliente.compraDe(pedido);
    final estado = conCliente ? null : EstadoCliente.dePedido(pedido);
    final preventista = pedido.preventista;
    final creador = pedido.usuarioCreador?.name;

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (!conCliente) ...[
                    Icon(
                      compra == null
                          ? Icons.assignment_outlined
                          : Icons.shopping_bag_outlined,
                      size: 20,
                      color: compra == null
                          ? HomeEstilo.acento(context)
                          : RangoEnCarrito.verde(context),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    compra == null ? 'Pedido #${pedido.id}' : 'Compra #$compra',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: PedidoEstadoEtiqueta(
                        pedido,
                        paraCliente: !conCliente,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Hecho el '
                '${DateFormat('dd/MM/yyyy').format(pedido.fechaCreacion.toLocal())}'
                '${n == 0 ? '' : ' · $n ${n == 1 ? 'producto' : 'productos'}'}',
                style: TextStyle(fontSize: 13, color: suave),
              ),
              if (conCliente) ...[
                const SizedBox(height: 10),
                ClienteAvatarWidget(
                  clienteNombre: pedido.cliente?.nombre,
                  clienteFotoPerfil: pedido.cliente?.fotoPerfil,
                  clienteLocalidad: pedido.cliente?.localidad?.nombre,
                  clienteObservaciones: pedido.direccionEntrega?.observaciones,
                ),
              ],
              const SizedBox(height: 10),
              if (estado?.ayuda case final ayuda? when !estado!.terminado) ...[
                Text(ayuda, style: const TextStyle(fontSize: 14, height: 1.4)),
                const SizedBox(height: 10),
              ],
              if (pedido.fechaEntregaSolicitada != null)
                _dato(
                  context,
                  pedido.tipoEntrega == 'PICKUP'
                      ? Icons.storefront_outlined
                      : Icons.local_shipping_outlined,
                  _entrega,
                ),
              if (pedido.puedeVencer) _buildVencimiento(context),
              if (compra != null)
                _dato(
                  context,
                  Icons.assignment_outlined,
                  'Viene de tu pedido #${pedido.id}',
                ),
              if (conCliente && pedido.esVenta)
                _dato(
                  context,
                  Icons.receipt_long_outlined,
                  'Venta #${pedido.ventaId}'
                  '${entrega == null ? '' : ' · Entrega #${entrega.id}'}',
                ),
              if (conCliente) ...[
                if (preventista != null)
                  _dato(
                    context,
                    Icons.badge_outlined,
                    preventista == creador
                        ? 'Preventista y creador: $preventista'
                        : 'Preventista: $preventista',
                  ),
                if (creador != null && creador != preventista)
                  _dato(context, Icons.edit_outlined, 'Creado por: $creador'),
              ],
              Divider(height: 16, color: HomeEstilo.borde(context)),
              Row(
                children: [
                  Text('Total', style: TextStyle(fontSize: 14, color: suave)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Bs ${pedido.total.toStringAsFixed(2)}',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: HomeEstilo.acento(context),
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: suave),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVencimiento(BuildContext context) {
    final fecha = DateUtils.dateOnly(pedido.fechaVencimiento!.toLocal());
    final hoy = DateUtils.dateOnly(DateTime.now());
    final vencido = fecha.isBefore(hoy);
    return _dato(
      context,
      Icons.event_outlined,
      '${vencido ? 'Venció' : 'Vence'}: '
      '${PedidosFormatters.dia(pedido.fechaVencimiento!)}',
      alerta: fecha.difference(hoy).inDays <= 1,
    );
  }

  Widget _dato(
    BuildContext context,
    IconData icono,
    String texto, {
    bool alerta = false,
  }) {
    final rojo = PedidoAviso.rojo(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            icono,
            size: 18,
            color: alerta ? rojo : HomeEstilo.acento(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 14, color: alerta ? rojo : null),
            ),
          ),
        ],
      ),
    );
  }
}
