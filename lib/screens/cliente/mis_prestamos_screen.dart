import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../chofer/widgets/prestamo_vista.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import '../products/widgets/rangos_precio.dart';
import 'widgets/credito_piezas.dart';
import 'widgets/home/filtro_chip.dart';
import 'widgets/home/home_estilo.dart';

enum _Filtro {
  todos('Todos'),
  porDevolver('Por devolver'),
  atrasados('Atrasados'),
  devueltos('Devueltos'),
  anulados('Anulados');

  final String nombre;
  const _Filtro(this.nombre);

  bool incluye(PrestamoVista prestamo) => switch (this) {
    todos => true,
    porDevolver => prestamo.activo,
    atrasados => _atrasado(prestamo),
    devueltos => prestamo.terminado,
    anulados => prestamo.cancelado,
  };
}

bool _atrasado(PrestamoVista prestamo) =>
    prestamo.vencido || prestamo.estado == 'VENCIDO';

String _bs(double monto) => 'Bs ${monto.toStringAsFixed(2)}';

/// Las canastillas y embases que tiene prestados el cliente: qué le falta
/// devolver, qué devolvió y su garantía.
class MisPrestamosScreen extends StatefulWidget {
  final int clienteId;

  const MisPrestamosScreen({super.key, required this.clienteId});

  @override
  State<MisPrestamosScreen> createState() => _MisPrestamosScreenState();
}

class _MisPrestamosScreenState extends State<MisPrestamosScreen> {
  List<PrestamoVista>? _prestamos;
  bool _cargando = true;
  _Filtro _filtro = _Filtro.porDevolver;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final datos = await context.read<PrestamosProvider>().prestamosDelCliente(
      widget.clienteId,
    );
    if (!mounted) return;
    setState(() {
      _cargando = false;
      if (datos == null) return;
      _prestamos =
          [
            for (final p in datos.clientes) PrestamoVista(p, 'cliente'),
            for (final p in datos.eventos) PrestamoVista(p, 'evento'),
          ]..sort(
            (a, b) => (b.prestadoEl ?? DateTime(0)).compareTo(
              a.prestadoEl ?? DateTime(0),
            ),
          );
    });
    if (datos == null && _prestamos != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudieron actualizar los préstamos'),
        ),
      );
    }
  }

  Future<void> _recargar() {
    setState(() => _cargando = true);
    return _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final prestamos = _prestamos;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Mis préstamos',
        actions: [
          IconButton(
            onPressed: _cargando ? null : _recargar,
            tooltip: 'Recargar',
            color: Colors.white,
            disabledColor: Colors.white54,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: prestamos != null
          ? _buildPrestamos(prestamos)
          : _cargando
          ? const Center(child: CircularProgressIndicator())
          : CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudieron cargar tus préstamos',
              detalle: 'Revisa tu conexión e intenta de nuevo',
              accion: 'Reintentar',
              onAccion: _recargar,
            ),
    );
  }

  Widget _buildPrestamos(List<PrestamoVista> todos) {
    final visibles = todos.where(_filtro.incluye).toList();
    final atrasados = todos.where(_atrasado).length;
    final suave = TextStyle(
      fontSize: 14,
      height: 1.4,
      color: HomeEstilo.textoSuave(context),
    );

    return RefreshIndicator(
      onRefresh: _recargar,
      color: HomeEstilo.acento(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _Resumen(todos.where((p) => p.activo)),
          if (atrasados > 0) ...[
            const SizedBox(height: 12),
            PedidoAviso(
              icono: Icons.warning_amber_rounded,
              color: PedidoAviso.rojo(context),
              titulo: atrasados == 1
                  ? '1 préstamo atrasado'
                  : '$atrasados préstamos atrasados',
              texto: 'Ya pasó la fecha en que debías devolverlo.',
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Son las canastillas y embases que te prestamos. Si dejaste una '
            'garantía, te la entregamos al devolverlos; lo que se pierda o se '
            'dañe se descuenta de ella.',
            style: suave,
          ),
          const ResumenTitulo('Historial'),
          if (todos.isEmpty)
            Text('No tienes préstamos registrados', style: suave)
          else ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final filtro in _Filtro.values)
                    if (filtro == _Filtro.todos ||
                        filtro == _filtro ||
                        todos.any(filtro.incluye))
                      FiltroChip(
                        nombre: filtro.nombre,
                        cantidad: '${todos.where(filtro.incluye).length}',
                        activo: filtro == _filtro,
                        onTap: () => setState(() => _filtro = filtro),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (visibles.isEmpty)
              Text(
                _filtro == _Filtro.porDevolver
                    ? 'No tienes nada por devolver'
                    : 'No hay préstamos aquí',
                style: suave,
              ),
            for (final prestamo in visibles)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Prestamo(
                  prestamo,
                  key: ValueKey((prestamo.tipo, prestamo.id)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Cuánto falta devolver, por tipo de artículo.
class _Resumen extends StatelessWidget {
  final Iterable<PrestamoVista> activos;

  const _Resumen(this.activos);

  @override
  Widget build(BuildContext context) {
    final porTipo = <String, int>{};
    for (final articulo in activos.expand((p) => p.articulos)) {
      if (articulo.faltan == 0) continue;
      porTipo.update(
        articulo.tipo,
        (n) => n + articulo.faltan,
        ifAbsent: () => articulo.faltan,
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Te falta devolver',
            style: TextStyle(
              fontSize: 14,
              color: HomeEstilo.textoSuave(context),
            ),
          ),
          Text(
            porTipo.isEmpty
                ? 'Nada'
                : unidades(porTipo.values.reduce((a, b) => a + b)),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: HomeEstilo.acento(context),
            ),
          ),
          if (porTipo.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                for (final MapEntry(key: tipo, value: n) in porTipo.entries)
                  CreditoMonto('${tipo}s', '$n'),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Un préstamo. Si tiene devoluciones, al tocarlo se ven.
class _Prestamo extends StatefulWidget {
  final PrestamoVista prestamo;

  const _Prestamo(this.prestamo, {super.key});

  @override
  State<_Prestamo> createState() => _PrestamoState();
}

class _PrestamoState extends State<_Prestamo> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.prestamo;
    final devoluciones = p.devoluciones;
    final atrasado = _atrasado(p);
    final gris = TextStyle(
      fontSize: 13,
      height: 1.4,
      color: HomeEstilo.textoSuave(context),
    );
    final (estado, color) = switch (p) {
      _ when p.cancelado => ('Anulado', '#64748B'),
      _ when p.terminado => ('Devuelto', '#16A34A'),
      _ when atrasado => ('Atrasado', '#EF4444'),
      _ when p.estado == 'PARCIALMENTE_DEVUELTO' => (
        'Devuelto en parte',
        '#3B82F6',
      ),
      _ => ('Por devolver', '#F59E0B'),
    };

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: devoluciones.isEmpty
            ? null
            : () => setState(() => _abierto = !_abierto),
        child: Padding(
          padding: const EdgeInsets.all(14),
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
                    'Préstamo #${p.id}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  EstadoEtiqueta(estado, color),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (p.tipo == 'evento') 'Evento: ${p.nombre}',
                  for (final (nombre, valor) in p.datos)
                    if (nombre == 'Venta') 'De tu compra $valor',
                  'Prestado el ${fechaCorta(p.prestadoEl)}',
                  if (p.activo && p.devolverEl != null)
                    '${atrasado ? 'Debías devolverlo' : 'Devuélvelo hasta'} '
                        'el ${fechaCorta(p.devolverEl)}',
                ].join('\n'),
                style: gris,
              ),
              for (final articulo in p.articulos)
                _buildArticulo(articulo, p.activo, gris),
              if (p.garantia > 0) ...[
                const SizedBox(height: 12),
                CreditoMonto('Garantía que dejaste', _bs(p.garantia)),
              ],
              if (devoluciones.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        devoluciones.length == 1
                            ? '1 devolución'
                            : '${devoluciones.length} devoluciones',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: HomeEstilo.acento(context),
                        ),
                      ),
                    ),
                    Icon(
                      _abierto ? Icons.expand_less : Icons.expand_more,
                      color: HomeEstilo.acento(context),
                      semanticLabel: _abierto
                          ? 'Ocultar devoluciones'
                          : 'Ver devoluciones',
                    ),
                  ],
                ),
                if (_abierto)
                  for (final devolucion in devoluciones)
                    _buildDevolucion(devolucion, gris),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArticulo(PrestamoArticulo a, bool activo, TextStyle gris) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.nombre,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    [
                      a.tipo,
                      'Prestado ${a.prestadas}',
                      'Devuelto ${a.buenas + a.danadas}'
                          '${a.danadas > 0 ? ' (${a.danadas} con daño)' : ''}',
                    ].join(' · '),
                    style: gris,
                  ),
                ],
              ),
            ),
            if (activo) ...[
              const SizedBox(width: 12),
              Text(
                a.faltan == 0 ? 'Completo' : 'Faltan ${a.faltan}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: a.faltan == 0
                      ? RangoEnCarrito.verde(context)
                      : HomeEstilo.acento(context),
                ),
              ),
            ],
          ],
        ),
      );

  Widget _buildDevolucion(PrestamoDevolucion d, TextStyle gris) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          fechaCorta(fechaPrestamo(d.fecha)),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        Text(
          [
            for (final articulo in widget.prestamo.articulos)
              if (d.cantidades[articulo.id] case (
                final buenas,
                final danadas,
              ) when buenas + danadas > 0)
                '${buenas + danadas} × ${articulo.nombre}'
                    '${danadas > 0 ? ' ($danadas con daño)' : ''}',
            if (d.garantia > 0) 'Te devolvimos ${_bs(d.garantia)} de garantía',
            if (d.cobrado > 0) 'Se cobró ${_bs(d.cobrado)} por daños',
          ].join('\n'),
          style: gris,
        ),
      ],
    ),
  );
}
