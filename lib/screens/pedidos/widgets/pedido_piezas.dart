import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../products/widgets/producto_miniatura.dart';
import '../../products/widgets/rangos_precio.dart';

/// Tarjeta con datos en filas: nombre a la izquierda, valor a la derecha.
class PedidoDatos extends StatelessWidget {
  final List<(String, Widget)> filas;

  const PedidoDatos(this.filas, {super.key});

  static Widget texto(String texto) => Text(
    texto,
    textAlign: TextAlign.end,
    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  );

  static Widget total(BuildContext context, double monto) => Text(
    'Bs ${monto.toStringAsFixed(2)}',
    textAlign: TextAlign.end,
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: HomeEstilo.acento(context),
    ),
  );

  /// Subtotal, descuento (si hay) y total.
  factory PedidoDatos.totales(
    BuildContext context, {
    required double subtotal,
    required double descuento,
    required double total,
  }) => PedidoDatos([
    ('Subtotal', texto('Bs ${subtotal.toStringAsFixed(2)}')),
    if (descuento > 0)
      (
        'Descuento',
        Text(
          '- Bs ${descuento.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: RangoEnCarrito.verde(context),
          ),
        ),
      ),
    ('Total', PedidoDatos.total(context, total)),
  ]);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          for (final (i, (nombre, valor)) in filas.indexed) ...[
            if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Text(
                    nombre,
                    style: TextStyle(
                      fontSize: 14,
                      color: HomeEstilo.textoSuave(context),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: valor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Aviso sobre el pedido. Con [color] cambia el tono (rojo si fue rechazado).
class PedidoAviso extends StatelessWidget {
  final IconData icono;
  final String? titulo;
  final String texto;
  final Color? color;

  const PedidoAviso({
    super.key,
    this.icono = Icons.info_outline,
    this.titulo,
    required this.texto,
    this.color,
  });

  static Color rojo(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? Colors.red.shade300
      : AppColors.error;

  @override
  Widget build(BuildContext context) {
    final tono = color ?? HomeEstilo.acento(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tono.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: tono),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (titulo != null)
                  Text(
                    titulo!,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: tono,
                    ),
                  ),
                Text(texto, style: const TextStyle(fontSize: 14, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Texto libre (observaciones) en una tarjeta.
class PedidoTexto extends StatelessWidget {
  final String texto;

  const PedidoTexto(this.texto, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: HomeEstilo.tarjeta(context),
    child: Text(texto, style: const TextStyle(fontSize: 14, height: 1.4)),
  );
}

/// Los productos en una tarjeta, uno debajo del otro.
class PedidoProductos extends StatelessWidget {
  final List<PedidoLinea> lineas;

  const PedidoProductos(this.lineas, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    decoration: HomeEstilo.tarjeta(context),
    child: Column(
      children: [
        for (final (i, linea) in lineas.indexed) ...[
          if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
          linea,
        ],
      ],
    ),
  );
}

/// Un producto del pedido o de la venta, con el precio al que se pidió.
class PedidoLinea extends StatelessWidget {
  final Producto? producto;
  final String? nombre;
  final double cantidad;
  final double precioUnitario;
  final double subtotal;
  final String? tipoPrecio;
  final List<ComboItemSeleccionado>? elegidos;

  PedidoLinea.pedido(PedidoItem item, {super.key})
    : producto = item.producto,
      nombre = item.producto?.nombre,
      cantidad = item.cantidad.toDouble(),
      precioUnitario = item.precioUnitario,
      subtotal = item.subtotal,
      tipoPrecio = item.tipoPrecioNombre,
      elegidos = item.comboItemsSeleccionados;

  PedidoLinea.venta(VentaDetalle detalle, {super.key})
    : producto = detalle.producto,
      nombre = detalle.producto?.nombre ?? detalle.nombreProducto,
      cantidad = detalle.cantidad,
      precioUnitario = detalle.precioUnitario,
      subtotal = detalle.subtotal,
      tipoPrecio = detalle.tipoPrecioNombre,
      elegidos = detalle.comboItemsSeleccionados;

  /// "12", o "1.5" si no es entera.
  static String cantidadTexto(double cantidad) =>
      cantidad == cantidad.roundToDouble()
      ? cantidad.toStringAsFixed(0)
      : '$cantidad';

  /// Lo elegido en el combo, en unidades totales.
  Iterable<String> get _componentes sync* {
    for (final elegido in elegidos ?? const <ComboItemSeleccionado>[]) {
      if (!elegido.incluido) continue;
      final componente = (producto?.comboItems ?? const <ComboItem>[])
          .where((c) => c.id == elegido.comboItemId)
          .firstOrNull;
      final nombre = componente?.productoNombre ?? componente?.producto?.nombre;
      yield '${cantidadTexto(elegido.cantidad * cantidad)} × '
          '${nombre ?? 'Producto'}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final tipo = tipoPrecio ?? '';

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductoMiniatura(producto: producto, lado: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre ?? 'Producto',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${cantidadTexto(cantidad)} × Bs ${precioUnitario.toStringAsFixed(2)}',
                  style: suave.copyWith(
                    fontWeight: FontWeight.w600,
                    color: HomeEstilo.acento(context),
                  ),
                ),
                // El precio normal no hace falta nombrarlo
                if (!const [
                  '',
                  'Precio de Venta',
                  'Precio Venta',
                ].contains(tipo))
                  Text(
                    tipo,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: RangoEnCarrito.verde(context),
                    ),
                  ),
                for (final componente in _componentes)
                  Text(componente, style: suave),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Bs ${subtotal.toStringAsFixed(2)}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
