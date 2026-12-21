import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/client.dart';
import '../../providers/providers.dart';
import '../../utils/navegacion_carrito.dart';
import '../../widgets/carrito/carrito_linea.dart';
import '../../widgets/carrito/carrito_total_bar.dart';
import '../../widgets/carrito/index.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'carrito_guardar_cambios.dart';
import 'carrito_helpers.dart';

class CarritoScreen extends StatefulWidget {
  final Client? clientePreseleccionado;

  const CarritoScreen({super.key, this.clientePreseleccionado});

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  @override
  void dispose() {
    NavegacionCarrito.registrarCerrado();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    NavegacionCarrito.registrarAbierto();

    Future.delayed(Duration.zero, () {
      if (!mounted) return;
      final cliente = widget.clientePreseleccionado;
      if (cliente != null) {
        context.read<ClientProvider>().loadClients(
          search: cliente.nombre,
          active: true,
          perPage: 1,
        );
      }

      // Sin debounce: es la primera carga de precios
      final carrito = context.read<CarritoProvider>();
      if (carrito.isNotEmpty) carrito.calcularCarritoConRangosAhora();
    });
  }

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<CarritoProvider>();
    final editando = carrito.editandoProforma;

    // Editando una proforma: interceptar la salida (botón atrás o gesto) para
    // avisar si hay cambios sin guardar y limpiar el modo edición.
    return PopScope(
      canPop: !editando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) salirDeEdicion(context);
      },
      child: Scaffold(
        appBar: CustomGradientAppBar(
          title: 'Mi carrito',
          actions: [
            if (carrito.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Vaciar carrito',
                onPressed: () => mostrarDialogoVaciarCarrito(context),
              ),
          ],
        ),
        body: carrito.isEmpty
            ? CatalogoMensaje(
                icono: Icons.shopping_cart_outlined,
                titulo: 'Tu carrito está vacío',
                detalle: 'Agrega productos para armar tu pedido',
                accion: 'Ver productos',
                onAccion: () => editando
                    ? Navigator.pushNamed(context, '/products')
                    : Navigator.pop(context),
              )
            : _buildContenido(carrito),
        bottomNavigationBar: carrito.isEmpty ? null : _buildBarra(carrito),
        floatingActionButton: editando && carrito.isNotEmpty
            ? FloatingActionButton(
                onPressed: () => Navigator.pushNamed(context, '/products'),
                tooltip: 'Agregar más productos al pedido',
                backgroundColor: AppColors.primaryLight,
                foregroundColor: Colors.white,
                child: const Icon(Icons.add),
              )
            : null,
      ),
    );
  }

  Widget _buildContenido(CarritoProvider carrito) {
    final esPreventista = (context.read<AuthProvider>().user?.roles ?? const [])
        .any((rol) => rol.toLowerCase() == 'preventista');
    final cantidad = carrito.items.length;
    final unidades = carrito.unidadesParaMinimo;
    const espacio = SizedBox(height: 12);

    return SingleChildScrollView(
      // Editando, deja lugar para el botón de agregar productos
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        carrito.editandoProforma ? 88 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (carrito.editandoProforma) ...[
            CarritoEditandoProformaBanner(carritoProvider: carrito),
            espacio,
          ],
          if (esPreventista) ...[
            CarritoClienteSelector(
              carritoProvider: carrito,
              clientProvider: context.watch<ClientProvider>(),
            ),
            espacio,
          ],
          if (carrito.errorMessage case final String error) ...[
            CarritoErrorBanner(message: error, onClose: carrito.limpiarError),
            espacio,
          ],
          if (!carrito.cumpleMinimoUnidades) ...[
            _AvisoMinimo(unidades: unidades),
            espacio,
          ],
          Text(
            '${cantidad == 1 ? '1 producto' : '$cantidad productos'}'
            ' · ${unidades == 1 ? '1 unidad' : '$unidades unidades'}',
            style: TextStyle(
              fontSize: 14,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(HomeEstilo.radio),
              side: BorderSide(color: HomeEstilo.borde(context)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, item) in carrito.items.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, color: HomeEstilo.borde(context)),
                  CarritoLinea(
                    key: ValueKey(item.producto.id),
                    item: item,
                    esPreventista: esPreventista,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarra(CarritoProvider carrito) {
    // Editando una proforma: guardar directo (conserva la entrega) o ir al
    // Resumen precargado para cambiar fecha/dirección/pago.
    if (carrito.editandoProforma) {
      return CarritoTotalBar(
        total: carrito.total,
        ahorro: carrito.carrito.ahorro,
        isLoading: carrito.isLoading,
        checkoutLabel: 'Guardar cambios',
        onCheckout: () => guardarCambiosProforma(context),
        secondaryLabel: 'Cambiar entrega',
        onSecondary: () => continuarCompra(context),
      );
    }
    return CarritoTotalBar(
      total: carrito.total,
      ahorro: carrito.carrito.ahorro,
      isLoading: carrito.isLoading,
      onCheckout: () => continuarCompra(context),
    );
  }
}

/// Cuánto falta para llegar al mínimo de unidades por pedido.
class _AvisoMinimo extends StatelessWidget {
  final int unidades;

  const _AvisoMinimo({required this.unidades});

  @override
  Widget build(BuildContext context) {
    const minimo = CarritoProvider.minimoUnidades;
    final falta = minimo - unidades;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            falta == 1 ? 'Te falta 1 unidad' : 'Te faltan $falta unidades',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          Text(
            'El pedido mínimo es de $minimo unidades',
            style: TextStyle(
              fontSize: 13,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: unidades / minimo,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: AppColors.secondary,
            backgroundColor: HomeEstilo.fondoSuave(context),
          ),
        ],
      ),
    );
  }
}
