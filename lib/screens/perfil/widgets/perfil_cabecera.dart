import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../services/role_based_router.dart';

/// Quién es el usuario, a continuación de la barra superior.
class PerfilCabecera extends StatelessWidget {
  final User? user;

  const PerfilCabecera(this.user, {super.key});

  @override
  Widget build(BuildContext context) {
    final nombre = user?.name.trim() ?? '';
    final usuario = user;

    return Container(
      // El mismo color que la barra, para que se vean como una sola pieza
      color: Theme.of(context).primaryColor,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.secondaryLight,
            foregroundColor: AppColors.primaryDark,
            child: nombre.isEmpty
                ? const Icon(Icons.person, size: 32)
                : Text(
                    nombre.characters.first.toUpperCase(),
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre.isEmpty ? 'Usuario' : nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                if (usuario != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    RoleBasedRouter.getRoleDescription(usuario),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondaryLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
