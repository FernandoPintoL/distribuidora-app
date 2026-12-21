import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../../services/api_service.dart';
import '../../chofer/prestamo_detalle_screen.dart';
import '../../chofer/widgets/prestamo_piezas.dart' show avisarPrestamo;
import '../../chofer/widgets/prestamo_vista.dart' show fechaCorta;
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/pedido_estado_etiqueta.dart';

/// Pide el préstamo completo (la venta solo trae una referencia) y abre su detalle.
Future<void> abrirPrestamoDeVenta(BuildContext context, PrestamoDeVenta p) async {
  try {
    final response = await ApiService().get('/prestamos-${p.tipo}/${p.id}');
    final data =
        (response.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    final prestamo = p.tipo == 'evento'
        ? PrestamoEvento.fromJson(data)
        : PrestamoCliente.fromJson(data);

    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PrestamoDetalleScreen(prestamo: prestamo, tipo: p.tipo),
      ),
    );
  } catch (e) {
    debugPrint('❌ No se pudo abrir el préstamo #${p.id}: $e');
    if (context.mounted) {
      avisarPrestamo(context, 'No se pudo abrir el préstamo', error: true);
    }
  }
}

/// Préstamos de prestables ligados a una venta: cada uno abre su detalle.
class VentaPrestamos extends StatelessWidget {
  final List<PrestamoDeVenta> prestamos;

  const VentaPrestamos(this.prestamos, {super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [for (final p in prestamos) _PrestamoEnlace(p)],
    );
  }
}

class _PrestamoEnlace extends StatefulWidget {
  final PrestamoDeVenta prestamo;

  const _PrestamoEnlace(this.prestamo);

  @override
  State<_PrestamoEnlace> createState() => _PrestamoEnlaceState();
}

class _PrestamoEnlaceState extends State<_PrestamoEnlace> {
  bool _abriendo = false;

  Future<void> _abrir() async {
    setState(() => _abriendo = true);
    await abrirPrestamoDeVenta(context, widget.prestamo);
    if (mounted) setState(() => _abriendo = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prestamo;
    final acento = HomeEstilo.acento(context);
    final (estado, color) = switch (p.estado) {
      'COMPLETAMENTE_DEVUELTO' => ('Devuelto', '#16A34A'),
      'PARCIALMENTE_DEVUELTO' => ('Devuelto en parte', '#F59E0B'),
      'ANULADO' => ('Anulado', '#DC2626'),
      'VENCIDO' => ('Vencido', '#DC2626'),
      _ => ('Pendiente', '#2563EB'),
    };
    final devolver = p.fechaEsperadaDevolucion;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: HomeEstilo.fondoSuave(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: HomeEstilo.borde(context)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _abriendo ? null : _abrir,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.inventory_2_outlined, color: acento),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Préstamo #${p.id}'
                        '${p.tipo == 'evento' ? ' · Evento' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (devolver != null && !p.devuelto && !p.anulado)
                        Text(
                          'Devolver hasta ${fechaCorta(devolver)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: HomeEstilo.textoSuave(context),
                          ),
                        ),
                    ],
                  ),
                ),
                EstadoEtiqueta(estado, color),
                const SizedBox(width: 4),
                _abriendo
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: acento,
                        ),
                      )
                    : Icon(Icons.chevron_right, color: acento),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
