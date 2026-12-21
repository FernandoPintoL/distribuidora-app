import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../models/models.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../../../pedidos/widgets/pedido_piezas.dart';
import '../../../products/widgets/rangos_precio.dart';
import '../../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../../../ventas/venta_detalle/confirmacion_tarjeta.dart';
import '../../widgets/prestamo_piezas.dart';

/// De quién es la venta que se entrega, cuánto lleva y cuánto cuesta.
class VisitaVenta extends StatelessWidget {
  final Venta venta;

  const VisitaVenta(this.venta, {super.key});

  @override
  Widget build(BuildContext context) {
    final cliente = venta.cliente;
    final nombre = cliente?.nombre ?? 'Sin cliente';
    final unidades = venta.detalles.fold(0.0, (suma, d) => suma + d.cantidad);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PrestamoFoto(nombre: nombre, foto: cliente?.fotoPerfil),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      [
                        '#${venta.id}',
                        if (venta.tipoPago?.nombre case final pago?) pago,
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 13,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                unidades == 1
                    ? '1 unidad'
                    : '${PedidoLinea.cantidadTexto(unidades)} unidades',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                montoTexto(venta.total),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Los productos de la venta, para marcar cuántas unidades devolvió de cada uno.
class VisitaDevoluciones extends StatelessWidget {
  final List<VentaDetalle> detalles;
  final Map<int, int> devueltas;
  final void Function(int detalleId, int cantidad) onCambio;

  const VisitaDevoluciones({
    super.key,
    required this.detalles,
    required this.devueltas,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => Container(
    decoration: HomeEstilo.tarjeta(context),
    child: Column(
      children: [
        for (final (i, detalle) in detalles.indexed) ...[
          if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
          _buildProducto(context, detalle),
        ],
      ],
    ),
  );

  Widget _buildProducto(BuildContext context, VentaDetalle detalle) {
    final devueltos = devueltas[detalle.id] ?? 0;
    final nombre =
        detalle.producto?.nombre ?? detalle.nombreProducto ?? 'Producto';

    Widget boton(IconData icono, String accion, int cantidad) => IconButton(
      onPressed: cantidad < 0 || cantidad > detalle.cantidad
          ? null
          : () => onCambio(detalle.id, cantidad),
      tooltip: '$accion $nombre',
      color: HomeEstilo.acento(context),
      icon: Icon(icono),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Lleva ${PedidoLinea.cantidadTexto(detalle.cantidad)} · '
                  '${montoTexto(detalle.precioUnitario)} c/u',
                  style: TextStyle(
                    fontSize: 13,
                    color: HomeEstilo.textoSuave(context),
                  ),
                ),
              ],
            ),
          ),
          boton(Icons.remove_circle_outline, 'Quitar', devueltos - 1),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: Text(
              '$devueltos',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: devueltos > 0
                    ? PedidoAviso.rojo(context)
                    : HomeEstilo.textoSuave(context),
              ),
            ),
          ),
          boton(Icons.add_circle_outline, 'Devolver', devueltos + 1),
        ],
      ),
    );
  }
}

/// Cuánto se cobró con un medio de pago.
class MontoCampo extends StatelessWidget {
  final String nombre;
  final IconData icono;
  final TextEditingController controller;
  final bool activo;
  final VoidCallback onCambio;

  /// Pone lo que falta cobrar.
  final VoidCallback onTodo;

  const MontoCampo({
    super.key,
    required this.nombre,
    required this.icono,
    required this.controller,
    required this.activo,
    required this.onCambio,
    required this.onTodo,
  });

  static final _valido = RegExp(r'^\d*(?:[.,]\d{0,2})?$');

  static double valor(TextEditingController controller) =>
      double.tryParse(controller.text.replaceAll(',', '.')) ?? 0;

  static void escribir(TextEditingController controller, double monto) =>
      controller.text = monto <= 0.004
      ? ''
      : monto.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: activo,
    onChanged: (_) => onCambio(),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [
      TextInputFormatter.withFunction(
        (antes, ahora) => _valido.hasMatch(ahora.text) ? ahora : antes,
      ),
    ],
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    decoration: InputDecoration(
      labelText: nombre,
      prefixIcon: Icon(icono),
      prefixText: 'Bs ',
      suffixIcon: TextButton(
        onPressed: activo ? onTodo : null,
        style: TextButton.styleFrom(
          foregroundColor: HomeEstilo.acento(context),
          minimumSize: const Size(64, 48),
        ),
        child: Text('Todo', semanticsLabel: 'Todo en $nombre'),
      ),
    ),
  );
}

/// La cuenta: lo que debe pagar, lo cobrado y si falta o sobra.
class VisitaCuenta extends StatelessWidget {
  final double total;
  final double devuelto;

  /// Cobrado antes con otro medio de pago.
  final double otros;
  final double cobrado;

  const VisitaCuenta({
    super.key,
    required this.total,
    required this.devuelto,
    required this.otros,
    required this.cobrado,
  });

  @override
  Widget build(BuildContext context) {
    final aCobrar = (total - devuelto).clamp(0.0, double.infinity);
    final falta = aCobrar - cobrado;
    Widget monto(double valor, [Color? color]) => Text(
      montoTexto(valor),
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color),
    );

    return PedidoDatos([
      if (devuelto > 0) ...[
        ('Total', monto(total)),
        ('Devuelto', monto(-devuelto, PedidoAviso.rojo(context))),
      ],
      ('Debe pagar', monto(aCobrar)),
      if (otros > 0) ('Otros medios', monto(otros)),
      ('Cobrado', monto(cobrado, RangoEnCarrito.verde(context))),
      if (falta > 0.005)
        ('Falta', monto(falta, PrestamoCuenta.naranja(context)))
      else if (falta < -0.005)
        ('Cobrado de más', monto(-falta, PedidoAviso.rojo(context))),
    ]);
  }
}

/// Las fotos de la visita y el botón para tomar otra.
class VisitaFotos extends StatelessWidget {
  /// Enlaces de las ya guardadas y [File] de las nuevas.
  final List<Object> fotos;
  final VoidCallback onTomar;
  final void Function(int indice) onQuitar;

  const VisitaFotos({
    super.key,
    required this.fotos,
    required this.onTomar,
    required this.onQuitar,
  });

  static const _lado = 96.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (fotos.isNotEmpty) ...[
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (i, foto) in fotos.indexed)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: foto is File
                        ? Image.file(
                            foto,
                            width: _lado,
                            height: _lado,
                            fit: BoxFit.cover,
                          )
                        : ConfirmacionTarjeta.foto(
                            context,
                            '$foto',
                            _lado,
                            BoxFit.cover,
                          ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: IconButton(
                      onPressed: () => onQuitar(i),
                      tooltip: 'Quitar foto ${i + 1}',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.square(32),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
      ],
      BotonSuave(
        Icons.photo_camera_outlined,
        fotos.isEmpty ? 'Tomar foto' : 'Tomar otra foto',
        onTap: onTomar,
      ),
    ],
  );
}
