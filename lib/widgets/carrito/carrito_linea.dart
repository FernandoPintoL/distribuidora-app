import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../screens/carrito/carrito_helpers.dart';
import '../../screens/cliente/widgets/home/home_estilo.dart';
import '../../screens/products/producto_detalle_screen.dart';
import '../../screens/products/widgets/control_carrito.dart';
import '../../screens/products/widgets/producto_miniatura.dart';
import '../../screens/products/widgets/rangos_precio.dart';

/// Un producto del carrito: foto, precio, cantidad y subtotal.
///
/// Con [soloLectura] (resumen del pedido) no se puede cambiar nada.
class CarritoLinea extends StatelessWidget {
  final CarritoItem item;
  final bool esPreventista;
  final bool soloLectura;

  const CarritoLinea({
    super.key,
    required this.item,
    required this.esPreventista,
    this.soloLectura = false,
  });

  @override
  Widget build(BuildContext context) {
    final producto = item.producto;
    final detalle = context.watch<CarritoProvider>().obtenerDetalleConRango(
      producto.id,
    );

    if (soloLectura) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ProductoMiniatura(producto: producto, lado: 56),
                const SizedBox(width: 12),
                Expanded(child: _buildDatos(context, detalle)),
                const SizedBox(width: 8),
                Text(
                  'Bs ${item.subtotal.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (item.cantidadExcedida > 0) _buildSinStock(context),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProductoDetalleScreen(producto: producto),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProductoMiniatura(producto: producto, lado: 72),
                      const SizedBox(width: 12),
                      Expanded(child: _buildDatos(context, detalle)),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _eliminar(context),
                tooltip: 'Eliminar del carrito',
                icon: const Icon(Icons.close, size: 20),
                color: HomeEstilo.textoSuave(context),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                SizedBox(width: 144, child: ControlCarrito(producto: producto)),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Bs ${item.subtotal.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (item.cantidadExcedida > 0) _buildSinStock(context),
          if (detalle != null && detalle.tieneOportunidadAhorro)
            _buildAhorro(context, detalle),
        ],
      ),
    );
  }

  Widget _buildDatos(BuildContext context, DetalleCarritoConRango? detalle) {
    final producto = item.producto;
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final normal = producto.precioVentaFinal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          producto.nombre,
          maxLines: soloLectura ? 4 : 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              soloLectura
                  ? '${item.cantidad} × Bs ${item.precioUnitario.toStringAsFixed(2)}'
                  : 'Bs ${item.precioUnitario.toStringAsFixed(2)} c/u',
              style: suave.copyWith(
                fontWeight: FontWeight.w600,
                color: HomeEstilo.acento(context),
              ),
            ),
            if (item.precioUnitario < normal)
              Text(
                'Bs ${normal.toStringAsFixed(2)}',
                style: suave.copyWith(decoration: TextDecoration.lineThrough),
              ),
          ],
        ),
        // En el carrito el siguiente rango va en el aviso de abajo
        RangoEnCarrito(detalle: detalle, conSiguiente: soloLectura),
        if (esPreventista)
          Text(
            'SKU: ${producto.sku ?? producto.codigo} · Stock: ${item.cantidadDisponible}',
            style: suave,
          ),
        for (final componente in _componentes()) Text(componente, style: suave),
      ],
    );
  }

  /// Lo que lleva el combo: lo elegido o, si no se sabe, lo obligatorio.
  List<String> _componentes() {
    if (!item.producto.esCombo) return const [];
    final composicion = item.producto.comboItems ?? const <ComboItem>[];
    final elegidos = item.comboItemsSeleccionados;

    String linea(ComboItem c, num cantidad) {
      final total = cantidad * item.cantidad;
      final texto = total == total.roundToDouble() ? total.toInt() : total;
      return '$texto × ${c.productoNombre ?? c.producto?.nombre ?? 'Producto'}';
    }

    if (elegidos == null || elegidos.isEmpty) {
      return [
        for (final c in composicion)
          if (c.esObligatorio) linea(c, c.cantidad),
      ];
    }
    return [
      for (final elegido in elegidos)
        if (elegido['incluido'] != false)
          for (final c in composicion)
            if (c.id == elegido['combo_item_id'])
              linea(c, num.tryParse('${elegido['cantidad']}') ?? 1),
    ];
  }

  Widget _buildSinStock(BuildContext context) {
    final rojo = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 8),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: rojo),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              item.cantidadDisponible > 0
                  ? 'Solo hay ${item.cantidadDisponible} disponibles'
                  : 'Agotado por el momento',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: rojo,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAhorro(BuildContext context, DetalleCarritoConRango detalle) {
    final verde = RangoEnCarrito.verde(context);
    final falta = detalle.proximoRango!.faltaCantidad;
    final alcanza = item.cantidad + falta <= item.cantidadDisponible;
    final siguiente = detalle.textoSiguienteRango;
    return Container(
      margin: const EdgeInsets.only(top: 10, right: 8),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        color: verde.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer_outlined, size: 18, color: verde),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (siguiente != null)
                    Text(
                      siguiente,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: verde,
                      ),
                    ),
                  Text(
                    alcanza
                        ? 'Agrega $falta más y ahorra Bs ${detalle.ahorroProximo!.toStringAsFixed(2)}'
                        : 'No hay stock para llegar a esa cantidad',
                    style: TextStyle(fontSize: 13, color: verde),
                  ),
                ],
              ),
            ),
          ),
          if (alcanza)
            TextButton(
              onPressed: () {
                final carrito = context.read<CarritoProvider>();
                carrito.agregarParaAhorrar(item.producto.id, falta);
                mostrarErrorSiExiste(context, carrito);
              },
              style: TextButton.styleFrom(foregroundColor: verde),
              child: const Text('Agregar'),
            ),
        ],
      ),
    );
  }

  void _eliminar(BuildContext context) {
    final carrito = context.read<CarritoProvider>();
    carrito.eliminarProducto(item.producto.id);
    carrito.calcularCarritoConRangos();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${item.producto.nombre} eliminado del carrito'),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}
