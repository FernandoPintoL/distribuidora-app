import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/models.dart';
import '../../../widgets/custom_time_picker_dialog.dart';
import '../../cliente/widgets/home/filtro_chip.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import 'visitas_tab_widget.dart';

/// Elige los días y el horario en que se visita al cliente.
class DiaVisitaHoja extends StatefulWidget {
  /// La que se corrige; null = se agregan nuevas.
  final VentanaEntregaCliente? actual;

  const DiaVisitaHoja._(this.actual);

  /// Una por cada día elegido; null si se cerró sin guardar.
  static Future<List<VentanaEntregaCliente>?> abrir(
    BuildContext context,
    VentanaEntregaCliente? actual,
  ) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).cardColor,
    builder: (_) => DiaVisitaHoja._(actual),
  );

  @override
  State<DiaVisitaHoja> createState() => _DiaVisitaHojaState();
}

class _DiaVisitaHojaState extends State<DiaVisitaHoja> {
  late final Set<int> _dias = {?widget.actual?.diaSemana};
  late TimeOfDay _desde = _leer(widget.actual?.horaInicio, 8);
  late TimeOfDay _hasta = _leer(widget.actual?.horaFin, 12);
  late bool _activo = widget.actual?.activo ?? true;
  String? _error;

  static TimeOfDay _leer(String? hora, int porDefecto) {
    final partes = (hora ?? '').split(':').map(int.tryParse).toList();
    final h = partes.first;
    if (h == null) return TimeOfDay(hour: porDefecto, minute: 0);
    return TimeOfDay(hour: h, minute: partes.elementAtOrNull(1) ?? 0);
  }

  static String _escribir(TimeOfDay hora) =>
      '${hora.hour.toString().padLeft(2, '0')}:'
      '${hora.minute.toString().padLeft(2, '0')}';

  void _tocarDia(int dia) => setState(() {
    _error = null;
    if (widget.actual != null) _dias.clear();
    if (!_dias.remove(dia)) _dias.add(dia);
  });

  Future<void> _elegirHora({required bool inicio}) async {
    final hora = await showCustomTimePicker(
      context: context,
      initialTime: inicio ? _desde : _hasta,
      helpText: inicio ? 'Desde' : 'Hasta',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (hora == null || !mounted) return;
    setState(() {
      _error = null;
      if (inicio) {
        _desde = hora;
      } else {
        _hasta = hora;
      }
    });
  }

  void _guardar() {
    final desde = _escribir(_desde);
    final hasta = _escribir(_hasta);
    final error = _dias.isEmpty
        ? 'Elige al menos un día'
        : hasta.compareTo(desde) <= 0
        ? 'La hora de fin debe ser mayor que la de inicio'
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, [
      for (final dia in _dias)
        VentanaEntregaCliente(
          diaSemana: dia,
          horaInicio: desde,
          horaFin: hasta,
          activo: _activo,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = widget.actual == null;
    final error = _error;
    const subtitulo = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              nuevo ? 'Agregar días de visita' : 'Editar día de visita',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (nuevo)
              Text(
                'Puedes elegir varios con el mismo horario',
                style: TextStyle(
                  fontSize: 13,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
            const SizedBox(height: 14),
            Wrap(
              runSpacing: 8,
              children: [
                // La semana se lee de lunes a domingo
                for (final dia in const [1, 2, 3, 4, 5, 6, 0])
                  FiltroChip(
                    nombre: nombreDia(dia),
                    activo: _dias.contains(dia),
                    onTap: () => _tocarDia(dia),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Hora(
                    'Desde',
                    _escribir(_desde),
                    onTap: () => _elegirHora(inicio: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Hora(
                    'Hasta',
                    _escribir(_hasta),
                    onTap: () => _elegirHora(inicio: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _activo,
              onChanged: (valor) => setState(() => _activo = valor),
              contentPadding: EdgeInsets.zero,
              activeTrackColor: AppColors.secondaryLight,
              activeThumbColor: AppColors.primaryDark,
              title: const Text('Activo', style: subtitulo),
            ),
            if (error != null) ...[
              PedidoAviso(
                icono: Icons.error_outline,
                texto: error,
                color: PedidoAviso.rojo(context),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _guardar,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppColors.secondaryLight,
                foregroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Listo',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hora extends StatelessWidget {
  final String nombre;
  final String hora;
  final VoidCallback onTap;

  const _Hora(this.nombre, this.hora, {required this.onTap});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        nombre,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      BotonSuave(Icons.schedule, hora, onTap: onTap),
    ],
  );
}
