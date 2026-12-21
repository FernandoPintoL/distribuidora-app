import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/credito_cliente_screen.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../pedidos/widgets/resumen_piezas.dart';
import '../../perfil/widgets/perfil_opciones.dart';
import 'cliente_cabecera.dart';
import 'visitas_tab_widget.dart';

/// Datos del cliente, su crédito, días de visita y observaciones.
class InfoTabWidget extends StatelessWidget {
  final Client cliente;
  final Future<void> Function() onRefresh;

  const InfoTabWidget({
    super.key,
    required this.cliente,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final observaciones = cliente.observaciones?.trim() ?? '';
    final ventanas = [...?cliente.ventanasEntrega]
      ..sort((a, b) => a.diaSemana.compareTo(b.diaSemana));
    final datos = [
      ('Nombre', cliente.nombre),
      ('Razón social', cliente.razonSocial),
      ('NIT', cliente.nit),
      ('Teléfono', cliente.telefono),
      ('Email', cliente.email),
      ('Localidad', ClienteCabecera.localidadDe(cliente)),
      ('Código', cliente.codigoCliente),
      ('Usuario', cliente.user?.usernick),
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: HomeEstilo.acento(context),
      child: ListView(
        key: const PageStorageKey('cliente-informacion'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          PedidoDatos([
            for (final (nombre, valor) in datos)
              if (valor != null && valor.trim().isNotEmpty)
                (nombre, PedidoDatos.texto(valor.trim())),
          ]),
          const ResumenTitulo('Crédito'),
          PerfilOpciones([
            PerfilOpcion(
              icono: Icons.credit_card,
              color: const Color(0xFFEAB308),
              titulo: 'Historial de créditos',
              detalle: 'Lo que debe, vencimientos y pagos',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CreditoClienteScreen(
                    clienteId: cliente.id,
                    clienteNombre: cliente.nombre,
                  ),
                ),
              ),
            ),
          ]),
          if (ventanas.isNotEmpty) ...[
            const ResumenTitulo('Días de visita'),
            PedidoDatos([
              for (final v in ventanas)
                (
                  nombreDia(v.diaSemana),
                  v.activo
                      ? PedidoDatos.texto(horarioDe(v))
                      : Text(
                          '${horarioDe(v)} (inactivo)',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 14,
                            color: HomeEstilo.textoSuave(context),
                          ),
                        ),
                ),
            ]),
          ],
          if (observaciones.isNotEmpty) ...[
            const ResumenTitulo('Observaciones'),
            PedidoTexto(observaciones),
          ],
        ],
      ),
    );
  }
}
