import 'package:flutter/material.dart';
import '../../../../models/models.dart';
import '../../../../widgets/chofer/productos_agrupados_widget.dart';
import '../../../cliente/widgets/home/home_estilo.dart';
import '../../../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../../../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../../../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import '../../../visitas/widgets/orden_hojas.dart' show abrirHoja;
import '../../../visitas/widgets/orden_piezas.dart';
import '../../widgets/prestamo_piezas.dart';
import 'entrega_ayudas.dart';

/// Tarjeta de una entrega: qué lleva, a dónde y cuánto falta.
class EntregaCard extends StatefulWidget {
  final Entrega entrega;

  /// Abre el detalle.
  final VoidCallback onTap;

  /// Quien mira: no hace falta decirle que la lleva él.
  final int? usuarioId;

  const EntregaCard(
    this.entrega, {
    super.key,
    required this.onTap,
    this.usuarioId,
  });

  @override
  State<EntregaCard> createState() => _EntregaCardState();
}

class _EntregaCardState extends State<EntregaCard> {
  bool _verVentas = false;

  Entrega get entrega => widget.entrega;

  void _verProductos() => abrirHoja<void>(
    context,
    SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: ProductosAgrupadsWidget(entregaId: entrega.id),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final ventas = entrega.ventasVigentes;
    final fecha = entrega.fechaAsignacion?.toLocal();
    final vehiculo = entrega.vehiculo;
    final peso = entrega.pesoKg ?? 0;
    final localidades = entrega.nombresLocalidades;

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    'Entrega #${entrega.id}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  EstadoEtiqueta(
                    entrega.estadoEntregaNombre ?? entrega.estadoLabel,
                    entrega.estadoEntregaColor ?? entrega.estadoColor,
                  ),
                ],
              ),
              if (fecha != null)
                Text(
                  '${diaRelativo(fecha)}, ${horaDe(fecha)}',
                  style: TextStyle(fontSize: 13, color: suave),
                ),
              const SizedBox(height: 8),
              Text(
                [
                  ventas.length == 1 ? '1 venta' : '${ventas.length} ventas',
                  if (peso > 0) '${peso.round()} kg',
                ].join(' · '),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: HomeEstilo.acento(context),
                ),
              ),
              if (localidades.isNotEmpty)
                PrestamoDato(
                  Icons.location_on_outlined,
                  localidades.join(', '),
                  color: PrestamoCuenta.naranja(context),
                ),
              if (vehiculo != null)
                PrestamoDato(
                  Icons.local_shipping_outlined,
                  '${vehiculo.marca} ${vehiculo.modelo} · ${vehiculo.placa}',
                ),
              ...EntregaPersonas.datos(entrega, usuarioId: widget.usuarioId),
              if (entrega.enCamino && ventas.isNotEmpty) ...[
                const SizedBox(height: 12),
                AvanceEntrega(
                  hechas: entrega.ventasAtendidas,
                  total: ventas.length,
                ),
              ],
              Divider(height: 24, color: HomeEstilo.borde(context)),
              Row(
                children: [
                  Text('Total', style: TextStyle(fontSize: 14, color: suave)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      montoTexto(
                        ventas.fold(0.0, (suma, venta) => suma + venta.total),
                      ),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: suave),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: BotonSuave(
                      Icons.inventory_2_outlined,
                      'Productos',
                      onTap: _verProductos,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BotonSuave(
                      Icons.map_outlined,
                      'Mapa',
                      onTap: () => verVentasEnMapa(context, entrega.id, ventas),
                    ),
                  ),
                ],
              ),
              if (entrega.ventas.isNotEmpty) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => setState(() => _verVentas = !_verVentas),
                  style: TextButton.styleFrom(foregroundColor: suave),
                  iconAlignment: IconAlignment.end,
                  icon: Icon(
                    _verVentas ? Icons.expand_less : Icons.expand_more,
                  ),
                  label: Text(_verVentas ? 'Ocultar ventas' : 'Ver ventas'),
                ),
                if (_verVentas)
                  for (final venta in entrega.ventas) _Venta(venta),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Venta extends StatelessWidget {
  final Venta venta;

  const _Venta(this.venta);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () =>
        Navigator.pushNamed(context, '/venta-detalle', arguments: venta.id),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
      ),
      child: Row(
        children: [
          PrestamoFoto(
            nombre: venta.cliente?.nombre ?? '?',
            foto: venta.cliente?.fotoPerfil,
            lado: 40,
          ),
          const SizedBox(width: 10),
          Expanded(child: _datos(context)),
        ],
      ),
    ),
  );

  Widget _datos(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        venta.cliente?.nombre ?? 'Cliente sin nombre',
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      Row(
        children: [
          Expanded(
            child: Text(
              '#${venta.id} · ${montoTexto(venta.total)}',
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: venta.anulada
                ? const EstadoEtiqueta('Anulada', '#EF4444')
                : EstadoEtiqueta(
                    venta.estadoLogistico,
                    venta.estadoLogisticoColor,
                  ),
          ),
        ],
      ),
    ],
  );
}
