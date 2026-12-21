import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../models/models.dart';
import '../../../utils/mapa_externo.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import '../../pedidos/widgets/resumen_piezas.dart';
import '../../products/widgets/catalogo_grilla.dart';
import '../../products/widgets/rangos_precio.dart';
import 'cliente_foto.dart';

const _dias = [
  'Domingo',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
];

/// [dia] de 0 (domingo) a 6, como lo guarda el servidor.
String nombreDia(int dia) => _dias[dia % 7];

/// "08:00 a 12:00"; el servidor a veces manda también los segundos.
String horarioDe(VentanaEntregaCliente ventana) {
  String corta(String hora) => hora.length > 5 ? hora.substring(0, 5) : hora;
  return '${corta(ventana.horaInicio)} a ${corta(ventana.horaFin)}';
}

IconData iconoVisita(TipoVisitaPreventista tipo) => switch (tipo) {
  TipoVisitaPreventista.COBRO => Icons.payments_outlined,
  TipoVisitaPreventista.TOMA_PEDIDO => Icons.shopping_cart_outlined,
  TipoVisitaPreventista.SUPERVISION => Icons.visibility_outlined,
  TipoVisitaPreventista.OTRO => Icons.more_horiz,
};

/// Plan de la semana e historial de visitas del cliente.
class VisitasTabWidget extends StatelessWidget {
  /// null = aún no se cargaron.
  final List<VisitaPreventistaCliente>? visitas;
  final String? error;
  final bool hayMas;
  final bool cargandoMas;
  final List<VentanaEntregaCliente> ventanas;
  final Future<void> Function() onRefresh;
  final VoidCallback onCargarMas;

  const VisitasTabWidget({
    super.key,
    required this.visitas,
    required this.error,
    required this.hayMas,
    required this.cargandoMas,
    required this.ventanas,
    required this.onRefresh,
    required this.onCargarMas,
  });

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final registradas = visitas;

    if (registradas == null) {
      final motivo = error;
      return motivo == null
          ? Center(child: CircularProgressIndicator(color: acento))
          : CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudieron cargar las visitas',
              detalle: motivo,
              accion: 'Reintentar',
              onAccion: onRefresh,
            );
    }
    final activas = ventanas.where((v) => v.activo).toList();

    if (registradas.isEmpty && activas.isEmpty) {
      return CatalogoMensaje(
        icono: Icons.assignment_outlined,
        titulo: 'Sin visitas registradas',
        detalle: 'Este cliente tampoco tiene días de visita programados',
        accion: 'Actualizar',
        onAccion: onRefresh,
      );
    }
    final total = '${registradas.length}${hayMas ? '+' : ''}';

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: acento,
      child: ListView(
        key: const PageStorageKey('cliente-visitas'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (activas.isEmpty)
            const PedidoAviso(
              texto: 'No hay días de visita programados para este cliente',
            )
          else
            _PlanSemanal(ventanas: activas, visitas: registradas),
          ResumenTitulo('Historial ($total)'),
          if (registradas.isEmpty)
            const PedidoAviso(texto: 'Aún no se registraron visitas'),
          for (final visita in registradas) _Visita(visita),
          if (hayMas)
            TextButton(
              onPressed: cargandoMas ? null : onCargarMas,
              style: TextButton.styleFrom(
                foregroundColor: acento,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(cargandoMas ? 'Cargando…' : 'Ver más visitas'),
            ),
        ],
      ),
    );
  }
}

/// Qué días de esta semana tocaba visitarlo y en cuáles se lo visitó.
class _PlanSemanal extends StatelessWidget {
  final List<VentanaEntregaCliente> ventanas;
  final List<VisitaPreventistaCliente> visitas;

  const _PlanSemanal({required this.ventanas, required this.visitas});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    // La semana va de domingo a sábado
    final inicio = DateTime(
      ahora.year,
      ahora.month,
      ahora.day - ahora.weekday % 7,
    );
    final fin = DateTime(inicio.year, inicio.month, inicio.day + 7);
    // Un día puede tener más de un horario
    final dias = ventanas.map((v) => v.diaSemana % 7).toSet().toList()..sort();
    final visitaDe = {
      for (final dia in dias)
        dia: visitas.where((v) {
          final fecha = v.fechaHoraVisita;
          return v.estadoVisita == EstadoVisitaPreventista.EXITOSA &&
              fecha.weekday % 7 == dia &&
              !fecha.isBefore(inicio) &&
              fecha.isBefore(fin);
        }).firstOrNull,
    };
    final hechas = visitaDe.values.nonNulls.length;
    final avance = hechas / dias.length;
    final color = avance >= 1
        ? RangoEnCarrito.verde(context)
        : avance < 0.5
        ? PedidoAviso.rojo(context)
        : Colors.orange;
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );

    return Container(
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Esta semana',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '$hechas de ${dias.length} '
                            '${dias.length == 1 ? 'día visitado' : 'días visitados'}',
                            style: suave,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${(avance * 100).round()}%',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: avance,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: HomeEstilo.fondoSuave(context),
                  color: color,
                ),
              ],
            ),
          ),
          for (final dia in dias) ...[
            Divider(height: 1, color: HomeEstilo.borde(context)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombreDia(dia),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(switch (visitaDe[dia]) {
                          final visita? =>
                            '${_fecha(visita.fechaHoraVisita)} · '
                                '${visita.tipoVisita.label}',
                          null =>
                            ventanas
                                .where((v) => v.diaSemana % 7 == dia)
                                .map(horarioDe)
                                .join(', '),
                        }, style: suave),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  visitaDe[dia] != null
                      ? const EstadoEtiqueta('Visitado', '#16A34A')
                      : const EstadoEtiqueta('Pendiente', '#D4A017'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _fecha(DateTime fecha) => DateFormat('dd/MM/yyyy HH:mm').format(fecha);

class _Visita extends StatelessWidget {
  final VisitaPreventistaCliente visita;

  const _Visita(this.visita);

  @override
  Widget build(BuildContext context) {
    final acento = HomeEstilo.acento(context);
    final suave = TextStyle(
      fontSize: 13,
      color: HomeEstilo.textoSuave(context),
    );
    final atendido = visita.estadoVisita == EstadoVisitaPreventista.EXITOSA;
    final observaciones = visita.observaciones?.trim() ?? '';
    final foto = visita.fotoLocal ?? '';
    final tienePunto = visita.latitud != 0 || visita.longitud != 0;
    final estilo = TextButton.styleFrom(foregroundColor: acento);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.fromLTRB(
        14,
        14,
        14,
        tienePunto || foto.isNotEmpty ? 4 : 14,
      ),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(iconoVisita(visita.tipoVisita), color: acento),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      visita.tipoVisita.label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(_fecha(visita.fechaHoraVisita), style: suave),
                    if (visita.preventistaNombre case final String nombre)
                      Text(nombre, style: suave),
                    if (visita.motivoNoAtencion case final motivo?)
                      Text(
                        motivo.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: PedidoAviso.rojo(context),
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      visita.dentroVentanaHoraria
                          ? 'Dentro del horario de visita'
                          : 'Fuera del horario de visita',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: visita.dentroVentanaHoraria
                            ? RangoEnCarrito.verde(context)
                            : Theme.of(context).brightness == Brightness.dark
                            ? Colors.orange.shade300
                            : Colors.orange.shade900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              EstadoEtiqueta(
                visita.estadoVisita.label,
                atendido ? '#16A34A' : '#DC2626',
              ),
            ],
          ),
          if (observaciones.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              observaciones,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ],
          if (tienePunto || foto.isNotEmpty)
            Wrap(
              children: [
                if (tienePunto)
                  TextButton(
                    onPressed: () =>
                        abrirEnMapa(context, visita.latitud, visita.longitud),
                    style: estilo,
                    child: const Text('Ver ubicación'),
                  ),
                if (foto.isNotEmpty)
                  TextButton(
                    onPressed: () => verFotoCompleta(context, foto),
                    style: estilo,
                    child: const Text('Ver foto'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
