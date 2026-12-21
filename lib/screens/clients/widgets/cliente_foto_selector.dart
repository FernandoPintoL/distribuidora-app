import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../services/image_compression_service.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import 'cliente_foto.dart';

/// Foto del cliente, a continuación de la barra superior, con la opción de
/// tomar o elegir otra.
class ClienteFotoSelector extends StatefulWidget {
  /// null = se está creando.
  final Client? cliente;

  /// La elegida, que aún no se guardó.
  final File? nueva;
  final ValueChanged<File?> onCambio;

  const ClienteFotoSelector({
    super.key,
    required this.cliente,
    required this.nueva,
    required this.onCambio,
  });

  @override
  State<ClienteFotoSelector> createState() => _ClienteFotoSelectorState();
}

class _ClienteFotoSelectorState extends State<ClienteFotoSelector> {
  static const _lado = 96.0;

  bool _preparando = false;

  Future<void> _cambiar() async {
    FocusScope.of(context).unfocus();
    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).cardColor,
      builder: (hoja) {
        final acento = HomeEstilo.acento(hoja);
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.photo_camera_outlined, color: acento),
                title: const Text('Tomar foto'),
                onTap: () => Navigator.pop(hoja, ImageSource.camera),
              ),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: acento),
                title: const Text('Elegir de la galería'),
                onTap: () => Navigator.pop(hoja, ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
    if (origen == null || !mounted) return;
    await _elegir(origen);
  }

  Future<void> _elegir(ImageSource origen) async {
    final avisos = ScaffoldMessenger.of(context);
    try {
      if (origen == ImageSource.camera &&
          !(await Permission.camera.request()).isGranted) {
        avisos.showSnackBar(
          const SnackBar(
            content: Text('Se necesita permiso de cámara para tomar fotos'),
            action: SnackBarAction(
              label: 'Configurar',
              onPressed: openAppSettings,
            ),
          ),
        );
        return;
      }
      final elegida = await ImagePicker().pickImage(
        source: origen,
        maxWidth: 1000,
        maxHeight: 1000,
        imageQuality: 85,
      );
      if (elegida == null || !mounted) return;
      setState(() => _preparando = true);
      final foto = await ImageCompressionService.comprimirYValidarImagen(
        File(elegida.path),
      );
      if (mounted) widget.onCambio(foto);
    } catch (e) {
      debugPrint('❌ Error al elegir la foto: $e');
      avisos.showSnackBar(
        const SnackBar(content: Text('No se pudo usar esa foto')),
      );
    } finally {
      if (mounted) setState(() => _preparando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cliente = widget.cliente;
    final nueva = widget.nueva;
    final estilo = TextButton.styleFrom(
      foregroundColor: AppColors.secondaryLight,
    );
    final tieneFoto =
        nueva != null || (cliente?.fotoPerfil?.isNotEmpty ?? false);

    return Container(
      // El mismo color que la barra, para que se vean como una sola pieza
      color: Theme.of(context).primaryColor,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          GestureDetector(
            onTap: _preparando ? null : _cambiar,
            child: _preparando
                ? const SizedBox.square(
                    dimension: _lado,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.secondaryLight,
                      ),
                    ),
                  )
                : nueva != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(_lado / 4),
                    child: Image.file(
                      nueva,
                      width: _lado,
                      height: _lado,
                      fit: BoxFit.cover,
                    ),
                  )
                : cliente != null
                ? ClienteFoto(
                    cliente,
                    lado: _lado,
                    fondo: AppColors.secondaryLight,
                    letra: AppColors.primaryDark,
                  )
                : Container(
                    width: _lado,
                    height: _lado,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(_lado / 4),
                    ),
                    child: const Icon(
                      Icons.add_a_photo_outlined,
                      size: 34,
                      color: AppColors.secondaryLight,
                    ),
                  ),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: _preparando ? null : _cambiar,
                style: estilo,
                child: Text(tieneFoto ? 'Cambiar foto' : 'Agregar foto'),
              ),
              if (nueva != null)
                TextButton(
                  onPressed: _preparando ? null : () => widget.onCambio(null),
                  style: estilo,
                  child: const Text('Quitar la nueva'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
