import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../utils/phone_utils.dart';
import '../../chofer/widgets/prestamo_piezas.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../products/widgets/rangos_precio.dart';

const _dias = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _meses = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "17 de diciembre"
String diaMes(DateTime fecha) => '${fecha.day} de ${_meses[fecha.month - 1]}';

/// "jueves 17 de diciembre"
String diaLargo(DateTime fecha) =>
    '${_dias[fecha.weekday - 1]} ${diaMes(fecha)}';

/// "Hoy", "Ayer" o "Jueves 17 de diciembre" (con el año si no es este).
String diaRelativo(DateTime fecha) {
  final hoy = DateTime.now();
  if (DateUtils.isSameDay(fecha, hoy)) return 'Hoy';
  if (DateUtils.isSameDay(fecha, DateUtils.addDaysToDate(hoy, -1))) {
    return 'Ayer';
  }
  final dia = diaLargo(fecha);
  return '${dia[0].toUpperCase()}${dia.substring(1)}'
      '${fecha.year == hoy.year ? '' : ' de ${fecha.year}'}';
}

/// "08:05"
String horaDe(DateTime fecha) =>
    [fecha.hour, fecha.minute].map((n) => '$n'.padLeft(2, '0')).join(':');

/// "08:00:00" → "08:00"
String? horaCorta(String? hora) =>
    hora != null && hora.length > 5 ? hora.substring(0, 5) : hora;

extension OrdenClienteTextos on ClienteOrdenDelDia {
  /// "08:00 a 12:00"
  String get horario => [
    horaCorta(ventanaHoraria.horaInicio),
    horaCorta(ventanaHoraria.horaFin),
  ].nonNulls.join(' a ');

  String get nombreLocalidad => localidad?.nombre ?? 'Sin localidad';

  bool get noAtendido => visitado && estadoVisita == 'NO_ATENDIDO';

  /// 0, 0 es que no se marcó el punto.
  bool get tieneMapa {
    final latitud = direccion.latitud;
    final longitud = direccion.longitud;
    return latitud != null &&
        longitud != null &&
        (latitud != 0 || longitud != 0);
  }

  /// La referencia ("frente al hotel") y la dirección, una por línea.
  String get lugar =>
      [direccion.observaciones, direccion.direccion].nonNulls.join('\n');

  /// "a las 10:32 por Ana"
  String get detalleVisita => [
    if (visitadoALas != null) 'a las ${horaCorta(visitadoALas)}',
    if (visitadoPor != null) 'por $visitadoPor',
  ].join(' ');
}

/// Estado de la visita, con su color.
class VisitaEtiqueta extends StatelessWidget {
  final ClienteOrdenDelDia cliente;

  const VisitaEtiqueta(this.cliente, {super.key});

  @override
  Widget build(BuildContext context) => cliente.noAtendido
      ? const EstadoEtiqueta('No atendió', '#DC2626')
      : cliente.visitado
      ? const EstadoEtiqueta('Visitado', '#16A34A')
      : const EstadoEtiqueta('Pendiente', '#D97706');
}

/// Barra de avance; en verde al terminar.
class AvanceVisitas extends StatelessWidget {
  final int hechas;
  final int total;

  const AvanceVisitas({super.key, required this.hechas, required this.total});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: total == 0 ? 0 : (hechas / total).clamp(0, 1).toDouble(),
    minHeight: 8,
    borderRadius: BorderRadius.circular(4),
    backgroundColor: HomeEstilo.fondoSuave(context),
    color: total > 0 && hechas >= total
        ? RangoEnCarrito.verde(context)
        : AppColors.secondaryLight,
  );
}

/// Lo que va del día: cuántos se visitaron y cuántos faltan.
class OrdenResumen extends StatelessWidget {
  final ResumenOrdenDelDia resumen;

  const OrdenResumen(this.resumen, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: HomeEstilo.tarjeta(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${resumen.visitados}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
              TextSpan(
                text: ' de ${resumen.totalClientes} visitados',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        AvanceVisitas(hechas: resumen.visitados, total: resumen.totalClientes),
        const SizedBox(height: 8),
        Text(
          switch (resumen.pendientes) {
            0 => 'Terminaste las visitas del día',
            1 => 'Falta 1 cliente',
            final n => 'Faltan $n clientes',
          },
          style: TextStyle(fontSize: 13, color: HomeEstilo.textoSuave(context)),
        ),
      ],
    ),
  );
}

/// Título de un grupo de clientes (una localidad o un horario).
class OrdenGrupoTitulo extends StatelessWidget {
  final String nombre;
  final int hechas;
  final int total;

  const OrdenGrupoTitulo({
    super.key,
    required this.nombre,
    required this.hechas,
    required this.total,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            nombre,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '$hechas de $total',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: hechas >= total
                ? RangoEnCarrito.verde(context)
                : HomeEstilo.textoSuave(context),
          ),
        ),
      ],
    ),
  );
}

/// Un cliente por visitar.
class OrdenClienteCard extends StatelessWidget {
  final ClienteOrdenDelDia cliente;
  final VoidCallback onTap;

  /// null = ya se visitó, o el usuario no puede registrar visitas.
  final VoidCallback? onVisita;
  final VoidCallback onPedido;

  /// null = sin punto en el mapa.
  final VoidCallback? onMapa;

  const OrdenClienteCard({
    super.key,
    required this.cliente,
    required this.onTap,
    required this.onVisita,
    required this.onPedido,
    required this.onMapa,
  });

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final telefono = cliente.telefono ?? '';

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PrestamoFoto(
                    nombre: cliente.nombre,
                    foto: cliente.fotoPerfil,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _buildDatos(context)),
                  if (telefono.isNotEmpty)
                    IconButton(
                      onPressed: () =>
                          PhoneUtils.llamarCliente(context, telefono),
                      tooltip: 'Llamar',
                      icon: Icon(Icons.phone_outlined, color: acento),
                    ),
                  if (onMapa != null)
                    IconButton(
                      onPressed: onMapa,
                      tooltip: 'Ver en el mapa',
                      icon: Icon(Icons.map_outlined, color: acento),
                    ),
                ],
              ),
              if (cliente.lugar.isNotEmpty)
                PrestamoDato(
                  Icons.location_on_outlined,
                  cliente.lugar,
                  lineas: 3,
                ),
              if (cliente.preventistaAsignado case final preventista?)
                PrestamoDato(Icons.badge_outlined, preventista),
              if (cliente.visitado && cliente.detalleVisita.isNotEmpty)
                PrestamoDato(
                  Icons.event_available_outlined,
                  'Visita ${cliente.detalleVisita}',
                  color: cliente.noAtendido
                      ? null
                      : RangoEnCarrito.verde(context),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (onVisita != null) ...[
                    Expanded(
                      flex: 4,
                      child: BotonSuave(
                        Icons.check_circle_outline,
                        'Marcar visita',
                        onTap: onVisita,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 3,
                    child: BotonSuave(
                      Icons.add_shopping_cart,
                      'Pedido',
                      onTap: onPedido,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDatos(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        cliente.nombre,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 2),
      Text(
        [cliente.codigoCliente, cliente.nombreLocalidad].nonNulls.join(' · '),
        style: TextStyle(fontSize: 13, color: HomeEstilo.textoSuave(context)),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          VisitaEtiqueta(cliente),
          Text(
            cliente.horario,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ],
  );
}
