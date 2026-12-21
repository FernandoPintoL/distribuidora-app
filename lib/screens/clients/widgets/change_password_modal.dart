import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../services/api_service.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_piezas.dart';

/// Cambia el usuario y la contraseña con que entra el cliente. Si falla, dice
/// por qué sin cerrarse.
class ChangePasswordModal extends StatefulWidget {
  final Client client;

  const ChangePasswordModal({super.key, required this.client});

  /// true si se actualizó.
  static Future<bool> show(BuildContext context, Client client) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => ChangePasswordModal(client: client),
      ) ??
      false;

  @override
  State<ChangePasswordModal> createState() => _ChangePasswordModalState();
}

class _ChangePasswordModalState extends State<ChangePasswordModal> {
  final _formKey = GlobalKey<FormState>();
  late final _usuario = TextEditingController(text: _usuarioActual);
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  bool _visibles = false;
  bool _guardando = false;
  String? _error;

  String get _usuarioActual => widget.client.user?.usernick ?? '';

  @override
  void dispose() {
    _usuario.dispose();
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
    final error = await _actualizar();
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

  /// null si se actualizó; si no, por qué no.
  Future<String?> _actualizar() async {
    const generico = 'No se pudo actualizar el usuario';
    final usuario = _usuario.text.trim();
    try {
      final respuesta = await ApiService().post(
        '/clientes/${widget.client.id}/actualizar-password',
        data: {
          'password': _nueva.text,
          'password_confirmation': _repetida.text,
          if (usuario.isNotEmpty && usuario != _usuarioActual)
            'usernick': usuario,
        },
      );
      final datos = respuesta.data;
      if (datos is Map && datos['success'] == true) return null;
      return _motivo(datos) ?? generico;
    } on DioException catch (e) {
      final respuesta = e.response;
      if (respuesta == null) {
        return 'No se pudo conectar. Revisa tu internet e intenta de nuevo.';
      }
      return _motivo(respuesta.data) ?? generico;
    } catch (e) {
      debugPrint('❌ [ActualizarUsuario] $e');
      return generico;
    }
  }

  static String? _motivo(Object? datos) {
    if (datos is! Map) return null;
    final errores = datos['errors'];
    // El mensaje general no dice cuál de los datos está mal
    if (errores is Map && errores.containsKey('usernick')) {
      return 'Ese usuario no es válido o ya está en uso';
    }
    final mensaje = datos['message'];
    return mensaje is String && mensaje.isNotEmpty ? mensaje : null;
  }

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final error = _error;

    return PopScope(
      canPop: !_guardando,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Actualizar usuario'),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.client.nombre,
                style: TextStyle(
                  fontSize: 14,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
              const SizedBox(height: 16),
              if (error != null) ...[
                PedidoAviso(
                  icono: Icons.error_outline,
                  texto: error,
                  color: PedidoAviso.rojo(context),
                ),
                const SizedBox(height: 16),
              ],
              _campo(_usuario, 'Usuario', secreto: false),
              const SizedBox(height: 16),
              _campo(
                _nueva,
                'Contraseña nueva',
                validar: (texto) => texto.length < 8
                    ? 'Debe tener al menos 8 caracteres'
                    : null,
              ),
              const SizedBox(height: 16),
              _campo(
                _repetida,
                'Repite la nueva',
                validar: (texto) =>
                    texto != _nueva.text ? 'No coinciden' : null,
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
    String nombre, {
    String? Function(String)? validar,
    bool secreto = true,
    bool ultimo = false,
  }) => TextFormField(
    controller: controller,
    obscureText: secreto && !_visibles,
    autocorrect: false,
    enabled: !_guardando,
    textInputAction: ultimo ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: ultimo ? (_) => _guardar() : null,
    decoration: InputDecoration(
      labelText: nombre,
      errorMaxLines: 2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
    validator: (texto) => validar?.call(texto ?? ''),
  );
}
