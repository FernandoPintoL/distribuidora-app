import 'package:flutter/material.dart';
import '../../../models/pedido.dart';
import '../../../services/pedido_service.dart';
import '../helpers/estado_cliente.dart';
import '../helpers/formatters.dart';
import 'pedido_piezas.dart';

/// Avisa si el cliente ya tiene pedidos por recibir, y para qué día es cada
/// uno, también los atrasados. Sin pedidos, mientras carga o si falla, no ocupa lugar.
class PedidosPrevios extends StatefulWidget {
  final int clienteId;

  /// Los que ya se trajeron. null = los pide al abrirse.
  final List<Pedido>? pedidos;

  /// El que se está editando: no es otro pedido.
  final int? excepto;

  /// Lo lee el propio cliente, no quien lo atiende.
  final bool propio;
  final EdgeInsets margen;
  final PedidoService? servicio;

  const PedidosPrevios({
    super.key,
    required this.clienteId,
    required this.propio,
    this.pedidos,
    this.excepto,
    this.margen = EdgeInsets.zero,
    this.servicio,
  });

  @override
  State<PedidosPrevios> createState() => _PedidosPreviosState();
}

class _PedidosPreviosState extends State<PedidosPrevios> {
  /// "Para hoy" → [120, 121], por fecha: primero los atrasados.
  Map<String, List<int>> _porDia = const {};

  @override
  void initState() {
    super.initState();
    final pedidos = widget.pedidos;
    if (pedidos == null) {
      _cargar();
    } else {
      _porDia = _agrupar(pedidos);
    }
  }

  Future<void> _cargar() async {
    final pedidos = await (widget.servicio ?? PedidoService())
        .getPedidosPorRecibir(widget.clienteId);
    if (mounted) setState(() => _porDia = _agrupar(pedidos));
  }

  Map<String, List<int>> _agrupar(List<Pedido> pedidos) {
    final pendientes = pedidos.where((pedido) {
      final estado = EstadoCliente.dePedido(pedido);
      return pedido.id != widget.excepto &&
          pedido.fechaEntregaSolicitada != null &&
          !estado.terminado &&
          !estado.problema;
    }).toList()..sort(
      (a, b) => a.fechaEntregaSolicitada!.compareTo(b.fechaEntregaSolicitada!),
    );
    final hoy = DateUtils.dateOnly(DateTime.now());
    final porDia = <String, List<int>>{};
    for (final pedido in pendientes) {
      final fecha = pedido.fechaEntregaSolicitada!.toLocal();
      final dia = PedidosFormatters.dia(fecha);
      porDia
          .putIfAbsent(
            fecha.isBefore(hoy) ? 'Atrasado, era para $dia' : 'Para $dia',
            () => [],
          )
          .add(pedido.id);
    }
    return porDia;
  }

  @override
  Widget build(BuildContext context) {
    if (_porDia.isEmpty) return const SizedBox.shrink();
    final cuantos = _porDia.values.expand((ids) => ids).length;
    final quien = widget.propio ? 'Ya tienes' : 'Este cliente ya tiene';

    return Padding(
      padding: widget.margen,
      child: PedidoAviso(
        icono: Icons.event_note_outlined,
        titulo: cuantos == 1
            ? '$quien 1 pedido registrado'
            : '$quien $cuantos pedidos registrados',
        texto: [
          for (final MapEntry(key: dia, value: ids) in _porDia.entries)
            '$dia: ${ids.map((id) => '#$id').join(', ')}',
        ].join('\n'),
      ),
    );
  }
}
