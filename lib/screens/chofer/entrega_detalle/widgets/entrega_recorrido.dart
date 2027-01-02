import 'package:flutter/material.dart';
import '../../../../models/models.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../../products/widgets/rangos_precio.dart';
import '../../../visitas/widgets/orden_piezas.dart';
import '../../entregas_asignadas/widgets/entrega_ayudas.dart';

/// Por dónde va la entrega: carga, reparto y cierre, con sus horas.
class EntregaRecorrido extends StatelessWidget {
  final Entrega entrega;

  const EntregaRecorrido(this.entrega, {super.key});

  /// 0 = cargando, 1 = repartiendo, 2 = cerrada; null = cancelada u otro.
  static int? pasoDe(Entrega entrega) => switch (entrega.estado) {
    'PREPARACION_CARGA' ||
    'EN_CARGA' ||
    'LISTO_PARA_ENTREGA' ||
    'ASIGNADA' => 0,
    'ENTREGADO' => 2,
    _ => entrega.enCamino ? 1 : null,
  };

  DateTime? get _salida {
    for (final cambio in entrega.historialEstados) {
      if (cambio.estadoNuevo == 'EN_TRANSITO') return cambio.createdAt;
    }
    return entrega.fechaInicio;
  }

  /// "Hoy, 08:05" o "24 de diciembre, 08:05"
  static String? _hora(DateTime? fecha) {
    if (fecha == null) return null;
    final local = fecha.toLocal();
    final dia = DateUtils.isSameDay(local, DateTime.now())
        ? 'Hoy'
        : diaMes(local);
    return '$dia, ${horaDe(local)}';
  }

  @override
  Widget build(BuildContext context) {
    final paso = pasoDe(entrega);
    final ventas = entrega.ventasVigentes;
    final peso = entrega.pesoKg ?? 0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                [
                  ventas.length == 1 ? '1 venta' : '${ventas.length} ventas',
                  if (peso > 0) '${peso.round()} kg',
                ].join(' · '),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
              EstadoEtiqueta(
                entrega.estadoEntregaNombre ?? entrega.estadoLabel,
                entrega.estadoEntregaColor ?? entrega.estadoColor,
              ),
            ],
          ),
          if (paso != null) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, (nombre, fecha)) in [
                  ('Carga', entrega.fechaAsignacion),
                  ('En tránsito', _salida),
                  ('Entregada', entrega.fechaEntrega),
                ].indexed)
                  Expanded(
                    child: _Paso(
                      nombre,
                      i <= paso ? _hora(fecha) : null,
                      numero: i,
                      actual: paso,
                    ),
                  ),
              ],
            ),
          ],
          if (entrega.enCamino && ventas.isNotEmpty) ...[
            const SizedBox(height: 14),
            AvanceEntrega(
              hechas: entrega.ventasAtendidas,
              total: ventas.length,
            ),
          ],
          if (ventas.any((venta) => venta.tieneMapa)) ...[
            const SizedBox(height: 12),
            BotonSuave(
              Icons.map_outlined,
              'Ver todas en el mapa',
              onTap: () => verVentasEnMapa(context, entrega.id, ventas),
            ),
          ],
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  final String nombre;
  final String? hora;
  final int numero;
  final int actual;

  const _Paso(
    this.nombre,
    this.hora, {
    required this.numero,
    required this.actual,
  });

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final verde = RangoEnCarrito.verde(context);
    final borde = HomeEstilo.borde(context);
    // El último ya terminó cuando se llega a él
    final hecho = numero < actual || (numero == 2 && actual == 2);
    final ahora = numero == actual && !hecho;
    final (icono, color, lectura) = hecho
        ? (Icons.check_circle, verde, 'Hecho')
        : ahora
        ? (Icons.radio_button_checked, HomeEstilo.acento(context), 'Ahora')
        : (Icons.radio_button_unchecked, suave, 'Falta');
    Widget linea(bool hay, bool pasada) => Expanded(
      child: Container(
        height: 2,
        color: !hay
            ? null
            : pasada
            ? verde
            : borde,
      ),
    );

    return Column(
      children: [
        Row(
          children: [
            linea(numero > 0, numero <= actual),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                icono,
                size: 24,
                color: color,
                semanticLabel: lectura,
              ),
            ),
            linea(numero < 2, numero < actual),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          nombre,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: ahora ? FontWeight.w700 : FontWeight.w600,
            color: hecho || ahora ? null : suave,
          ),
        ),
        if (hora != null)
          Text(
            hora!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: suave),
          ),
      ],
    );
  }
}
