import 'package:flutter/material.dart';
import '../../../config/app_urls.dart';

class ClienteAvatarWidget extends StatelessWidget {
  final String? clienteNombre;
  final String? clienteFotoPerfil;
  final String? clienteLocalidad;
  final String? clienteObservaciones;

  const ClienteAvatarWidget({
    Key? key,
    required this.clienteNombre,
    required this.clienteFotoPerfil,
    this.clienteLocalidad,
    this.clienteObservaciones,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final tieneImagen =
        clienteFotoPerfil != null && clienteFotoPerfil!.isNotEmpty;

    return Row(
      children: [
        // Avatar
        CircleAvatar(
          radius: 28,
          // Encima del ícono: si la foto no carga, queda el ícono
          foregroundImage: tieneImagen
              ? NetworkImage('${AppUrls.baseUrlImg}$clienteFotoPerfil')
              : null,
          onForegroundImageError: tieneImagen
              ? (error, _) => debugPrint('⚠️ Foto de cliente: $error')
              : null,
          child: const Icon(Icons.person, size: 28),
        ),
        const SizedBox(width: 6),
        // Nombre
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                clienteNombre?.toUpperCase() ?? 'Cliente',
                style: TextStyle(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              // Localidad
              if (clienteLocalidad != null && clienteLocalidad!.isNotEmpty) ...[
                Text(
                  "🛖${clienteLocalidad!}",
                  style: TextStyle(fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (clienteObservaciones != null &&
                  clienteObservaciones!.isNotEmpty) ...[
                Text(
                  "📍 ${clienteObservaciones!}",
                  style: TextStyle(fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
