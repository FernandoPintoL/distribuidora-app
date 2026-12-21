import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../models/precio_rango.dart';
import '../../../services/product_service.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Precio que se está cobrando por cantidad y el del siguiente rango.
///
/// Sale de lo que calcula el servidor, así que solo hay datos con el producto
/// ya en el carrito. Sin rangos no ocupa lugar.
class RangoEnCarrito extends StatelessWidget {
  final DetalleCarritoConRango? detalle;

  /// Mostrar el precio del rango siguiente.
  final bool conSiguiente;

  const RangoEnCarrito({
    super.key,
    required this.detalle,
    this.conSiguiente = true,
  });

  static Color verde(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? AppColors.success
      : const Color(0xFF15803D);

  @override
  Widget build(BuildContext context) {
    final detalle = this.detalle;
    if (detalle == null) return const SizedBox.shrink();

    final rango = detalle.rangoAplicado;
    // El tipo 2 es el precio de venta normal: solo se nombra si va por rango
    final nombre = detalle.tipoPrecioId != 2 || rango != null
        ? detalle.tipoPrecioNombre
        : '';
    final siguiente = conSiguiente ? detalle.textoSiguienteRango : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (nombre.isNotEmpty)
          Text(
            rango == null ? nombre : '$nombre (${rango.rangoTexto})',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: verde(context),
            ),
          ),
        if (siguiente != null)
          Text(
            siguiente,
            style: TextStyle(
              fontSize: 12,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
      ],
    );
  }
}

/// Todos los precios por cantidad de un producto. Marca el que corresponde a
/// [cantidad]. Si el producto no tiene rangos, no muestra nada.
class RangosPrecioTabla extends StatefulWidget {
  final Producto producto;

  /// Unidades en el carrito; 0 = ninguna.
  final int cantidad;

  const RangosPrecioTabla({
    super.key,
    required this.producto,
    required this.cantidad,
  });

  @override
  State<RangosPrecioTabla> createState() => _RangosPrecioTablaState();
}

class _RangosPrecioTablaState extends State<RangosPrecioTabla> {
  List<PrecioRango> _rangos = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final rangos = await ProductService().getRangosPrecio(widget.producto.id);
    if (!mounted || rangos.isEmpty) return;

    // Por debajo del primer rango se cobra el precio normal
    final normal = widget.producto.precioVentaFinal;
    final desde = rangos.first.minima;
    setState(() {
      _rangos = [
        if (desde > 1 && normal > 0)
          PrecioRango(minima: 1, maxima: desde - 1, precio: normal, nombre: ''),
        ...rangos,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_rangos.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Precios por cantidad',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: HomeEstilo.tarjeta(context),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, rango) in _rangos.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, color: HomeEstilo.borde(context)),
                  _buildFila(context, rango),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFila(BuildContext context, PrecioRango rango) {
    final actual = widget.cantidad > 0 && rango.incluye(widget.cantidad);
    final verde = RangoEnCarrito.verde(context);

    return ColoredBox(
      color: actual ? verde.withValues(alpha: 0.1) : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rango.texto == '1' ? '1 unidad' : '${rango.texto} unidades',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (actual || rango.nombre.isNotEmpty)
                    Text(
                      [
                        if (rango.nombre.isNotEmpty) rango.nombre,
                        if (actual) 'llevas ${widget.cantidad}',
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 12,
                        color: actual ? verde : HomeEstilo.textoSuave(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Bs ${rango.precio.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: actual ? verde : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
