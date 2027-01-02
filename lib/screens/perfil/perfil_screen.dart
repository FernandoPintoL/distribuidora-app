import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../cliente/credito_cliente_screen.dart';
import '../cliente/mis_prestamos_screen.dart';
import 'consumo_datos_screen.dart';
import 'widgets/dialogs/change_password_dialog.dart';
import 'widgets/dialogs/logout_dialog.dart';
import 'widgets/perfil_cabecera.dart';
import 'widgets/perfil_opciones.dart';

/// Datos y opciones del usuario. La comparten todos los roles.
class PerfilScreen extends StatelessWidget {
  /// Dentro de un tab: la barra superior la pone la pantalla que lo contiene.
  final bool enTab;

  const PerfilScreen({super.key, this.enTab = false});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final esCliente = (user?.roles ?? const []).any(
      (rol) => rol.toLowerCase() == 'cliente',
    );
    final clienteId = user?.clienteId;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final rojo = PedidoAviso.rojo(context);
    final correo = user?.email ?? '';
    final usuario = user?.usernick ?? '';

    return Scaffold(
      appBar: enTab ? null : const CustomGradientAppBar(title: 'Mi perfil'),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PerfilCabecera(user),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ResumenTitulo('Mis datos', arriba: 0),
                PedidoDatos([
                  if (usuario.isNotEmpty)
                    ('Usuario', PedidoDatos.texto('@$usuario')),
                  (
                    'Correo',
                    PedidoDatos.texto(correo.isEmpty ? 'Sin correo' : correo),
                  ),
                  if (user != null)
                    (
                      'Cuenta',
                      user.activo
                          ? const EstadoEtiqueta('Activa', '#16A34A')
                          : const EstadoEtiqueta('Inactiva', '#EF4444'),
                    ),
                ]),
                const ResumenTitulo('Opciones'),
                PerfilOpciones([
                  if (esCliente)
                    PerfilOpcion(
                      icono: Icons.shopping_bag_outlined,
                      color: const Color(0xFF16A34A),
                      titulo: 'Mis compras',
                      detalle: 'Lo que compraste y sus pagos',
                      onTap: () => Navigator.pushNamed(context, '/mis-ventas'),
                    ),
                  if (esCliente && clienteId != null)
                    PerfilOpcion(
                      icono: Icons.credit_card,
                      color: const Color(0xFFEAB308),
                      titulo: 'Mis créditos',
                      detalle: 'Lo que debes y tus pagos',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CreditoClienteScreen(
                            clienteId: clienteId,
                            clienteNombre: user?.name ?? '',
                          ),
                        ),
                      ),
                    ),
                  if (esCliente && clienteId != null)
                    PerfilOpcion(
                      icono: Icons.inventory_2_outlined,
                      color: const Color(0xFF3B82F6),
                      titulo: 'Mis préstamos',
                      detalle: 'Canastillas y embases por devolver',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              MisPrestamosScreen(clienteId: clienteId),
                        ),
                      ),
                    ),
                  PerfilOpcion(
                    icono: Icons.lock_outline,
                    color: const Color(0xFF16A34A),
                    titulo: 'Cambiar contraseña',
                    detalle: 'La que usas para entrar a la app',
                    onTap: () => ChangePasswordDialog.show(context),
                  ),
                  if (!esCliente)
                    PerfilOpcion(
                      icono: Icons.data_usage,
                      color: const Color(0xFFF97316),
                      titulo: 'Consumo de megas',
                      detalle: 'Cuánto internet usa la app por día',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ConsumoDatosScreen(),
                        ),
                      ),
                    ),
                  PerfilOpcion(
                    icono: Icons.dark_mode_outlined,
                    color: const Color(0xFF8B5CF6),
                    titulo: 'Modo oscuro',
                    detalle: 'Pantalla con fondo oscuro',
                    interruptor: oscuro,
                    // Según lo que se ve, que puede venir del teléfono
                    onTap: () => context.read<ThemeProvider>().setThemeMode(
                      oscuro ? ThemeMode.light : ThemeMode.dark,
                    ),
                  ),
                ]),
                const SizedBox(height: 24),
                TextButton.icon(
                  onPressed: () => LogoutDialog.show(context),
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: rojo,
                    backgroundColor: rojo.withValues(alpha: 0.1),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.logout, size: 20),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
