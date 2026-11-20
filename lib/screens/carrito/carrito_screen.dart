import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/providers.dart';
import '../../models/client.dart';
import '../../widgets/carrito/index.dart';
import '../../widgets/carrito/carrito_total_bar.dart';
import '../../widgets/widgets.dart';
import '../products/producto_detalle_screen.dart' as producto;
import 'carrito_helpers.dart';
import 'carrito_guardar_cambios.dart';
import '../../utils/navegacion_carrito.dart';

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

    // ðŸ”‘ FASE 3: Calcular precios CON RANGOS cuando se abre la pantalla
    // Usamos calcularCarritoConRangosAhora() porque es la PRIMERA vez
    // (no usamos debounce para la carga inicial)
    Future.delayed(Duration.zero, () {
      final clientProvider = context.read<ClientProvider>();

      // âœ… Si hay cliente pre-seleccionado, cargar sus datos automÃ¡ticamente
      if (widget.clientePreseleccionado != null) {
        debugPrint(
          'ðŸ“¦ Cliente pre-seleccionado: ${widget.clientePreseleccionado!.nombre}',
        );
        // Cargar los datos del cliente pre-seleccionado
        clientProvider.loadClients(
          search: widget.clientePreseleccionado!.nombre,
          active: true,
          perPage: 1,
        );
      }
      // âœ… SIMPLIFICADO: Ya no cargar 20 clientes iniciales
      // Se cargan solo cuando el usuario presiona bÃºsqueda

      final carritoProvider = context.read<CarritoProvider>();
      if (carritoProvider.isNotEmpty) {
        carritoProvider.calcularCarritoConRangosAhora();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Editando una proforma: interceptar la salida (botón atrás o gesto) para
    // avisar si hay cambios sin guardar y limpiar el modo edición.
    final editando = context.select<CarritoProvider, bool>((c) => c.editandoProforma);

    return PopScope(
      canPop: !editando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) salirDeEdicion(context);
      },
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Mi Carritoss',
        actions: [
          Consumer<CarritoProvider>(
            builder: (context, carritoProvider, _) {
              if (carritoProvider.isEmpty) return const SizedBox.shrink();

              return IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Vaciar carrito',
                onPressed: () => mostrarDialogoVaciarCarrito(context),
              );
            },
          ),
        ],
      ),
      body: Consumer2<CarritoProvider, ClientProvider>(
        builder: (context, carritoProvider, clientProvider, _) {
          if (carritoProvider.isEmpty) {
            return CarritoEmptyState(
              onViewProducts: () => Navigator.pop(context),
            );
          }

          // Verificar si el usuario es preventista
          bool isPreventista = false;
          try {
            final authProvider = context.read<AuthProvider>();
            final userRoles = authProvider.user?.roles ?? [];
            isPreventista = userRoles.any(
              (role) => role.toLowerCase() == 'preventista',
            );
          } catch (e) {
            debugPrint('Error al verificar rol en CarritoScreen: $e');
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                // âœ… NUEVO: Banner cuando se estÃ¡ editando una proforma
                if (carritoProvider.editandoProforma)
                  CarritoEditandoProformaBanner(
                    carritoProvider: carritoProvider,
                  ),

                // âœ… NUEVO: Selector de cliente (solo para preventista)
                CarritoClienteSelector(
                  carritoProvider: carritoProvider,
                  clientProvider: clientProvider,
                ),

                // Mostrar mensaje de error si existe
                if (carritoProvider.errorMessage != null)
                  CarritoErrorBanner(
                    message: carritoProvider.errorMessage!,
                    onClose: () => carritoProvider.limpiarError(),
                  ),

                // âœ… NUEVO: Mostrar contador de items en el carrito (considerando combos)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 4.0,
                  ),
                  child: Builder(
                    builder: (context) {
                      // Unidades para el mínimo (los combos cuentan su composición)
                      final totalItems = carritoProvider.unidadesParaMinimo;
                      final esValido = carritoProvider.cumpleMinimoUnidades;
                      return Row(
                        children: [
                          Text('Total de items: '),
                          Text(
                            '$totalItems',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: esValido ? Colors.green : Colors.orange,
                            ),
                          ),
                          if (!esValido) ...[
                            Text(
                              ' (mínimo ${CarritoProvider.minimoUnidades})',
                              style: TextStyle(
                                color: Colors.orange,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),

                // Lista de items del carrito (ahora con shrinkWrap en SingleChildScrollView)
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: carritoProvider.items.length,
                  padding: const EdgeInsets.only(
                    bottom: 90, // ðŸ”‘ NUEVO: Espacio para el CarritoTotalBar
                    left: 0,
                    right: 0,
                  ),
                  itemBuilder: (context, index) {
                    final item = carritoProvider.items[index];
                    final detalleConRango = carritoProvider
                        .obtenerDetalleConRango(item.producto.id);

                    return Column(
                      children: [
                        CarritoItemCard(
                          item: item,
                          detalleConRango: detalleConRango,
                          isPreventista: isPreventista,
                          onIncrement: () {
                            carritoProvider.incrementarCantidad(
                              item.producto.id,
                            );
                            mostrarErrorSiExiste(
                              context,
                              carritoProvider,
                              duracion: 3,
                            );
                            // Recalcular con rangos despuÃ©s de cambiar cantidad
                            carritoProvider.calcularCarritoConRangos();
                          },
                          onDecrement: () {
                            carritoProvider.decrementarCantidad(
                              item.producto.id,
                            );
                            // Recalcular con rangos despuÃ©s de cambiar cantidad
                            carritoProvider.calcularCarritoConRangos();
                          },
                          onRemove: () {
                            carritoProvider.eliminarProducto(item.producto.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${item.producto.nombre} eliminado del carrito',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                            // Recalcular con rangos despuÃ©s de eliminar
                            carritoProvider.calcularCarritoConRangos();
                          },
                          onUpdateCantidad: (nuevaCantidad) {
                            carritoProvider.actualizarCantidad(
                              item.producto.id,
                              nuevaCantidad,
                            );
                            mostrarErrorSiExiste(
                              context,
                              carritoProvider,
                              duracion: 3,
                            );
                            // Recalcular con rangos despuÃ©s de cambiar cantidad
                            carritoProvider.calcularCarritoConRangos();
                          },
                          onAgregarParaAhorrar: () {
                            if (detalleConRango?.proximoRango != null) {
                              carritoProvider.agregarParaAhorrar(
                                item.producto.id,
                                detalleConRango!.proximoRango!.faltaCantidad,
                              );
                            }
                          },
                          // âœ… NUEVO: Callback para navegar a producto_detalle_screen
                          onProductoTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    producto.ProductoDetalleScreen(
                                      producto: item.producto,
                                    ),
                              ),
                            );
                          },
                        ),
                        // Mostrar detalles del combo si tiene items seleccionados
                        /*if (item.producto.esCombo &&
                            item.comboItemsSeleccionados != null &&
                            item.comboItemsSeleccionados!.isNotEmpty)
                          CarritoComboDetalles(
                            item: item,
                            productosMap: null, // Puede pasar un mapa si quiere mostrar imágenes
                          ),*/
                      ],
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: Consumer<CarritoProvider>(
        builder: (context, carritoProvider, _) {
          if (carritoProvider.isEmpty) return const SizedBox.shrink();

          // Editando una proforma: guardar directo (conserva la entrega) o
          // ir al Resumen precargado para cambiar fecha/dirección/pago.
          if (carritoProvider.editandoProforma) {
            return CarritoTotalBar(
              total: carritoProvider.total,
              isLoading: carritoProvider.isLoading,
              checkoutLabel: 'Guardar cambios',
              checkoutIcon: Icons.check,
              onCheckout: () => guardarCambiosProforma(context),
              secondaryLabel: 'Cambiar entrega',
              secondaryIcon: Icons.local_shipping_outlined,
              onSecondary: () => continuarCompra(context),
            );
          }

          return CarritoTotalBar(
            total: carritoProvider.total,
            isLoading: carritoProvider.isLoading,
            onCheckout: () => continuarCompra(context),
          );
        },
      ),
      // âœ… NUEVO: FloatingActionButton para agregar mÃ¡s productos (solo en ediciÃ³n de proforma)
      floatingActionButton: Consumer<CarritoProvider>(
        builder: (context, carritoProvider, _) {
          // Solo mostrar FAB si se estÃ¡ editando una proforma
          if (!carritoProvider.editandoProforma) return const SizedBox.shrink();

          return FloatingActionButton(
            onPressed: () {
              debugPrint(
                'Abriendo pantalla de productos para agregar más items a la proforma',
              );
              Navigator.pushNamed(context, '/products');
            },
            tooltip: 'Agregar más productos al pedido',
            child: const Icon(Icons.add),
          );
        },
      ),
    );
  }
}
