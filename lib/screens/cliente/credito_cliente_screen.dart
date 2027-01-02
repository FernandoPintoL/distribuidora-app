import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/widgets.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'widgets/credito_piezas.dart';
import 'widgets/home/filtro_chip.dart';
import 'widgets/home/home_estilo.dart';

enum _Filtro {
  todas('Todas'),
  porPagar('Por pagar'),
  vencidas('Vencidas'),
  pagadas('Pagadas'),
  anuladas('Anuladas');

  final String nombre;
  const _Filtro(this.nombre);

  bool incluye(CreditoClienteCuenta cuenta) => switch (this) {
    todas => true,
    porPagar => cuenta.debe,
    vencidas => cuenta.vencida,
    pagadas => cuenta.pagada,
    anuladas => cuenta.anulada,
  };
}

String _bs(double monto) => 'Bs ${monto.toStringAsFixed(2)}';

/// "2026-11-28" o con hora a "28/11/2026".
String _fecha(String? fecha) {
  final partes = (fecha ?? '').split(RegExp('[T ]')).first.split('-');
  return partes.length == 3 ? partes.reversed.join('/') : '—';
}

String _dias(int dias) => dias == 1 ? '1 día' : '$dias días';

/// Todo el crédito de un cliente: lo que debe, lo que pagó y cada pago.
/// La abren el propio cliente y quien lo atiende.
class CreditoClienteScreen extends StatefulWidget {
  final int clienteId;
  final String clienteNombre;

  const CreditoClienteScreen({
    super.key,
    required this.clienteId,
    required this.clienteNombre,
  });

  @override
  State<CreditoClienteScreen> createState() => _CreditoClienteScreenState();
}

class _CreditoClienteScreenState extends State<CreditoClienteScreen> {
  DetallesCreditoCliente? _credito;
  String? _error;
  bool _cargando = true;

  /// Arranca con lo que se debe: pendientes y pagadas en parte.
  _Filtro _filtro = _Filtro.porPagar;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final creditos = context.read<ClienteCreditoProvider>();
    await creditos.cargarDetallesCreditoCliente(widget.clienteId);
    if (!mounted) return;
    final error = creditos.errorMessage;
    setState(() {
      _cargando = false;
      _error = error;
      // El provider conserva al cliente anterior si la carga falla
      if (error == null) _credito = creditos.detallesCreditoCliente;
    });
    if (error != null && _credito != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo actualizar el crédito')),
      );
    }
  }

  Future<void> _recargar() {
    setState(() {
      _cargando = true;
      _error = null;
    });
    return _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final propio =
        context.read<AuthProvider>().user?.clienteId == widget.clienteId;
    final credito = _credito;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: propio ? 'Mis créditos' : 'Créditos del cliente',
        actions: [
          IconButton(
            onPressed: _cargando ? null : _recargar,
            tooltip: 'Recargar',
            color: Colors.white,
            icon: _cargando
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: credito != null
          ? _buildCredito(credito, propio)
          : _error != null
          ? CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar el crédito',
              detalle: _error,
              accion: 'Reintentar',
              onAccion: _recargar,
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildCredito(DetallesCreditoCliente credito, bool propio) {
    final cuentas = credito.cuentas.where(_filtro.incluye).toList();

    return RefreshIndicator(
      onRefresh: _recargar,
      color: HomeEstilo.acento(context),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: cuentas.length + 1,
        itemBuilder: (context, i) => i == 0
            ? _buildCabecera(credito, propio, hay: cuentas.isNotEmpty)
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Cuenta(
                  cuentas[i - 1],
                  key: ValueKey(cuentas[i - 1].id),
                ),
              ),
      ),
    );
  }

  Widget _buildCabecera(
    DetallesCreditoCliente credito,
    bool propio, {
    required bool hay,
  }) {
    final vencidas = credito.cuentasVencidas;
    final suave = HomeEstilo.textoSuave(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Resumen(credito, propio: propio, nombre: widget.clienteNombre),
        if (vencidas.isNotEmpty) ...[
          const SizedBox(height: 12),
          PedidoAviso(
            icono: Icons.warning_amber_rounded,
            color: PedidoAviso.rojo(context),
            titulo: vencidas.length == 1
                ? '1 cuenta vencida'
                : '${vencidas.length} cuentas vencidas',
            texto: 'Suman ${_bs(credito.montoVencido)}',
          ),
        ],
        const ResumenTitulo('Historial'),
        if (credito.cuentas.isEmpty)
          Text(
            propio
                ? 'Aún no tienes compras a crédito'
                : 'Este cliente no tiene compras a crédito',
            style: TextStyle(fontSize: 14, color: suave),
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final filtro in _Filtro.values)
                  if (filtro == _Filtro.todas ||
                      filtro == _filtro ||
                      credito.cuentas.any(filtro.incluye))
                    FiltroChip(
                      nombre: filtro.nombre,
                      cantidad:
                          '${credito.cuentas.where(filtro.incluye).length}',
                      activo: filtro == _filtro,
                      onTap: () => setState(() => _filtro = filtro),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!hay)
            Text(
              _filtro == _Filtro.porPagar
                  ? 'No hay nada por pagar'
                  : 'No hay cuentas aquí',
              style: TextStyle(fontSize: 14, color: suave),
            ),
        ],
      ],
    );
  }
}

/// Lo que debe y cuánto le queda.
class _Resumen extends StatelessWidget {
  final DetallesCreditoCliente credito;
  final bool propio;
  final String nombre;

  const _Resumen(this.credito, {required this.propio, required this.nombre});

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    final uso = credito.porcentajeUtilizacion;
    final conLimite = credito.habilitado && !credito.sinLimite;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!propio) ...[
            Text(
              nombre,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            propio ? 'Debes' : 'Debe',
            style: TextStyle(fontSize: 14, color: suave),
          ),
          Text(
            _bs(credito.saldoUtilizado),
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: HomeEstilo.acento(context),
            ),
          ),
          const SizedBox(height: 12),
          if (conLimite) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (uso / 100).clamp(0, 1),
                minHeight: 8,
                backgroundColor: HomeEstilo.fondoSuave(context),
                color: uso > 100
                    ? PedidoAviso.rojo(context)
                    : uso > 80
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF16A34A),
                semanticsLabel: 'Crédito usado',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: CreditoMonto('Límite', _bs(credito.limiteCredito)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CreditoMonto(
                    'Disponible',
                    _bs(credito.saldoDisponible),
                  ),
                ),
              ],
            ),
            if (uso > 100)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  propio ? 'Pasaste tu límite' : 'Pasó su límite',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: PedidoAviso.rojo(context),
                  ),
                ),
              ),
          ] else
            CreditoMonto(
              'Límite',
              credito.habilitado ? 'Sin límite' : 'Crédito no habilitado',
            ),
        ],
      ),
    );
  }
}

/// Una compra a crédito. Si tiene pagos, al tocarla se ven.
class _Cuenta extends StatefulWidget {
  final CreditoClienteCuenta cuenta;

  const _Cuenta(this.cuenta, {super.key});

  @override
  State<_Cuenta> createState() => _CuentaState();
}

class _CuentaState extends State<_Cuenta> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final cuenta = widget.cuenta;
    final pagos = cuenta.pagos ?? const <PagoCredito>[];
    final suave = HomeEstilo.textoSuave(context);
    final gris = TextStyle(fontSize: 13, color: suave);
    final (estado, color) = switch (cuenta) {
      _ when cuenta.anulada => ('Anulada', '#64748B'),
      _ when cuenta.pagada => ('Pagada', '#16A34A'),
      _ when cuenta.vencida => (
        '${cuenta.pagadaEnParte ? 'Pagada en parte · ' : ''}'
            'Vencida hace ${_dias(cuenta.diasVencido ?? 0)}',
        '#EF4444',
      ),
      _ when cuenta.pagadaEnParte => ('Pagada en parte', '#3B82F6'),
      _ => ('Por pagar', '#F59E0B'),
    };

    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: pagos.isEmpty
            ? null
            : () => setState(() => _abierta = !_abierta),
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
                    cuenta.nombre,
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
                  // Las deudas cargadas a mano no tienen la fecha de la compra
                  cuenta.venta?.fecha != null
                      ? 'Compra del ${_fecha(cuenta.venta!.fecha)}'
                      : 'Registrada el ${_fecha(cuenta.fechaRegistro)}',
                  if (cuenta.debe)
                    '${cuenta.vencida ? 'Venció' : 'Vence'} el '
                        '${_fecha(cuenta.fechaVencimiento)}',
                ].join(' · '),
                style: gris,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CreditoMonto('Total', _bs(cuenta.montoOriginal)),
                  ),
                  if (!cuenta.anulada) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: CreditoMonto(
                        'Pagado',
                        _bs(cuenta.montoOriginal - cuenta.saldoPendiente),
                      ),
                    ),
                  ],
                  if (cuenta.debe) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: CreditoMonto('Falta', _bs(cuenta.saldoPendiente)),
                    ),
                  ],
                ],
              ),
              if (pagos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pagos.length == 1 ? '1 pago' : '${pagos.length} pagos',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: HomeEstilo.acento(context),
                        ),
                      ),
                    ),
                    Icon(
                      _abierta ? Icons.expand_less : Icons.expand_more,
                      color: HomeEstilo.acento(context),
                      semanticLabel: _abierta ? 'Ocultar pagos' : 'Ver pagos',
                    ),
                  ],
                ),
                if (_abierta)
                  for (final pago in pagos) _buildPago(pago),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPago(PagoCredito pago) {
    final recibo = pago.numeroRecibo?.trim() ?? '';
    final detalle = [
      ?pago.tipoPago?.nombre,
      if (recibo.isNotEmpty) 'Recibo $recibo',
      if (pago.anulado) 'Anulado',
    ].join(' · ');

    return CreditoPago(
      fecha: _fecha(pago.fechaPago),
      detalle: detalle,
      monto: _bs(pago.monto),
      anulado: pago.anulado,
    );
  }
}
