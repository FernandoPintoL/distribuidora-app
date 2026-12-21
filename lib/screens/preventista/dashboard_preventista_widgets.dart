import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../cliente/widgets/home/home_estilo.dart';

const _verde = Color(0xFF16A34A);
const _ambar = Color(0xFFD97706);
const _rojo = Color(0xFFDC2626);

/// Más claro en modo oscuro, donde el color pleno no se lee.
Color _tono(BuildContext context, Color color) =>
    Theme.of(context).brightness == Brightness.dark
    ? Color.lerp(color, Colors.white, 0.35)!
    : color;

final _entero = NumberFormat('#,##0.##', 'es');
final _monto = NumberFormat('#,##0.00', 'es');

class _Tarjeta extends StatelessWidget {
  final Widget child;

  const _Tarjeta({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.symmetric(horizontal: HomeEstilo.margen),
    padding: const EdgeInsets.all(14),
    decoration: HomeEstilo.tarjeta(context),
    child: child,
  );
}

/// Un número grande con su etiqueta debajo. Sin nada que contar queda en gris.
class _Cantidad extends StatelessWidget {
  final int valor;
  final String etiqueta;
  final Color color;

  const _Cantidad(this.valor, this.etiqueta, this.color);

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _entero.format(valor),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: valor == 0 ? suave : _tono(context, color),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(etiqueta, style: TextStyle(fontSize: 13, color: suave)),
          ),
        ],
      ),
    );
  }
}

/// Los pedidos que tomó hoy, los que se entregan hoy y las ventas de hoy.
class PreventistaPedidosHoy extends StatelessWidget {
  final PreventistStats stats;

  const PreventistaPedidosHoy(this.stats, {super.key});

  @override
  Widget build(BuildContext context) {
    final separador = Divider(height: 24, color: HomeEstilo.borde(context));
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._pedidos('Creados hoy', stats.proformasCredasHoy),
          separador,
          ..._pedidos('Para entregar hoy', stats.proformasEntregaSolicitadaHoy),
          separador,
          ..._grupo('Ventas de hoy', [
            _Cantidad(stats.ventasAprobadas, 'Aprobadas', _verde),
            _Cantidad(stats.ventasAnuladas, 'Anuladas', _rojo),
            _Cantidad(stats.totalVentas, 'Total', HomeEstilo.acento(context)),
          ]),
        ],
      ),
    );
  }

  List<Widget> _pedidos(String titulo, ProformasHoy pedidos) => _grupo(titulo, [
    _Cantidad(pedidos.pendientes, 'Pendientes', _ambar),
    _Cantidad(pedidos.convertidas, 'Convertidos', _verde),
    _Cantidad(pedidos.rechazadas, 'Rechazados', _rojo),
  ]);

  List<Widget> _grupo(String titulo, List<Widget> cantidades) => [
    Text(
      titulo,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        for (final (i, cantidad) in cantidades.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          cantidad,
        ],
      ],
    ),
  ];
}

/// Avance de las visitas: el total y las localidades donde más falta.
class PreventistaVisitas extends StatelessWidget {
  static const _maximo = 4;

  /// `{localidad: {total, completadas, pendientes}}`
  final Map<String, dynamic> visitas;

  const PreventistaVisitas(this.visitas, {super.key});

  static int _leer(dynamic datos, String clave) =>
      datos is Map ? int.tryParse('${datos[clave]}') ?? 0 : 0;

  @override
  Widget build(BuildContext context) {
    final localidades = [
      for (final MapEntry(key: nombre, value: datos) in visitas.entries)
        (
          nombre: nombre,
          total: _leer(datos, 'total'),
          hechas: _leer(datos, 'completadas'),
        ),
    ]..sort((a, b) => (b.total - b.hechas).compareTo(a.total - a.hechas));
    final total = localidades.fold(0, (suma, l) => suma + l.total);
    final hechas = localidades.fold(0, (suma, l) => suma + l.hechas);
    final resto = localidades.length - _maximo;

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avance(
            nombre: 'Visitados',
            hechas: hechas,
            total: total,
            principal: true,
          ),
          Divider(height: 24, color: HomeEstilo.borde(context)),
          for (final (i, l) in localidades.take(_maximo).indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            _Avance(nombre: l.nombre, hechas: l.hechas, total: l.total),
          ],
          if (resto > 0) ...[
            const SizedBox(height: 12),
            Text(
              resto == 1 ? 'y 1 localidad más' : 'y $resto localidades más',
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Avance extends StatelessWidget {
  final String nombre;
  final int hechas;
  final int total;
  final bool principal;

  const _Avance({
    required this.nombre,
    required this.hechas,
    required this.total,
    this.principal = false,
  });

  @override
  Widget build(BuildContext context) {
    final completo = total > 0 && hechas >= total;
    final tamano = principal ? 15.0 : 14.0;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: tamano,
                  fontWeight: principal ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$hechas de $total',
              style: TextStyle(fontSize: tamano, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: total == 0 ? 0 : (hechas / total).clamp(0, 1).toDouble(),
          minHeight: principal ? 8 : 5,
          borderRadius: BorderRadius.circular(4),
          backgroundColor: HomeEstilo.fondoSuave(context),
          color: completo ? _tono(context, _verde) : AppColors.secondaryLight,
        ),
      ],
    );
  }
}

/// Lo principal son las unidades; el monto acompaña.
class PreventistaVentasMes extends StatelessWidget {
  final PreventistStats stats;

  const PreventistaVentasMes(this.stats, {super.key});

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final productos = stats.cantidadProductosVendidos;

    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${_entero.format(stats.cantidadTotalItemsVendidos)} unidades',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: HomeEstilo.acento(context),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            productos == 1
                ? 'de 1 producto distinto'
                : 'de ${_entero.format(productos)} productos distintos',
            style: TextStyle(fontSize: 14, color: suave),
          ),
          Divider(height: 24, color: HomeEstilo.borde(context)),
          Row(
            children: [
              Text(
                'Monto vendido',
                style: TextStyle(fontSize: 14, color: suave),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Bs ${_monto.format(stats.montoVendido)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Su cartera, y cuántos clientes tiene la distribuidora.
class PreventistaClientes extends StatelessWidget {
  final PreventistStats stats;

  const PreventistaClientes(this.stats, {super.key});

  @override
  Widget build(BuildContext context) {
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Cantidad(
                stats.totalClientesAsignados,
                'Asignados',
                HomeEstilo.acento(context),
              ),
              const SizedBox(width: 8),
              _Cantidad(stats.clientesActivos, 'Activos', _verde),
              const SizedBox(width: 8),
              _Cantidad(stats.clientesInactivos, 'Inactivos', _rojo),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'La distribuidora tiene ${_entero.format(stats.totalClientesBd)} '
            'clientes en total',
            style: TextStyle(
              fontSize: 13,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
        ],
      ),
    );
  }
}
