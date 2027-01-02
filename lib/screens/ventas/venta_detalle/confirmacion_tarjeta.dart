import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../chofer/widgets/prestamo_piezas.dart' show PrestamoDato;
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../pedidos/widgets/pedido_piezas.dart';

/// Lo que registró el chofer en una visita: resultado, pagos, devoluciones y
/// fotos.
class ConfirmacionTarjeta extends StatelessWidget {
  final EntregaVentaConfirmacion confirmacion;

  /// null = quien la ve no puede cambiarla.
  final VoidCallback? onEditar;
  final VoidCallback? onEliminar;

  const ConfirmacionTarjeta({
    super.key,
    required this.confirmacion,
    this.onEditar,
    this.onEliminar,
  });

  /// Cómo terminó la visita, y su color.
  static (String, String) resultadoDe(EntregaVentaConfirmacion confirmacion) =>
      switch (confirmacion.tipoConfirmacion.toUpperCase()) {
        'COMPLETA' => ('Entrega completa', '#16A34A'),
        'DEVOLUCION_PARCIAL' => ('Devolución parcial', '#F97316'),
        'RECHAZADO' => ('Rechazada', '#EF4444'),
        'CLIENTE_CERRADO' => ('Tienda cerrada', '#F97316'),
        'NO_CONTACTADO' => ('No contactado', '#F97316'),
        final otro => (otro, '#3B82F6'),
      };

  static double _numero(dynamic valor) => double.tryParse('$valor') ?? 0;

  static String _monto(double monto) => 'Bs ${monto.toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    final (nombre, color) = resultadoDe(confirmacion);
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final tipo = confirmacion.tipoConfirmacion.toUpperCase();
    final parcial = tipo == 'DEVOLUCION_PARCIAL';
    final pagos = tipo == 'COMPLETA' || parcial
        ? confirmacion.desglosePageos
        : const <DesglosePago>[];
    final devueltos = parcial
        ? (confirmacion.productosDevueltos ?? const []).whereType<Map>()
        : const <Map>[];
    final observaciones = confirmacion.observacionesLogistica?.trim() ?? '';
    final fotos = confirmacion.fotos ?? const [];
    final fecha = confirmacion.confirmadoEn;
    final rojo = PedidoAviso.rojo(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 6,
              children: [
                EstadoEtiqueta(nombre, color),
                if (fecha != null)
                  Text(
                    DateFormat('dd/MM/yyyy, HH:mm').format(fecha),
                    style: suave,
                  ),
              ],
            ),
          ),
          if (confirmacion.confirmadoPorNombre case final nombre?)
            PrestamoDato(Icons.person_outline, 'Registrada por $nombre'),
          if (pagos.isNotEmpty) ...[
            _titulo('Pagos'),
            for (final pago in pagos)
              _fila(pago.tipoPagoNombre, _monto(pago.monto)),
          ],
          if (devueltos.isNotEmpty) ...[
            _titulo('Productos devueltos'),
            for (final producto in devueltos)
              _fila(
                '${PedidoLinea.cantidadTexto(_numero(producto['cantidad']))} × '
                '${producto['producto_nombre'] ?? 'Producto'}',
                _monto(_numero(producto['subtotal'])),
              ),
            _fila(
              'Total devuelto',
              _monto(confirmacion.montoDevuelto ?? 0),
              color: rojo,
            ),
          ],
          if (observaciones.isNotEmpty) ...[
            _titulo('Observaciones'),
            Text(observaciones, style: const TextStyle(height: 1.4)),
          ],
          if (fotos.isNotEmpty) ...[
            const SizedBox(height: 12),
            _buildFotos(context, fotos),
          ],
          if (onEditar != null) ...[
            const SizedBox(height: 14),
            BotonSuave(Icons.edit_outlined, 'Editar entrega', onTap: onEditar),
          ],
          if (onEliminar != null)
            TextButton.icon(
              onPressed: onEliminar,
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                foregroundColor: rojo,
              ),
              icon: const Icon(Icons.delete_outline, size: 20),
              label: const Text('Eliminar entrega'),
            ),
        ],
      ),
    );
  }

  Widget _titulo(String texto) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(
      texto,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
  );

  Widget _fila(String nombre, String valor, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(nombre, style: TextStyle(fontSize: 14, color: color)),
        ),
        const SizedBox(width: 12),
        Text(
          valor,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _buildFotos(BuildContext context, List<String> fotos) {
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: fotos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Semantics(
          button: true,
          label: 'Ver foto ${i + 1}',
          child: GestureDetector(
            onTap: () => _ampliar(context, fotos[i]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: foto(context, fotos[i], 96, BoxFit.cover),
            ),
          ),
        ),
      ),
    );
  }

  /// Una foto de la visita; con [lado] null, a su tamaño.
  static Widget foto(
    BuildContext context,
    String url,
    double? lado,
    BoxFit fit,
  ) => CachedNetworkImage(
    imageUrl: url,
    width: lado,
    height: lado,
    fit: fit,
    placeholder: (_, _) => lado == null
        ? const Center(child: CircularProgressIndicator())
        : ColoredBox(color: HomeEstilo.fondoSuave(context)),
    errorWidget: (_, _, _) => Container(
      width: 96,
      height: 96,
      color: HomeEstilo.fondoSuave(context),
      child: Icon(
        Icons.image_not_supported_outlined,
        color: HomeEstilo.textoSuave(context),
      ),
    ),
  );

  void _ampliar(BuildContext context, String url) => showDialog(
    context: context,
    builder: (dialogo) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              child: Center(child: foto(dialogo, url, null, BoxFit.contain)),
            ),
          ),
          SafeArea(
            child: IconButton(
              onPressed: () => Navigator.pop(dialogo),
              tooltip: 'Cerrar',
              color: AppColors.secondaryLight,
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );
}
