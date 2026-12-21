import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import 'cliente_foto.dart';

/// Tarjeta de un cliente, con sus datos y las acciones más usadas.
class ClientListItem extends StatelessWidget {
  final Client client;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMarcarVisita;
  final VoidCallback onViewMap;

  /// null = no tiene teléfono.
  final VoidCallback? onCall;
  final VoidCallback? onWhatsApp;

  const ClientListItem({
    super.key,
    required this.client,
    required this.onTap,
    required this.onEdit,
    required this.onMarcarVisita,
    required this.onViewMap,
    this.onCall,
    this.onWhatsApp,
  });

  String get _localidad => switch (client.localidad) {
    final Localidad l => l.nombre,
    final String nombre => nombre,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: HomeEstilo.tarjeta(context),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClienteFoto(client),
                    const SizedBox(width: 12),
                    Expanded(child: _buildDatos(context)),
                    IconButton(
                      onPressed: onEdit,
                      tooltip: 'Editar',
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: HomeEstilo.borde(context)),
              Row(
                children: [
                  _Accion(
                    Icons.assignment_turned_in_outlined,
                    'Visita',
                    Colors.purple,
                    onMarcarVisita,
                  ),
                  _Accion(
                    Icons.location_on_outlined,
                    'Mapa',
                    Colors.blue,
                    onViewMap,
                  ),
                  if (onCall case final llamar?)
                    _Accion(
                      Icons.call_outlined,
                      'Llamar',
                      Colors.orange,
                      llamar,
                    ),
                  if (onWhatsApp case final whatsApp?)
                    _Accion(
                      Icons.chat_outlined,
                      'WhatsApp',
                      Colors.green,
                      whatsApp,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatos(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final razonSocial = client.razonSocial?.trim() ?? '';
    final ubicacion = [
      if (client.codigoCliente?.isNotEmpty ?? false) client.codigoCliente!,
      if (_localidad.isNotEmpty) _localidad,
    ].join(' · ');
    final contacto = [
      if (client.telefono?.trim().isNotEmpty ?? false) client.telefono!.trim(),
      if (client.email?.trim().isNotEmpty ?? false) client.email!.trim(),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          client.nombre,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        for (final dato in [
          if (razonSocial != client.nombre.trim()) razonSocial,
          ubicacion,
          contacto,
        ])
          if (dato.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                dato,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: suave),
              ),
            ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            client.activo
                ? const EstadoEtiqueta('Activo', '#16A34A')
                : const EstadoEtiqueta('Inactivo', '#DC2626'),
            for (final c in client.categorias ?? const <CategoriaCliente>[])
              if (c.nombre ?? c.clave case final String nombre)
                EstadoEtiqueta(nombre, '#D4A017'),
          ],
        ),
      ],
    );
  }
}

class _Accion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Color color;
  final VoidCallback onTap;

  const _Accion(this.icono, this.texto, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Icon(icono, size: 18, color: color),
              const SizedBox(width: 4),
              Text(
                texto,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
