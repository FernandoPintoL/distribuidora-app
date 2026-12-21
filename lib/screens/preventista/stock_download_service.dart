import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/api_service.dart';
import '../../services/print_service.dart';
import '../perfil/widgets/perfil_opciones.dart';

/// Servicio para descargar y compartir stock disponible
class StockDownloadService {
  final BuildContext context;

  StockDownloadService(this.context);

  void mostrarOpcionesDescargar() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (hoja) {
        PerfilOpcion opcion(
          IconData icono,
          Color color,
          String titulo,
          String detalle,
          VoidCallback descargar,
        ) => PerfilOpcion(
          icono: icono,
          color: color,
          titulo: titulo,
          detalle: detalle,
          onTap: () {
            Navigator.pop(hoja);
            descargar();
          },
        );
        Widget grupo(String titulo, List<Widget> opciones) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              PerfilOpciones(opciones),
            ],
          ),
        );

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                grupo('Lista de precios', [
                  opcion(
                    Icons.picture_as_pdf,
                    Colors.red,
                    'PDF',
                    'Para compartir o guardar',
                    descargarStockPdf,
                  ),
                  opcion(
                    Icons.image_outlined,
                    Colors.blue,
                    'Imagen',
                    'Para compartir',
                    () => descargarStockImagen(conStock: false),
                  ),
                ]),
                grupo('Lista de precios con stock', [
                  opcion(
                    Icons.picture_as_pdf,
                    Colors.red,
                    'PDF con stock',
                    'Incluye el stock disponible',
                    descargarStockPdfConStock,
                  ),
                  opcion(
                    Icons.image_outlined,
                    Colors.blue,
                    'Imagen con stock',
                    'Incluye el stock disponible',
                    () => descargarStockImagen(conStock: true),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> descargarStockPdf() async {
    _mostrarSnackBar('Descargando PDF...');

    try {
      final bytes = await ApiService().descargarStockDisponiblePdf();

      if (context.mounted) {
        await PrintService().abrirPdfDesdeBytes(
          pdfBytes: bytes,
          nombreArchivo: 'stock-disponible.pdf',
        );
      }
    } catch (e) {
      _mostrarError('No se pudo descargar. Intenta de nuevo');
      debugPrint('❌ Error descargando PDF: $e');
    }
  }

  Future<void> descargarStockPdfConStock() async {
    _mostrarSnackBar('Descargando PDF con stock...');

    try {
      final bytes = await ApiService().descargarStockDisponiblePdfConStock();

      if (context.mounted) {
        await PrintService().abrirPdfDesdeBytes(
          pdfBytes: bytes,
          nombreArchivo: 'stock-disponible-con-stock.pdf',
        );
      }
    } catch (e) {
      _mostrarError('No se pudo descargar. Intenta de nuevo');
      debugPrint('❌ Error descargando PDF con stock: $e');
    }
  }

  Future<void> descargarStockImagen({bool conStock = false}) async {
    _mostrarSnackBar(
      conStock ? 'Descargando imagen con stock...' : 'Descargando imagen...',
    );

    try {
      debugPrint(
        '🐍 Iniciando descarga de imagen Python (conStock: $conStock)',
      );
      final bytes = await ApiService().descargarStockDisponibleImagenPython(
        conStock: conStock,
      );

      if (context.mounted) {
        debugPrint(
          '✅ Imagen Python recibida: ${(bytes.length / 1024).toStringAsFixed(2)} KB',
        );
        _mostrarImagenConOpciones(bytes);
      }
    } catch (e) {
      _mostrarError('No se pudo descargar. Intenta de nuevo');
      debugPrint('❌ Error descargando imagen Python: $e');
    }
  }

  void _mostrarImagenConOpciones(List<int> imageBytes) {
    final fileName = 'stock-disponible.jpg';
    final isImage = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(
                Uint8List.fromList(imageBytes),
                fit: BoxFit.contain,
                height: 400,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                if (isImage)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _compartirImagenWhatsApp(imageBytes);
                      },
                      icon: const Icon(Icons.share),
                      label: const Text('WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                if (isImage) const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _compartirImagen(imageBytes, fileName: fileName);
                    },
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Compartir'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _compartirImagenWhatsApp(List<int> imageBytes) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/stock-disponible.png');
      await file.writeAsBytes(imageBytes);
      await Share.shareXFiles([XFile(file.path)]);
    } catch (e) {
      _mostrarError('Error: $e');
    }
  }

  Future<void> _compartirImagen(
    List<int> imageBytes, {
    String fileName = 'stock-disponible.jpg',
  }) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$fileName');
      await file.writeAsBytes(imageBytes);
      await Share.shareXFiles([XFile(file.path)]);
    } catch (e) {
      _mostrarError('Error: $e');
    }
  }

  void _mostrarSnackBar(String mensaje) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(mensaje), duration: const Duration(seconds: 10)),
      );
    }
  }

  void _mostrarError(String mensaje) {
    if (context.mounted) {
      // Saca el de "Descargando...", que si no taparía el error
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mensaje),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }
}
