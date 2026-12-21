import 'package:flutter/material.dart';
import '../../../../models/models.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../../pedidos/widgets/pedido_piezas.dart';
import '../../../products/widgets/rangos_precio.dart';
import '../../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../../../visitas/widgets/orden_piezas.dart';
import '../../entregas_asignadas/widgets/entrega_ayudas.dart';
import '../../widgets/prestamo_piezas.dart';

/// Qué lleva la entrega, a dónde, en qué vehículo y cuánto falta.
class EntregaResumen extends StatelessWidget {
  final Entrega entrega;

  const EntregaResumen(this.entrega, {super.key});

  /// "Puerto Quijarro (8), Arroyo Concepción (5)"
  String get _localidades {
    final cuantas = <String, int>{};
    for (final venta in entrega.ventasVigentes) {
      final nombre =
          venta.cliente?.localidad?.nombre ??
          venta.direccionCliente?.localidad?.nombre;
      if (nombre != null) cuantas[nombre] = (cuantas[nombre] ?? 0) + 1;
    }
    if (cuantas.isEmpty) return entrega.nombresLocalidades.join(', ');
    if (cuantas.length == 1) return cuantas.keys.first;
    final orden = cuantas.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in orden) '${e.key} (${e.value})'].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final ventas = entrega.ventasVigentes;
    final asignada = entrega.fechaAsignacion?.toLocal();
    final cerrada = entrega.fechaEntrega?.toLocal();
    final vehiculo = entrega.vehiculo;
    final capacidad = double.tryParse(vehiculo?.capacidadKg ?? '') ?? 0;
    final chofer = entrega.chofer?.nombreCompleto ?? '';
    final telefono = entrega.chofer?.telefono ?? '';
    final entregador = entrega.entregador ?? '';
    final peso = entrega.pesoKg ?? 0;
    final localidades = _localidades;
    final observaciones = entrega.observaciones?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: EstadoEtiqueta(
              entrega.estadoEntregaNombre ?? entrega.estadoLabel,
              entrega.estadoEntregaColor ?? entrega.estadoColor,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              ventas.length == 1 ? '1 venta' : '${ventas.length} ventas',
              if (peso > 0) '${peso.round()} kg',
            ].join(' · '),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: HomeEstilo.acento(context),
            ),
          ),
          if (asignada != null)
            Text('${diaRelativo(asignada)}, ${horaDe(asignada)}', style: suave),
          const SizedBox(height: 4),
          if (localidades.isNotEmpty)
            PrestamoDato(
              Icons.location_on_outlined,
              localidades,
              color: PrestamoCuenta.naranja(context),
              lineas: 4,
            ),
          PrestamoDato(
            Icons.local_shipping_outlined,
            vehiculo == null
                ? 'Sin vehículo asignado'
                : [
                    '${vehiculo.marca} ${vehiculo.modelo}',
                    vehiculo.placaFormato,
                    if (capacidad > 0) 'hasta ${capacidad.round()} kg',
                  ].join(' · '),
          ),
          if (chofer.isEmpty && entregador.isEmpty)
            const PrestamoDato(Icons.badge_outlined, 'Sin chofer asignado')
          else
            ...EntregaPersonas.datos(entrega),
          if (telefono.isNotEmpty) PrestamoTelefono(telefono),
          if (cerrada != null)
            PrestamoDato(
              Icons.check_circle_outline,
              'Cerrada: ${diaRelativo(cerrada)}, ${horaDe(cerrada)}',
              color: RangoEnCarrito.verde(context),
            ),
          if (observaciones.isNotEmpty) _Observaciones(observaciones),
          if (entrega.enCamino && ventas.isNotEmpty) ...[
            const SizedBox(height: 14),
            AvanceEntrega(
              hechas: entrega.ventasAtendidas,
              total: ventas.length,
            ),
          ],
          Divider(height: 24, color: HomeEstilo.borde(context)),
          Row(
            children: [
              Text('Total', style: suave.copyWith(fontSize: 14)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  montoTexto(
                    ventas.fold(0.0, (suma, venta) => suma + venta.total),
                  ),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (ventas.any((venta) => venta.tieneMapa)) ...[
            const SizedBox(height: 12),
            BotonSuave(
              Icons.map_outlined,
              'Ver todas en el mapa',
              onTap: () => verVentasEnMapa(context, ventas),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pueden ser larguísimas (el cierre anota cada venta): se abren al tocarlas.
class _Observaciones extends StatefulWidget {
  final String texto;

  const _Observaciones(this.texto);

  @override
  State<_Observaciones> createState() => _ObservacionesState();
}

class _ObservacionesState extends State<_Observaciones> {
  bool _abiertas = false;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => setState(() => _abiertas = !_abiertas),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: PrestamoDato(
            Icons.notes,
            widget.texto,
            lineas: _abiertas ? 100 : 2,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            _abiertas ? Icons.expand_less : Icons.expand_more,
            size: 20,
            color: HomeEstilo.textoSuave(context),
          ),
        ),
      ],
    ),
  );
}

/// Lo cobrado en la entrega y lo que quedó sin cobrar.
class EntregaCobros extends StatelessWidget {
  final CobrosEntrega cobros;

  const EntregaCobros(this.cobros, {super.key});

  static Color azul(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF60A5FA)
      : const Color(0xFF1D4ED8);

  @override
  Widget build(BuildContext context) {
    final verde = RangoEnCarrito.verde(context);
    final (:efectivo, :qr, :pendiente, :rechazado) = cobros;
    Widget monto(double valor, Color color, {double letra = 15}) => Text(
      montoTexto(valor),
      style: TextStyle(
        fontSize: letra,
        fontWeight: FontWeight.w700,
        color: valor > 0 ? color : HomeEstilo.textoSuave(context),
      ),
    );

    return PedidoDatos([
      ('Cobrado', monto(efectivo + qr, HomeEstilo.acento(context), letra: 20)),
      ('Efectivo', monto(efectivo, verde)),
      ('QR', monto(qr, azul(context))),
      ('Pendiente', monto(pendiente, PrestamoCuenta.naranja(context))),
      ('Rechazado', monto(rechazado, PedidoAviso.rojo(context))),
    ]);
  }
}
