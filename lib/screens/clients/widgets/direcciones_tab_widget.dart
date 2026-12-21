import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../../utils/mapa_externo.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/direccion_widget.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../products/widgets/catalogo_grilla.dart';

/// Direcciones de entrega del cliente, la principal primero.
class DireccionesTabWidget extends StatelessWidget {
  /// null = aún no se sabe cuáles tiene.
  final List<ClientAddress>? direcciones;
  final String? error;

  /// Se está guardando un cambio.
  final bool ocupado;
  final Future<void> Function() onRefresh;
  final VoidCallback onReintentar;
  final ValueChanged<ClientAddress> onEditar;
  final ValueChanged<ClientAddress> onEliminar;
  final ValueChanged<int> onUsarComoPrincipal;

  const DireccionesTabWidget({
    super.key,
    required this.direcciones,
    required this.error,
    required this.ocupado,
    required this.onRefresh,
    required this.onReintentar,
    required this.onEditar,
    required this.onEliminar,
    required this.onUsarComoPrincipal,
  });

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final todas = direcciones;

    if (todas == null) {
      final motivo = error;
      return motivo == null
          ? Center(child: CircularProgressIndicator(color: acento))
          : CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudieron cargar las direcciones',
              detalle: motivo,
              accion: 'Reintentar',
              onAccion: onReintentar,
            );
    }
    if (todas.isEmpty) {
      return CatalogoMensaje(
        icono: Icons.location_off_outlined,
        titulo: 'Sin direcciones',
        detalle: 'Este cliente aún no tiene dónde recibir sus pedidos',
        accion: 'Actualizar',
        onAccion: onRefresh,
      );
    }
    final ordenadas = [
      ...todas.where((d) => d.esPrincipal),
      ...todas.where((d) => !d.esPrincipal),
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: acento,
      child: ListView.separated(
        key: const PageStorageKey('cliente-direcciones'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: ordenadas.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _buildDireccion(context, ordenadas[i]),
      ),
    );
  }

  Widget _buildDireccion(BuildContext context, ClientAddress direccion) {
    final acento = HomeEstilo.acento(context);
    final estilo = TextButton.styleFrom(foregroundColor: acento);
    final principal = direccion.esPrincipal;
    final id = direccion.id;
    // La ciudad ya la muestra DireccionTexto
    final zona = {
      direccion.localidad?.nombre ?? '',
      direccion.departamento ?? '',
    }.where((dato) => dato.isNotEmpty && dato != direccion.ciudad).join(' · ');

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                principal ? Icons.home_outlined : Icons.location_on_outlined,
                color: acento,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (principal) ...[
                      const EstadoEtiqueta('Principal', '#16A34A'),
                      const SizedBox(height: 6),
                    ],
                    DireccionTexto(direccion),
                    if (zona.isNotEmpty)
                      Text(
                        zona,
                        style: TextStyle(
                          fontSize: 13,
                          color: HomeEstilo.textoSuave(context),
                        ),
                      ),
                    if (!direccion.tienePunto) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Falta marcarla en el mapa',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PedidoAviso.rojo(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            children: [
              if (direccion.tienePunto)
                TextButton(
                  onPressed: () => abrirEnMapa(
                    context,
                    direccion.latitud!,
                    direccion.longitud!,
                  ),
                  style: estilo,
                  child: const Text('Ver en el mapa'),
                ),
              TextButton(
                onPressed: ocupado ? null : () => onEditar(direccion),
                style: estilo,
                child: const Text('Editar'),
              ),
              // La principal se cambia o se quita eligiendo otra antes
              if (!principal && id != null) ...[
                TextButton(
                  onPressed: ocupado ? null : () => onUsarComoPrincipal(id),
                  style: estilo,
                  child: const Text('Usar como principal'),
                ),
                TextButton(
                  onPressed: ocupado ? null : () => onEliminar(direccion),
                  style: TextButton.styleFrom(
                    foregroundColor: PedidoAviso.rojo(context),
                  ),
                  child: const Text('Eliminar'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
