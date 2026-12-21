import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Botón "Agregar" que, con el producto ya en el carrito, pasa a ser el control
/// de cantidad. Lo usan las tarjetas y el detalle del producto.
class ControlCarrito extends StatelessWidget {
  final Producto producto;
  final double alto;
  final String textoAgregar;

  /// Componentes con los que entra un combo. Sin esto, solo los obligatorios.
  final List<Map<String, dynamic>>? Function()? comboItems;

  const ControlCarrito({
    super.key,
    required this.producto,
    this.alto = 40,
    this.textoAgregar = 'Agregar',
    this.comboItems,
  });

  /// Cantidad con la que entra al carrito (y por debajo de la cual sale).
  int get _minimo {
    final minimo = producto.cantidadMinima ?? 1;
    return minimo < 1 ? 1 : minimo;
  }

  List<Map<String, dynamic>>? _obligatorios() {
    final items = [
      if (producto.esCombo)
        for (final item in producto.comboItems ?? const <ComboItem>[])
          if (item.esObligatorio)
            <String, dynamic>{
              'combo_item_id': item.id,
              'producto_id': item.productoId,
              'cantidad': item.cantidad,
            },
    ];
    return items.isEmpty ? null : items;
  }

  @override
  Widget build(BuildContext context) {
    final cantidad = context.watch<CarritoProvider>().obtenerCantidadProducto(
      producto.id,
    );
    return cantidad > 0
        ? _buildCantidad(context, cantidad)
        : _buildAgregar(context);
  }

  Widget _buildAgregar(BuildContext context) {
    final disponible =
        producto.activo && producto.tieneStock && producto.precioVentaFinal > 0;
    return SizedBox(
      height: alto,
      width: double.infinity,
      child: FilledButton(
        onPressed: disponible ? () => _agregar(context, _minimo) : null,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryLight,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (disponible) ...[
                const Icon(Icons.add_shopping_cart, size: 18),
                const SizedBox(width: 6),
              ],
              Text(
                disponible ? textoAgregar : 'Agotado',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCantidad(BuildContext context, int cantidad) {
    final alMinimo = cantidad <= _minimo;
    return Container(
      height: alto,
      decoration: BoxDecoration(
        color: HomeEstilo.fondoSuave(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          _buildBoton(
            context,
            alMinimo ? Icons.delete_outline : Icons.remove,
            alMinimo ? 'Quitar del carrito' : 'Quitar uno',
            () => _quitar(context, cantidad),
          ),
          Expanded(
            // Tocar el número permite escribir la cantidad
            child: Tooltip(
              message: 'Escribir cantidad',
              child: InkWell(
                onTap: () => _escribirCantidad(context, cantidad),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$cantidad',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationStyle: TextDecorationStyle.dotted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _buildBoton(
            context,
            Icons.add,
            'Agregar uno',
            () => _agregar(context, 1),
          ),
        ],
      ),
    );
  }

  Widget _buildBoton(
    BuildContext context,
    IconData icono,
    String tooltip,
    VoidCallback onPressed,
  ) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icono, size: 20),
      color: HomeEstilo.acento(context),
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: 44, height: alto),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  void _agregar(BuildContext context, int cantidad) {
    final carrito = context.read<CarritoProvider>();
    final antes = carrito.obtenerCantidadProducto(producto.id);
    if (antes > 0) {
      carrito.incrementarCantidad(producto.id, incremento: cantidad);
    } else {
      carrito.agregarProducto(
        producto,
        cantidad: cantidad,
        comboItemsSeleccionados: (comboItems ?? _obligatorios)(),
      );
    }

    if (carrito.obtenerCantidadProducto(producto.id) == antes) {
      _avisar(
        context,
        carrito.errorMessage ?? 'No se pudo agregar el producto',
      );
      return;
    }
    carrito.calcularCarritoConRangos();
  }

  void _avisar(BuildContext context, String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _escribirCantidad(BuildContext context, int actual) async {
    // El del carrito: al editar un pedido, su stock incluye lo ya reservado
    final enCarrito = context
        .read<CarritoProvider>()
        .carrito
        .getItemByProductoId(producto.id);
    final nueva = await showDialog<int>(
      context: context,
      builder: (_) => _CantidadDialog(
        producto: enCarrito?.producto ?? producto,
        actual: actual,
      ),
    );
    if (nueva == null || nueva == actual || !context.mounted) return;

    final carrito = context.read<CarritoProvider>();
    carrito.actualizarCantidad(producto.id, nueva);
    if (carrito.obtenerCantidadProducto(producto.id) != nueva) {
      _avisar(
        context,
        carrito.errorMessage ?? 'No se pudo cambiar la cantidad',
      );
      return;
    }
    carrito.calcularCarritoConRangos();
  }

  void _quitar(BuildContext context, int cantidad) {
    final carrito = context.read<CarritoProvider>();
    if (cantidad <= _minimo) {
      carrito.eliminarProducto(producto.id);
    } else {
      carrito.decrementarCantidad(producto.id);
    }
    carrito.calcularCarritoConRangos();
  }
}

/// Pide la cantidad con el teclado numérico y la valida antes de aceptar.
class _CantidadDialog extends StatefulWidget {
  final Producto producto;
  final int actual;

  const _CantidadDialog({required this.producto, required this.actual});

  @override
  State<_CantidadDialog> createState() => _CantidadDialogState();
}

class _CantidadDialogState extends State<_CantidadDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final texto = '${widget.actual}';
    _controller = TextEditingController(text: texto)
      ..selection = TextSelection(baseOffset: 0, extentOffset: texto.length);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _aceptar() {
    final producto = widget.producto;
    final cantidad = int.tryParse(_controller.text) ?? 0;
    final minimo = producto.cantidadMinima ?? 1;
    final limite = producto.limiteVenta;
    final disponible = producto.cantidadDisponible.toInt();

    String? error;
    if (cantidad < 1 || cantidad < minimo) {
      error = 'La cantidad mínima es ${minimo < 1 ? 1 : minimo}';
    } else if (limite != null && cantidad > limite) {
      error = 'Puedes pedir hasta $limite';
    } else if (cantidad > disponible) {
      error = 'Solo hay $disponible disponibles';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, cantidad);
  }

  @override
  Widget build(BuildContext context) {
    final estilo = TextButton.styleFrom(
      foregroundColor: HomeEstilo.acento(context),
    );
    return AlertDialog(
      title: Text(
        widget.producto.nombre,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(6),
        ],
        onSubmitted: (_) => _aceptar(),
        decoration: InputDecoration(
          hintText: 'Cantidad',
          errorText: _error,
          errorMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: estilo,
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: _aceptar,
          style: estilo,
          child: const Text('Aceptar'),
        ),
      ],
    );
  }
}
