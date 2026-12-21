import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../extensions/theme_extension.dart';
import '../../models/consumo_datos.dart';
import '../../services/consumo_datos_service.dart';

/// Megas que consume la app por día y cuántos conviene tener
class ConsumoDatosScreen extends StatefulWidget {
  const ConsumoDatosScreen({super.key});

  @override
  State<ConsumoDatosScreen> createState() => _ConsumoDatosScreenState();
}

class _ConsumoDatosScreenState extends State<ConsumoDatosScreen> {
  final _service = ConsumoDatosService();
  ConsumoDatos? _datos;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    if (ConsumoDatosService.disponible) _cargar();
  }

  Future<void> _cargar() async {
    try {
      final datos = await _service.obtener();
      if (!mounted) return;
      setState(() {
        _datos = datos;
        _error = false;
      });
    } catch (e) {
      debugPrint('❌ Error leyendo consumo de datos: $e');
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = _datos;
    final Widget body;
    if (!ConsumoDatosService.disponible) {
      body = const _Mensaje('Esta medición solo está disponible en Android.');
    } else if (_error) {
      body = _Mensaje(
        'No se pudo leer el consumo de internet.',
        onReintentar: _cargar,
      );
    } else if (datos == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = RefreshIndicator(
        onRefresh: _cargar,
        child: ConsumoDatosContenido(datos: datos),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Consumo de megas')),
      body: SafeArea(child: body),
    );
  }
}

class ConsumoDatosContenido extends StatelessWidget {
  final ConsumoDatos datos;

  const ConsumoDatosContenido({super.key, required this.datos});

  static const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

  static Color _colorMovil(bool oscuro) =>
      oscuro ? const Color(0xFF338CED) : const Color(0xFF257DE0);
  static Color _colorWifi(bool oscuro) =>
      oscuro ? const Color(0xFFE76624) : const Color(0xFFF47230);

  String _etiqueta(int i, DateTime f) {
    if (i == 0) return 'Hoy';
    if (i == 1) return 'Ayer';
    final dia = f.day.toString().padLeft(2, '0');
    final mes = f.month.toString().padLeft(2, '0');
    return '${_dias[f.weekday - 1]} $dia/$mes';
  }

  @override
  Widget build(BuildContext context) {
    final suave = TextStyle(color: context.colorScheme.onSurfaceVariant);
    final completos = datos.diasCompletos.length;
    final mayor = datos.dias.fold<int>(1, (m, d) => math.max(m, d.total));
    // No listar los días anteriores al primer registro
    final ultimo = datos.dias.lastIndexWhere((d) => d.total > 0);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text('Megas recomendados por día', style: suave),
        const SizedBox(height: 4),
        Text(
          datos.hayDatos ? '${datos.mbRecomendados} MB' : 'Sin datos aún',
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.bold,
            color: _colorMovil(context.isDark),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          !datos.hayDatos
              ? 'Usa la app con normalidad y vuelve más tarde.'
              : completos == 0
              ? 'Estimación inicial solo con el uso de hoy. Será más precisa '
                    'después de unos días.'
              : 'Cubre tu día de mayor uso más un 20 % de margen, aunque no '
                    'tengas WiFi. Calculado con $completos '
                    '${completos == 1 ? 'día' : 'días'} de uso.',
          style: suave,
        ),
        const Divider(height: 32),
        _Dato('Hoy', ConsumoDatos.formatear(datos.hoy.total)),
        if (completos > 0) ...[
          _Dato('Promedio por día', ConsumoDatos.formatear(datos.promedio)),
          _Dato('Día de mayor uso', ConsumoDatos.formatear(datos.maximo)),
          _Dato(
            'Estimado para 30 días de uso',
            ConsumoDatos.formatear(datos.promedio * 30),
          ),
        ],
        if (ultimo >= 0) ...[
          const Divider(height: 32),
          const Text(
            'Últimos 30 días',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            children: [
              _Leyenda('Datos móviles', _colorMovil(context.isDark)),
              _Leyenda('WiFi', _colorWifi(context.isDark)),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i <= ultimo; i++)
            _FilaDia(
              etiqueta: _etiqueta(i, datos.dias[i].fecha),
              dia: datos.dias[i],
              mayor: mayor,
              colorMovil: _colorMovil(context.isDark),
              colorWifi: _colorWifi(context.isDark),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'Es el consumo que Android registra solo para esta app en este '
          'teléfono, incluido el segundo plano. Lo más reciente puede tardar '
          'unos minutos en aparecer. No incluye otras apps, como WhatsApp.'
          '${datos.movilConfiable ? '' : ' En esta versión de Android los '
                    'datos móviles pueden aparecer incompletos.'}',
          style: suave.copyWith(fontSize: 12),
        ),
      ],
    );
  }
}

class _Dato extends StatelessWidget {
  final String titulo;
  final String valor;

  const _Dato(this.titulo, this.valor);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(titulo)),
        const SizedBox(width: 12),
        Text(
          valor,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}

class _Leyenda extends StatelessWidget {
  final String texto;
  final Color color;

  const _Leyenda(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Text(texto, style: const TextStyle(fontSize: 12)),
    ],
  );
}

/// Fila de un día; al tocarla muestra el detalle por tipo de red
class _FilaDia extends StatelessWidget {
  final String etiqueta;
  final ConsumoDia dia;
  final int mayor;
  final Color colorMovil;
  final Color colorWifi;

  const _FilaDia({
    required this.etiqueta,
    required this.dia,
    required this.mayor,
    required this.colorMovil,
    required this.colorWifi,
  });

  @override
  Widget build(BuildContext context) {
    const f = ConsumoDatos.formatear;
    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 4),
      message:
          'Datos móviles: ${f(dia.movil)}\nWiFi: ${f(dia.wifi)}\n'
          'Descarga: ${f(dia.bajada)}\nSubida: ${f(dia.subida)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            SizedBox(width: 76, child: Text(etiqueta)),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final ambos = dia.movil > 0 && dia.wifi > 0;
                  final ancho = c.maxWidth - (ambos ? 2 : 0);
                  return Row(
                    children: [
                      _barra(ancho * dia.movil / mayor, colorMovil, !ambos),
                      if (ambos) const SizedBox(width: 2),
                      _barra(ancho * dia.wifi / mayor, colorWifi, true),
                    ],
                  );
                },
              ),
            ),
            SizedBox(
              width: 80,
              child: Text(
                f(dia.total),
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _barra(double ancho, Color color, bool extremo) => Container(
    width: ancho,
    height: 12,
    decoration: BoxDecoration(
      color: color,
      borderRadius: extremo
          ? const BorderRadius.horizontal(right: Radius.circular(4))
          : null,
    ),
  );
}

class _Mensaje extends StatelessWidget {
  final String texto;
  final VoidCallback? onReintentar;

  const _Mensaje(this.texto, {this.onReintentar});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(texto, textAlign: TextAlign.center),
          if (onReintentar != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ],
      ),
    ),
  );
}
