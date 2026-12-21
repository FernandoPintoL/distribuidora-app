import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../providers/providers.dart';
import '../../../cliente/widgets/home/home_estilo.dart';

class LogoutDialog {
  LogoutDialog._();

  static Future<void> show(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final navegador = Navigator.of(context);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres salir de tu cuenta en este teléfono?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(dialogo),
            ),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmado != true) return;
    // El login aparece en la primera pantalla: nada debe quedar encima
    navegador.popUntil((ruta) => ruta.isFirst);
    await auth.logout();
  }
}
