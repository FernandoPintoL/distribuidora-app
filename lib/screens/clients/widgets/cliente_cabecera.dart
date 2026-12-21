import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../utils/phone_utils.dart';
import 'cliente_foto.dart';

/// Quién es el cliente y las acciones más usadas, a continuación de la barra
/// superior.
class ClienteCabecera extends StatelessWidget {
  final Client cliente;
  final VoidCallback onVisita;
  final VoidCallback onMapa;

  const ClienteCabecera(
    this.cliente, {
    super.key,
    required this.onVisita,
    required this.onMapa,
  });

  /// La localidad llega como objeto o solo con el nombre.
  static String localidadDe(Client cliente) => switch (cliente.localidad) {
    final Localidad l => l.nombre,
    final String nombre => nombre,
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final foto = cliente.fotoPerfil ?? '';
    final telefono = cliente.telefono?.trim() ?? '';
    final ubicacion = [
      cliente.codigoCliente ?? '',
      localidadDe(cliente),
    ].where((dato) => dato.isNotEmpty).join(' · ');

    return Container(
      // El mismo color que la barra, para que se vean como una sola pieza
      color: Theme.of(context).primaryColor,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: foto.isEmpty
                    ? null
                    : () => verFotoCompleta(context, foto),
                child: ClienteFoto(
                  cliente,
                  lado: 68,
                  fondo: AppColors.secondaryLight,
                  letra: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cliente.nombre,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    if (ubicacion.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          ubicacion,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        cliente.activo
                            ? const _Etiqueta('Activo', Color(0xFF86EFAC))
                            : const _Etiqueta('Inactivo', Color(0xFFFCA5A5)),
                        for (final c
                            in cliente.categorias ?? const <CategoriaCliente>[])
                          if (c.nombre ?? c.clave case final String nombre)
                            _Etiqueta(nombre, AppColors.secondaryLight),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (telefono.isNotEmpty) ...[
                _Accion(
                  Icons.call_outlined,
                  'Llamar',
                  () => PhoneUtils.llamarCliente(context, telefono),
                ),
                _Accion(
                  Icons.chat_outlined,
                  'WhatsApp',
                  () => PhoneUtils.enviarWhatsApp(context, telefono),
                ),
              ],
              _Accion(Icons.assignment_turned_in_outlined, 'Visita', onVisita),
              _Accion(Icons.location_on_outlined, 'Mapa', onMapa),
            ],
          ),
        ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  final String texto;
  final Color color;

  const _Etiqueta(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      texto,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
    ),
  );
}

class _Accion extends StatelessWidget {
  final IconData icono;
  final String texto;
  final VoidCallback onTap;

  const _Accion(this.icono, this.texto, this.onTap);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Icon(icono, size: 22, color: AppColors.secondaryLight),
                  const SizedBox(height: 4),
                  Text(
                    texto,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
