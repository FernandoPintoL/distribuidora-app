import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../models/models.dart';
import '../../../pedidos/helpers/estado_cliente.dart';
import '../../../pedidos/widgets/pedido_estado_etiqueta.dart';
import 'home_estilo.dart';

/// Últimos pedidos del cliente. Con [pedidos] en null muestra la carga.
class HomePedidosRecientes extends StatelessWidget {
  final List<Pedido>? pedidos;
  final ValueChanged<Pedido> onAbrir;

  const HomePedidosRecientes({
    super.key,
    required this.pedidos,
    required this.onAbrir,
  });

  @override
  Widget build(BuildContext context) {
    final lista = pedidos;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
      decoration: HomeEstilo.tarjeta(context),
      clipBehavior: Clip.antiAlias,
      child: lista == null
          ? SizedBox(
              height: 88,
              child: Center(
                child: CircularProgressIndicator(
                  color: HomeEstilo.acento(context),
                ),
              ),
            )
          : Material(
              color: Colors.transparent,
              child: Column(
                children: [
                  for (final (i, pedido) in lista.indexed) ...[
                    if (i > 0)
                      Divider(height: 1, color: HomeEstilo.borde(context)),
                    _PedidoFila(pedido: pedido, onTap: () => onAbrir(pedido)),
                  ],
                ],
              ),
            ),
    );
  }
}

class _PedidoFila extends StatelessWidget {
  final Pedido pedido;
  final VoidCallback onTap;

  const _PedidoFila({required this.pedido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final compra = EstadoCliente.compraDe(pedido);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: HomeEstilo.fondoSuave(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                compra == null
                    ? Icons.assignment_outlined
                    : Icons.shopping_bag_outlined,
                color: HomeEstilo.acento(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    compra == null ? 'Pedido #${pedido.id}' : 'Compra #$compra',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: suave),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Bs ${pedido.total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PedidoEstadoEtiqueta(pedido, paraCliente: true),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('dd/MM/yyyy').format(pedido.fechaCreacion),
                    style: TextStyle(fontSize: 12, color: suave),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
