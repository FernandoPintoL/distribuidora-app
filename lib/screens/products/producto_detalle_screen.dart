import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../utils/navegacion_carrito.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../cliente/widgets/home/home_productos.dart';
import 'widgets/control_carrito.dart';
import 'widgets/detalle_combo.dart';
import 'widgets/detalle_galeria.dart';
import 'widgets/rangos_precio.dart';

/// Detalle de un producto o combo, con el carrito siempre a mano abajo.
class ProductoDetalleScreen extends StatefulWidget {
  final Producto producto;

  const ProductoDetalleScreen({super.key, required this.producto});

  @override
  State<ProductoDetalleScreen> createState() => _ProductoDetalleScreenState();
}

class _ProductoDetalleScreenState extends State<ProductoDetalleScreen> {
  /// Opcionales elegidos del combo: id del componente → cantidad.
  final Map<int, int> _opcionales = {};

  Producto get _producto => widget.producto;

  Iterable<ComboItem> get _componentes =>
      _producto.esCombo ? (_producto.comboItems ?? const []) : const [];

  @override
  void initState() {
    super.initState();
    _cargarOpcionalesDelCarrito();
  }

  /// Si el combo ya está en el carrito, recupera lo que se había elegido.
  void _cargarOpcionalesDelCarrito() {
    final enCarrito = context
        .read<CarritoProvider>()
        .carrito
        .getItemByProductoId(_producto.id)
        ?.comboItemsSeleccionados;
    if (enCarrito == null) return;

    final ids = {
      for (final item in _componentes)
        if (!item.esObligatorio) item.id,
    };
    for (final elegido in enCarrito) {
      final id = elegido['combo_item_id'];
      if (id is int && ids.contains(id)) {
        _opcionales[id] = num.tryParse('${elegido['cantidad']}')?.toInt() ?? 1;
      }
    }
  }

  /// Componentes con los que entra el combo: obligatorios y opcionales elegidos.
  List<Map<String, dynamic>>? _comboItems() {
    if (_componentes.isEmpty) return null;
    return [
      for (final item in _componentes)
        if (item.esObligatorio || _opcionales.containsKey(item.id))
          {
            'combo_item_id': item.id,
            'producto_id': item.productoId,
            'cantidad': item.esObligatorio
                ? item.cantidad
                : _opcionales[item.id],
          },
    ];
  }

  void _cambiarOpcional(ComboItem item, int? cantidad) {
    setState(() {
      if (cantidad == null) {
        _opcionales.remove(item.id);
      } else {
        _opcionales[item.id] = cantidad;
      }
    });
    final carrito = context.read<CarritoProvider>();
    if (carrito.obtenerCantidadProducto(_producto.id) > 0) {
      carrito.actualizarComboItems(_producto.id, _comboItems());
      carrito.calcularCarritoConRangos();
    }
  }

  @override
  Widget build(BuildContext context) {
    final esPreventista = (context.read<AuthProvider>().user?.roles ?? const [])
        .any((rol) => rol.toLowerCase() == 'preventista');
    final cantidad = context.watch<CarritoProvider>().obtenerCantidadProducto(
      _producto.id,
    );
    final normal = _producto.precioVentaFinal;
    final precio = HomeProductoCard.precioVigente(context, _producto);
    final enOferta = precio < normal;

    final incluidos = _componentes.where((i) => i.esObligatorio).toList();
    final opcionales = _componentes.where((i) => !i.esObligatorio).toList();
    final descripcion = _producto.descripcion?.trim() ?? '';

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: _producto.esCombo ? 'Detalle del combo' : 'Detalle del producto',
        actions: const [CartBadgeAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          DetalleGaleria(
            producto: _producto,
            etiqueta: enOferta
                ? 'Oferta'
                : _producto.esCombo
                ? 'Combo'
                : null,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTitulo(precio, normal, enOferta),
                const SizedBox(height: 12),
                _buildDisponibilidad(),
                RangosPrecioTabla(producto: _producto, cantidad: cantidad),
                if (incluidos.isNotEmpty) ...[
                  _buildSeccion(
                    'Incluye',
                    cantidad > 1 ? 'Para $cantidad combos' : null,
                  ),
                  DetalleComboIncluido(
                    items: incluidos,
                    cantidad: cantidad > 0 ? cantidad : 1,
                    esPreventista: esPreventista,
                  ),
                ],
                if (opcionales.isNotEmpty) ...[
                  _buildSeccion('Opcionales', 'Elige los que quieras'),
                  DetalleComboOpcionales(
                    items: opcionales,
                    elegidos: _opcionales,
                    esPreventista: esPreventista,
                    onCambio: _cambiarOpcional,
                  ),
                ],
                if (descripcion.isNotEmpty) ...[
                  _buildSeccion('Descripción'),
                  Text(
                    descripcion,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ],
                ..._buildEspecificaciones(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BarraCompra(
        producto: _producto,
        cantidad: cantidad,
        precio: precio,
        comboItems: _comboItems,
      ),
    );
  }

  Widget _buildTitulo(double precio, double normal, bool enOferta) {
    final suave = HomeEstilo.textoSuave(context);
    final marca = _producto.marca?.nombre ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (marca.isNotEmpty)
          Text(
            marca,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: suave,
            ),
          ),
        Text(
          _producto.nombre,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Bs ${precio.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: HomeEstilo.acento(context),
              ),
            ),
            if (enOferta)
              Text(
                'Bs ${normal.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 16,
                  color: suave,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDisponibilidad() {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final hay = _producto.tieneStock;
    final color = hay
        ? (oscuro ? AppColors.success : const Color(0xFF15803D))
        : (oscuro ? const Color(0xFFF87171) : AppColors.errorDark);
    final minimo = _producto.cantidadMinima ?? 1;
    final limite = _producto.limiteVenta;
    final condiciones = [
      if (minimo > 1) 'Compra mínima: $minimo',
      if (limite != null && limite > 0) 'Máximo por pedido: $limite',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              hay ? Icons.check_circle : Icons.cancel,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                hay
                    ? 'En stock · ${_producto.cantidadDisponible.toInt()} disponibles'
                    : 'Agotado por el momento',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        if (condiciones.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            condiciones.join(' · '),
            style: TextStyle(
              fontSize: 13,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSeccion(String titulo, [String? detalle]) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            titulo,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (detalle != null)
            Text(
              detalle,
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildEspecificaciones() {
    final datos = [
      ('Categoría', _producto.categoria?.nombre),
      ('Marca', _producto.marca?.nombre),
      ('Unidad', _producto.unidadMedida?.nombre),
      ('SKU', _producto.sku ?? _producto.codigo),
    ].where((d) => d.$2?.isNotEmpty ?? false);

    if (datos.isEmpty) return const [];

    return [
      _buildSeccion('Especificaciones'),
      Container(
        decoration: HomeEstilo.tarjeta(context),
        child: Column(
          children: [
            for (final (i, (nombre, valor)) in datos.indexed) ...[
              if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        nombre,
                        style: TextStyle(
                          fontSize: 14,
                          color: HomeEstilo.textoSuave(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        valor!,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

/// Barra fija: agregar y, ya en el carrito, cantidad, subtotal y acceso.
class _BarraCompra extends StatelessWidget {
  final Producto producto;
  final int cantidad;
  final double precio;
  final List<Map<String, dynamic>>? Function() comboItems;

  const _BarraCompra({
    required this.producto,
    required this.cantidad,
    required this.precio,
    required this.comboItems,
  });

  @override
  Widget build(BuildContext context) {
    final control = ControlCarrito(
      producto: producto,
      alto: 48,
      textoAgregar: 'Agregar al carrito',
      comboItems: comboItems,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: cantidad == 0
              ? control
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '$cantidad × Bs ${precio.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: HomeEstilo.textoSuave(context),
                            ),
                          ),
                        ),
                        Text(
                          'Bs ${(cantidad * precio).toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: control),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: () => NavegacionCarrito.abrir(context),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.secondaryLight,
                                foregroundColor: AppColors.primaryDark,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Ver carrito',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
