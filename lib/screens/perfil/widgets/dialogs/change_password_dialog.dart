import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../../config/app_colors.dart';
import '../../../../services/api_service.dart';
import '../../../../services/auth_service.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/pedido_piezas.dart';

/// Pide la contraseña actual y la nueva. Si falla, dice por qué sin cerrarse.
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  static Future<void> show(BuildContext context) async {
    final avisos = ScaffoldMessenger.of(context);
    final cambiada = await showDialog<bool>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
    if (cambiada == true) {
      avisos.showSnackBar(
        const SnackBar(content: Text('Contraseña actualizada')),
      );
    }
  }

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  bool _visibles = false;
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetida.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_guardando || !_formKey.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    final error = await _cambiar();
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _guardando = false;
      _error = error;
    });
  }

  /// null si se cambió; si no, por qué no.
  Future<String?> _cambiar() async {
    try {
      final token = await AuthService().getToken();
      if (token == null) return 'Tu sesión venció. Vuelve a iniciar sesión.';

      final respuesta = await http
          .put(
            Uri.parse('${ApiService().baseUrl}/settings/password'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'current_password': _actual.text,
              'password': _nueva.text,
              'password_confirmation': _nueva.text,
            }),
          )
          .timeout(const Duration(seconds: 30));

      switch (respuesta.statusCode) {
        case 200:
          return null;
        case 401:
          return 'Tu sesión venció. Vuelve a iniciar sesión.';
        case 422:
          final datos = jsonDecode(respuesta.body);
          return (datos is Map ? datos['message'] as String? : null) ??
              'Revisa los datos.';
        default:
          return 'No se pudo cambiar la contraseña '
              '(error ${respuesta.statusCode}).';
      }
    } catch (e) {
      debugPrint('❌ [CambiarContraseña] $e');
      return 'No se pudo conectar. Revisa tu internet e intenta de nuevo.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final error = _error;

    return PopScope(
      canPop: !_guardando,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Cambiar contraseña'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null) ...[
                PedidoAviso(
                  icono: Icons.error_outline,
                  texto: error,
                  color: PedidoAviso.rojo(context),
                ),
                const SizedBox(height: 16),
              ],
              _campo(
                _actual,
                'Contraseña actual',
                (texto) =>
                    texto.isEmpty ? 'Escribe tu contraseña actual' : null,
              ),
              const SizedBox(height: 16),
              _campo(
                _nueva,
                'Contraseña nueva',
                (texto) => texto.length < 8
                    ? 'Debe tener al menos 8 caracteres'
                    : texto == _actual.text
                    ? 'Debe ser distinta de la actual'
                    : null,
              ),
              const SizedBox(height: 16),
              _campo(
                _repetida,
                'Repite la nueva',
                (texto) => texto != _nueva.text ? 'No coinciden' : null,
                ultimo: true,
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _visibles = !_visibles),
                  style: TextButton.styleFrom(foregroundColor: acento),
                  icon: Icon(
                    _visibles
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                  label: Text(_visibles ? 'Ocultar' : 'Mostrar'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _guardando ? null : () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: acento),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: _guardando ? null : _guardar,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.secondaryLight,
              foregroundColor: AppColors.primaryDark,
            ),
            child: _guardando
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Widget _campo(
    TextEditingController controller,
    String nombre,
    String? Function(String) validar, {
    bool ultimo = false,
  }) => TextFormField(
    controller: controller,
    obscureText: !_visibles,
    enabled: !_guardando,
    textInputAction: ultimo ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: ultimo ? (_) => _guardar() : null,
    decoration: InputDecoration(
      labelText: nombre,
      errorMaxLines: 2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
    validator: (texto) => validar(texto ?? ''),
  );
}
