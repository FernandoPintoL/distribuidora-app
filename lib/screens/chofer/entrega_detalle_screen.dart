import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../models/recorrido.dart';
import '../../providers/providers.dart';
import '../../widgets/chofer/productos_agrupados_widget.dart';
import '../../widgets/splash_carga.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BarraAccion;
import '../pedidos/widgets/pedido_piezas.dart' show PedidoTexto;
import '../pedidos/widgets/resumen_piezas.dart' show ResumenTitulo;
import '../products/widgets/catalogo_grilla.dart';
import 'entrega_detalle/confirmar_entrega_venta_screen.dart';
import 'entrega_detalle/widgets/entrega_recorrido.dart';
import 'entrega_detalle/widgets/entrega_resumen.dart';
import 'entrega_detalle/widgets/entrega_venta_card.dart';
import 'entregas_asignadas/widgets/entrega_ayudas.dart' show VentaEnMapa;
import 'widgets/cercania.dart';
import 'widgets/prestamo_piezas.dart' show avisarPrestamo;

/// Una entrega: por dónde va y, según el paso, lo que toca hacer primero.
class EntregaDetalleScreen extends StatefulWidget {
  final int entregaId;

  const EntregaDetalleScreen({super.key, required this.entregaId});

  @override
  State<EntregaDetalleScreen> createState() => _EntregaDetalleScreenState();
}

enum _Seccion { ventas, productos, cobros, datos }

/// Lo que se hace con la entrega según en qué paso está.
typedef _Paso = ({
  String boton,
  String pregunta,
  String detalle,
  String haciendo,
  String listo,
  Future<bool> Function() hacer,
});

class _EntregaDetalleScreenState extends State<EntregaDetalleScreen> {
  // Propias: el provider guarda solo la última que se abrió
  Entrega? _entrega;
  VentasEntrega? _ventas;
  String? _error;
  String? _errorVentas;

  /// La que se eligió; null = la que toca según el paso.
  _Seccion? _elegida;

  /// Lo que se está haciendo con la entrega; null = nada.
  String? _haciendo;
  bool _cargando = false;

  /// Cómo se ordenan las que faltan y desde qué punto; null = sin ordenar.
  Cerca? _cerca;
  LatLng? _desde;
  bool _ubicando = false;

  /// Cambia al recargar, para que los productos se vuelvan a pedir.
  int _carga = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _cargar();
    });
  }

  Future<void> _cargar() async {
    final provider = context.read<EntregaProvider>();
    setState(() {
      _cargando = true;
      _error = _errorVentas = null;
    });
    final (bien, ventas) = await (
      provider.obtenerEntrega(widget.entregaId),
      provider.obtenerVentasResumidas(widget.entregaId),
    ).wait;
    if (!mounted) return;
    setState(() {
      _cargando = false;
      if (bien) _entrega = provider.entregaActual;
      _ventas = ventas.data ?? _ventas;
      _error = bien ? null : provider.errorMessage ?? 'Intenta de nuevo';
      _errorVentas = ventas.success ? null : ventas.message;
      _carga++;
    });
    if (_entrega != null && (_error ?? _errorVentas) != null) {
      avisarPrestamo(context, 'No se pudo actualizar la entrega', error: true);
    }
  }

  _Paso? _pasoDe(Entrega entrega) {
    if (entrega.soloLectura) return null;
    final provider = context.read<EntregaProvider>();
    final id = entrega.id;
    final ventas = entrega.ventasVigentes.length;
    final saliendo =
        '${ventas == 1 ? 'Pasando la venta' : 'Pasando las $ventas ventas'} a '
        '"En tránsito" y avisando a los clientes…\n'
        'Puede tardar un poco, no cierres la app.';
    return switch (entrega.estado) {
      'PREPARACION_CARGA' || 'EN_CARGA' => (
        boton: 'Carga lista: salir a repartir',
        pregunta: '¿Ya está toda la carga en el vehículo?',
        detalle:
            'La entrega y sus ventas pasarán a "En tránsito" y se avisará a '
            'los clientes.',
        haciendo: saliendo,
        listo: 'Carga confirmada: ya puedes repartir',
        hacer: () => provider.confirmarCargoCompleto(id),
      ),
      'LISTO_PARA_ENTREGA' || 'ASIGNADA' => (
        boton: 'Salir a repartir',
        pregunta: '¿Sales a repartir?',
        detalle: 'La entrega y sus ventas pasarán a "En tránsito".',
        haciendo: saliendo,
        listo: 'Entrega iniciada',
        hacer: () => provider.iniciarRuta(
          id,
          latitud: entrega.latitudeDestino ?? 0,
          longitud: entrega.longitudeDestino ?? 0,
        ),
      ),
      'LLEGO' => (
        boton: 'Marcar como entregada',
        pregunta: '¿Entregaste toda la carga?',
        detalle: 'La entrega quedará como entregada.',
        haciendo: 'Marcando la entrega como entregada…',
        listo: 'Entrega marcada como entregada',
        hacer: () => provider.marcarCargaEntregada(id),
      ),
      _ => null,
    };
  }

  Future<void> _dar(_Paso paso) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogo) => AlertDialog(
        title: Text(paso.pregunta),
        content: Text(paso.detalle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogo),
            style: TextButton.styleFrom(
              foregroundColor: HomeEstilo.acento(dialogo),
            ),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogo, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;

    setState(() => _haciendo = paso.haciendo);
    final bien = await paso.hacer();
    if (!mounted) return;
    final error = context.read<EntregaProvider>().errorMessage;
    if (bien) {
      setState(() => _haciendo = 'Listo. Actualizando la entrega…');
      await _cargar();
      if (!mounted) return;
    }
    setState(() => _haciendo = null);
    avisarPrestamo(
      context,
      bien ? paso.listo : error ?? 'No se pudo completar. Intenta de nuevo',
      error: !bien,
    );
  }

  void _alternarOrden(Cerca cerca) =>
      _cerca == cerca ? setState(() => _cerca = null) : _ordenar(cerca);

  Future<void> _ordenar(Cerca cerca) async {
    setState(() => _ubicando = true);
    final desde = await cerca.ubicar(context);
    if (!mounted) return;
    setState(() {
      _ubicando = false;
      if (desde == null) return;
      _cerca = cerca;
      _desde = desde;
    });
  }

  Future<void> _abrirVenta(Venta venta) async {
    await Navigator.pushNamed(context, '/venta-detalle', arguments: venta.id);
    // Ahí también se registran entregas
    if (mounted) await _cargar();
  }

  Future<void> _registrar(Entrega entrega, Venta venta) async {
    final registrada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ConfirmarEntregaVentaScreen(entregaId: entrega.id, venta: venta),
      ),
    );
    if (registrada != true || !mounted) return;
    // Ya se movió: la más cercana es otra
    if (_cerca == Cerca.mi) _ordenar(Cerca.mi);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final entrega = _entrega;
    if (entrega == null && _error == null) {
      return const SplashCarga(mensaje: 'Cargando la entrega…');
    }
    final paso = entrega == null ? null : _pasoDe(entrega);

    final pantalla = Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Entrega #${widget.entregaId}',
        actions: [
          IconButton(
            onPressed: _cargando ? null : _cargar,
            tooltip: 'Recargar',
            color: Colors.white,
            disabledColor: Colors.white54,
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
      body: entrega != null
          ? _buildDetalle(entrega)
          : CatalogoMensaje(
              icono: Icons.cloud_off_outlined,
              titulo: 'No se pudo cargar la entrega',
              detalle: _error,
              accion: 'Reintentar',
              onAccion: _cargar,
            ),
      bottomNavigationBar: paso == null
          ? null
          : BarraAccion(texto: paso.boton, onTap: () => _dar(paso)),
    );

    return SplashEncima(mensaje: _haciendo, child: pantalla);
  }

  Widget _buildDetalle(Entrega entrega) {
    final cobros = entrega.enCamino || entrega.estado == 'ENTREGADO'
        ? _ventas?.cobros
        : null;
    // Al cargar se revisan los productos; después, las ventas
    final seccion =
        _elegida ??
        (const {'PREPARACION_CARGA', 'EN_CARGA'}.contains(entrega.estado)
            ? _Seccion.productos
            : _Seccion.ventas);

    return RefreshIndicator(
      onRefresh: _cargar,
      color: HomeEstilo.acento(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          EntregaRecorrido(entrega),
          const SizedBox(height: 16),
          Wrap(
            runSpacing: 8,
            children: [
              for (final (valor, nombre) in [
                (_Seccion.ventas, 'Ventas'),
                (_Seccion.productos, 'Productos'),
                if (cobros != null) (_Seccion.cobros, 'Cobros'),
                (_Seccion.datos, 'Datos'),
              ])
                FiltroChip(
                  nombre: nombre,
                  cantidad: valor == _Seccion.ventas
                      ? '${entrega.ventasVigentes.length}'
                      : null,
                  activo: valor == seccion,
                  onTap: () => setState(() => _elegida = valor),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ...switch (seccion) {
            _Seccion.ventas => _buildVentas(entrega),
            _Seccion.productos => [
              ProductosAgrupadsWidget(
                key: ValueKey(_carga),
                entregaId: entrega.id,
              ),
            ],
            _Seccion.cobros => [if (cobros != null) EntregaCobros(cobros)],
            _Seccion.datos => [EntregaResumen(entrega)],
          },
        ],
      ),
    );
  }

  List<Widget> _buildVentas(Entrega entrega) {
    final ventas = _ventas?.ventas;
    if (ventas == null) {
      return [
        _errorVentas == null
            ? Center(
                child: CircularProgressIndicator(
                  color: HomeEstilo.acento(context),
                ),
              )
            : CatalogoMensaje(
                icono: Icons.cloud_off_outlined,
                titulo: 'No se pudieron cargar las ventas',
                detalle: _errorVentas,
                accion: 'Reintentar',
                onAccion: _cargar,
              ),
      ];
    }
    if (ventas.isEmpty) {
      return const [PedidoTexto('Esta entrega no tiene ventas.')];
    }

    final atendidas = <Venta>[], faltan = <Venta>[], anuladas = <Venta>[];
    for (final venta in ventas) {
      (venta.anulada || venta.estadoLogisticoCodigo == 'ANULADA'
              ? anuladas
              : venta.atendida
              ? atendidas
              : faltan)
          .add(venta);
    }

    final conMapa = faltan.where((venta) => venta.tieneMapa);
    final sePuedeOrdenar = conMapa.length > 1;
    final cerca = sePuedeOrdenar ? _cerca : null;
    final paradas = {
      if (cerca != null)
        for (final parada in paradasPorCercania(conMapa, _desde!))
          parada.venta.id: parada,
    };
    // Sin ubicación no se sabe a cuánto están: van al final
    final porEntregar = cerca == null
        ? faltan
        : [
            for (final parada in paradas.values) parada.venta,
            ...faltan.where((venta) => !venta.tieneMapa),
          ];

    return [
      if (sePuedeOrdenar)
        CercaFiltro(
          elegida: cerca,
          onElegir: _ubicando ? null : _alternarOrden,
        ),
      if (_ubicando) ...[
        const SizedBox(height: 8),
        const LinearProgressIndicator(semanticsLabel: 'Buscando la ubicación'),
      ],
      for (final (titulo, grupo) in [
        (entrega.enCamino ? 'Por entregar' : 'Sin entregar', porEntregar),
        ('Atendidas', atendidas),
        ('Anuladas', anuladas),
      ])
        if (grupo.isNotEmpty) ...[
          ResumenTitulo('$titulo (${grupo.length})', arriba: 16),
          for (final venta in grupo)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: EntregaVentaCard(
                venta,
                entregaId: entrega.id,
                cercania: switch (paradas[venta.id]) {
                  (:final numero, venta: _, :final metros?) => (
                    numero: numero,
                    distancia:
                        'A ${Recorrido.distanciaTexto(metros)} ${cerca!.de}',
                  ),
                  _ => null,
                },
                onTap: () => _abrirVenta(venta),
                onEntregar:
                    !entrega.soloLectura &&
                        venta.estadoLogisticoCodigo == 'EN_TRANSITO' &&
                        !venta.anulada
                    ? () => _registrar(entrega, venta)
                    : null,
              ),
            ),
        ],
    ];
  }
}
