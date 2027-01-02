import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/pedido_service.dart';
import '../../widgets/splash_carga.dart';

/// Muestra un mensaje de error si existe en el CarritoProvider
void mostrarErrorSiExiste(
  BuildContext context,
  CarritoProvider carritoProvider, {
  int duracion = 3,
}) {
  if (carritoProvider.errorMessage != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(carritoProvider.errorMessage!),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: duracion),
      ),
    );
  }
}

/// Muestra un diálogo de confirmación para vaciar el carrito
void mostrarDialogoVaciarCarrito(BuildContext context) {
  showDialog(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Vaciar Carrito'),
        content: const Text('¿Estás seguro de que quieres eliminar todos los productos del carrito?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              context.read<CarritoProvider>().limpiarCarrito();
              Navigator.of(dialogContext).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Carrito vaciado'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            child: const Text('Vaciar', style: TextStyle(color: Colors.red)),
          ),
        ],
      );
    },
  );
}

/// Carga los datos del cliente y sus pedidos previos, y abre el resumen
void continuarCompra(BuildContext context, {PedidoService? pedidos}) async {
  // Verificar que el carrito no esté vacío
  final carritoProvider = context.read<CarritoProvider>();

  if (carritoProvider.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('El carrito está vacío'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  // Validar mínimo de unidades: los combos cuentan los productos que incluyen
  // (misma regla que el backend al confirmar la proforma)
  if (!carritoProvider.cumpleMinimoUnidades) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Debes tener mínimo ${CarritoProvider.minimoUnidades} productos en el carrito '
          '(tienes ${carritoProvider.unidadesParaMinimo})',
        ),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 3),
      ),
    );
    return;
  }

  // Obtener providers necesarios
  final authProvider = context.read<AuthProvider>();
  final clientProvider = context.read<ClientProvider>();

  // Variables para almacenar información del cliente
  int? clienteId;
  bool isPreventista = false;

  // ✅ ACTUALIZADO: Obtener clienteId según el tipo de usuario
  try {
    final userRoles = authProvider.user?.roles ?? [];
    isPreventista = userRoles.any((role) =>
        role.toLowerCase() == 'preventista');

    if (isPreventista) {
      // Preventista: debe tener cliente seleccionado en carritoProvider
      if (!carritoProvider.tieneClienteSeleccionado) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Debes seleccionar un cliente para continuar'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      clienteId = carritoProvider.getClienteSeleccionadoId();
    } else {
      // Cliente logueado: usar su clienteId del user
      clienteId = authProvider.user?.clienteId;
      if (clienteId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error: No se encontró información de cliente'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }
  } catch (e) {
    debugPrint('❌ Error verificando rol de usuario: $e');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Error al validar usuario'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  if (!context.mounted) return;
  final navigator = Navigator.of(context);

  // El camión tapa el carrito mientras se cargan los datos del cliente.
  // Con "atrás" se cancela y se vuelve al carrito
  final carga = PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (_, _, _) =>
        const SplashCarga(mensaje: 'Preparando tu pedido…'),
    transitionsBuilder: (_, animacion, _, child) =>
        FadeTransition(opacity: animacion, child: child),
  );
  navigator.push(carga);

  // Un mínimo a la vista: si responde al instante solo se vería un parpadeo
  final (cliente, previos, _) = await (
    clientProvider.getClient(clienteId!),
    // Son solo un aviso: si tardan, el resumen se abre y los pide él
    (pedidos ?? PedidoService())
        .getPedidosPorRecibir(clienteId)
        .then<List<Pedido>?>((lista) => lista)
        .timeout(const Duration(seconds: 3), onTimeout: () => null),
    Future<void>.delayed(const Duration(milliseconds: 800)),
  ).wait;

  if (!carga.isActive || !context.mounted) return;

  if (cliente == null) {
    navigator.pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Error: No se pudo cargar la información del cliente'),
        backgroundColor: Colors.red,
      ),
    );
    return;
  }

  // El resumen (el mismo para cliente y preventista) lo toma de aquí
  carritoProvider.setClienteSeleccionado(cliente);
  navigator.pushReplacementNamed('/resumen-pedido', arguments: previos);
}
