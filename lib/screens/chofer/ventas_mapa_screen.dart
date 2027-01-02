import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart'
    show GoogleMapsFlutterAndroid;
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../models/recorrido.dart';
import '../../providers/providers.dart';
import '../../widgets/aviso_conexion_mapa.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart' show BotonSuave;
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../reportes/widgets/reporte_ventas_piezas.dart' show montoTexto;
import 'widgets/cercania.dart';
import 'widgets/prestamo_piezas.dart' show PrestamoFoto, avisarPrestamo;

/// Dónde quedan las ventas de una entrega y cómo llegar desde el almacén.
class VentasMapaScreen extends StatefulWidget {
  final int entregaId;

  /// Todas con ubicación.
  final List<Venta> ventas;

  const VentasMapaScreen({
    super.key,
    required this.entregaId,
    required this.ventas,
  });

  /// Adelanta lo que Google Maps hace la primera vez, que es lo que más demora
  /// en abrir el mapa.
  static Future<void> preparar() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await GoogleMapsFlutterAndroid().warmup();
    } catch (e) {
      debugPrint('No se pudo preparar el mapa: $e');
    }
  }

  /// Dónde abrir el mapa para que entren todos los puntos. Se calcula antes de
  /// crearlo: así no carga primero otro lugar.
  static CameraPosition camaraPara(List<LatLng> puntos, Size pantalla) {
    final (min, max) = _esquinas(puntos);
    // Altura en el mapa plano de Google, de 0 a 1
    double y(double lat) {
      final seno = math.sin(lat * math.pi / 180);
      return 0.5 - math.log((1 + seno) / (1 - seno)) / (4 * math.pi);
    }

    double zoom(double parte, double pixeles) =>
        parte <= 0 ? 16 : math.log(pixeles / 256 / parte) / math.ln2;
    // Con margen para que los puntos no queden en el borde
    final ajustado = math.min(
      zoom((max.longitude - min.longitude) / 360, pantalla.width * 0.75),
      zoom(y(min.latitude) - y(max.latitude), pantalla.height * 0.5),
    );
    return CameraPosition(
      target: LatLng(
        (min.latitude + max.latitude) / 2,
        (min.longitude + max.longitude) / 2,
      ),
      zoom: ajustado.clamp(3, 16).toDouble(),
    );
  }

  static (LatLng, LatLng) _esquinas(List<LatLng> puntos) {
    final latitudes = puntos.map((p) => p.latitude);
    final longitudes = puntos.map((p) => p.longitude);
    return (
      LatLng(latitudes.reduce(math.min), longitudes.reduce(math.min)),
      LatLng(latitudes.reduce(math.max), longitudes.reduce(math.max)),
    );
  }

  @override
  State<VentasMapaScreen> createState() => _VentasMapaScreenState();
}

class _VentasMapaScreenState extends State<VentasMapaScreen> {
  GoogleMapController? _mapa;
  Set<Marker> _marcas = const {};
  bool _satelite = false;
  bool _miUbicacion = false;

  /// La que se tocó.
  Venta? _venta;
  Recorrido? _recorrido;

  /// A cuál es el recorrido; null = a todas las que faltan.
  Venta? _recorridoA;
  bool _calculando = false;

  /// null = sin ordenar por cercanía.
  Cerca? _cerca;

  /// Las numeradas en el mapa, por cercanía o por el recorrido completo.
  List<Parada> _paradas = const [];
  LatLng? _almacen;

  /// Para descartar un dibujo viejo si ya cambió el orden.
  int _dibujo = 0;

  List<LatLng> get _puntos => [for (final v in widget.ventas) _lugar(v)];
  int get _faltan => widget.ventas.where((v) => !v.atendida).length;

  static LatLng _lugar(Venta venta) => LatLng(
    venta.direccionCliente!.latitud!,
    venta.direccionCliente!.longitud!,
  );

  @override
  void initState() {
    super.initState();
    if (widget.ventas.length == 1) _venta = widget.ventas.single;
    _permisoUbicacion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dibujarMarcas();
  }

  @override
  void dispose() {
    _mapa?.dispose();
    super.dispose();
  }

  Future<void> _permisoUbicacion() async {
    try {
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      final puede = const {
        LocationPermission.whileInUse,
        LocationPermission.always,
      }.contains(permiso);
      if (mounted && puede) setState(() => _miUbicacion = true);
    } catch (e) {
      debugPrint('Sin permiso de ubicación: $e');
    }
  }

  Future<void> _dibujarMarcas() async {
    final escala = MediaQuery.devicePixelRatioOf(context);
    final recorrido = _recorrido;
    final dibujo = ++_dibujo;
    final orden = {for (final p in _paradas) p.venta.id: p.numero};
    final almacen =
        recorrido?.salida ?? (_cerca == Cerca.almacen ? _almacen : null);
    final marcas = await Future.wait([
      for (final venta in widget.ventas)
        _marca(
          'venta_${venta.id}',
          _lugar(venta),
          EstadoEtiqueta.colorDe(venta.estadoLogisticoColor),
          texto: orden[venta.id]?.toString(),
          icono: venta.atendida ? Icons.check : Icons.person,
          escala: escala,
          onTap: () => setState(() => _venta = venta),
        ),
      if (almacen != null)
        _marca(
          'almacen',
          almacen,
          const Color(0xFF059669),
          icono: Icons.warehouse,
          escala: escala,
        ),
    ]);
    if (mounted && dibujo == _dibujo) {
      setState(() => _marcas = {...marcas});
    }
  }

  /// Un círculo de color con el número de parada o un icono.
  static Future<Marker> _marca(
    String id,
    LatLng lugar,
    Color color, {
    String? texto,
    required IconData icono,
    required double escala,
    VoidCallback? onTap,
  }) async {
    const lado = 38.0;
    const centro = Offset(lado / 2, lado / 2);
    final grabador = ui.PictureRecorder();
    final lienzo = Canvas(grabador)..scale(escala);
    lienzo
      ..drawCircle(centro, lado / 2, Paint()..color = Colors.white)
      ..drawCircle(centro, lado / 2 - 2.5, Paint()..color = color);
    final letra = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: texto ?? String.fromCharCode(icono.codePoint),
        style: TextStyle(
          fontFamily: texto == null ? icono.fontFamily : null,
          fontSize: texto == null ? 20 : 17,
          fontWeight: FontWeight.w700,
          color: color.computeLuminance() > 0.45 ? Colors.black : Colors.white,
        ),
      ),
    )..layout();
    letra.paint(lienzo, centro - letra.size.center(Offset.zero));
    final dibujo = grabador.endRecording();
    final pixeles = (lado * escala).ceil();
    final imagen = await dibujo.toImage(pixeles, pixeles);
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    letra.dispose();
    dibujo.dispose();
    imagen.dispose();
    return Marker(
      markerId: MarkerId(id),
      position: lugar,
      anchor: const Offset(0.5, 0.5),
      icon: BitmapDescriptor.bytes(
        datos!.buffer.asUint8List(),
        imagePixelRatio: escala,
      ),
      consumeTapEvents: true,
      onTap: onTap,
    );
  }

  void _encuadrar(List<LatLng> puntos) {
    if (puntos.length == 1) {
      _mapa?.animateCamera(CameraUpdate.newLatLngZoom(puntos.single, 16));
      return;
    }
    final (min, max) = VentasMapaScreen._esquinas(puntos);
    _mapa?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: min, northeast: max),
        50,
      ),
    );
  }

  /// A una venta o, sin ella, a todas las que faltan.
  Future<void> _verRecorrido([Venta? venta]) async {
    setState(() => _calculando = true);
    final respuesta = await context.read<EntregaProvider>().obtenerRecorrido(
      widget.entregaId,
      ventaId: venta?.id,
    );
    if (!mounted) return;
    final recorrido = respuesta.data;
    setState(() {
      _calculando = false;
      if (recorrido == null) return;
      _recorrido = recorrido;
      _recorridoA = venta;
      if (venta == null) {
        // Los números pasan a ser los del recorrido
        _cerca = null;
        _paradas = [
          for (final (i, ids) in recorrido.paradas.indexed)
            for (final v in widget.ventas)
              if (ids.contains(v.id)) (numero: i + 1, venta: v, metros: null),
        ];
      } else if (_cerca == null) {
        _paradas = const [];
      }
    });
    if (recorrido == null) {
      avisarPrestamo(context, respuesta.message, error: true);
      return;
    }
    _dibujarMarcas();
    _encuadrar([recorrido.salida, ...recorrido.camino]);
  }

  void _ocultarRecorrido() {
    setState(() {
      _recorrido = _recorridoA = null;
      if (_cerca == null) _paradas = const [];
    });
    _dibujarMarcas();
    _encuadrar(_puntos);
  }

  /// Numera las que faltan (o todas, si ya no falta ninguna) según qué tan
  /// cerca quedan.
  Future<void> _ordenar(Cerca cerca) async {
    if (_cerca == cerca) {
      setState(() {
        _cerca = null;
        _paradas = const [];
      });
      _dibujarMarcas();
      return;
    }
    setState(() => _calculando = true);
    final conocido = cerca == Cerca.almacen
        ? _almacen ?? _recorrido?.salida
        : null;
    final origen = conocido ?? await cerca.ubicar(context);
    if (!mounted) return;
    if (origen == null) {
      setState(() => _calculando = false);
      return;
    }
    if (cerca == Cerca.almacen) _almacen = origen;
    final paradas = paradasPorCercania(
      widget.ventas.where((venta) => _faltan == 0 || !venta.atendida),
      origen,
    );
    setState(() {
      _calculando = false;
      _cerca = cerca;
      _paradas = paradas;
      // El recorrido completo tiene otros números
      if (_recorridoA == null) _recorrido = null;
    });
    _dibujarMarcas();
    _encuadrar([origen, ..._puntos]);
  }

  void _elegir(Venta venta) {
    setState(() => _venta = venta);
    _mapa?.animateCamera(CameraUpdate.newLatLngZoom(_lugar(venta), 16));
  }

  @override
  Widget build(BuildContext context) {
    final recorrido = _recorrido;
    return Scaffold(
      appBar: CustomGradientAppBar(
        title: widget.ventas.length == 1
            ? 'Venta en el mapa'
            : '${widget.ventas.length} ventas en el mapa',
        actions: [
          IconButton(
            onPressed: () => setState(() => _satelite = !_satelite),
            tooltip: _satelite ? 'Ver mapa' : 'Ver satélite',
            color: Colors.white,
            icon: Icon(_satelite ? Icons.map_outlined : Icons.satellite_alt),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  onMapCreated: (mapa) => _mapa = mapa,
                  initialCameraPosition: VentasMapaScreen.camaraPara(
                    _puntos,
                    MediaQuery.sizeOf(context),
                  ),
                  markers: _marcas,
                  polylines: {
                    if (recorrido != null)
                      Polyline(
                        polylineId: const PolylineId('recorrido'),
                        points: recorrido.camino,
                        color: const Color(0xD92563EB),
                        width: 5,
                      ),
                  },
                  // Los botones del mapa, debajo de los de ordenar
                  padding: EdgeInsets.only(
                    top: widget.ventas.length > 1 ? 56 : 0,
                  ),
                  mapType: _satelite ? MapType.hybrid : MapType.normal,
                  myLocationEnabled: _miUbicacion,
                  myLocationButtonEnabled: _miUbicacion,
                  mapToolbarEnabled: false,
                  buildingsEnabled: false,
                  indoorViewEnabled: false,
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  top: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.ventas.length > 1) _buildOrdenar(),
                      const AvisoConexionMapa(soloMirar: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _buildPanel(context),
        ],
      ),
    );
  }

  Widget _buildOrdenar() => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: CercaFiltro(
      elegida: _cerca,
      onElegir: _calculando ? null : _ordenar,
    ),
  );

  /// Las numeradas, en orden; al tocar una se muestra en el mapa.
  Widget _buildParadas(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final parada in _paradas)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: parada.venta == _venta
                  ? HomeEstilo.acento(context).withValues(alpha: 0.12)
                  : HomeEstilo.fondoSuave(context),
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _elegir(parada.venta),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 200),
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${parada.numero}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: HomeEstilo.acento(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _foto(parada.venta, 32),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _nombre(parada.venta),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              parada.metros == null
                                  ? '#${parada.venta.id}'
                                  : 'a ${Recorrido.distanciaTexto(parada.metros!)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: HomeEstilo.textoSuave(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  static String _nombre(Venta venta) =>
      venta.cliente?.nombre ?? 'Cliente sin nombre';

  static Widget _foto(Venta venta, double lado) => PrestamoFoto(
    nombre: _nombre(venta),
    foto: venta.cliente?.fotoPerfil,
    lado: lado,
  );

  Widget _buildPanel(BuildContext context) {
    final venta = _venta;
    final recorrido = _recorrido;
    return Material(
      color: Theme.of(context).cardColor,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (recorrido != null) ...[
                _buildResumen(context, recorrido),
                const SizedBox(height: 10),
              ],
              if (_paradas.isNotEmpty) ...[
                _buildParadas(context),
                if (_cerca != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Distancia en línea recta',
                      style: TextStyle(
                        fontSize: 12,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              if (venta != null) ...[
                _buildVenta(context, venta),
                const SizedBox(height: 10),
              ],
              if (_calculando)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  ),
                )
              else ...[
                if (venta != null &&
                    (recorrido == null || _recorridoA != venta)) ...[
                  BotonSuave(
                    Icons.route,
                    'Cómo llegar desde el almacén',
                    onTap: () => _verRecorrido(venta),
                  ),
                  const SizedBox(height: 8),
                ],
                if (widget.ventas.length > 1 &&
                    _faltan > 0 &&
                    (recorrido == null || _recorridoA != null))
                  BotonSuave(
                    Icons.alt_route,
                    _faltan == widget.ventas.length
                        ? 'Ver recorrido completo'
                        : 'Ver recorrido de las que faltan ($_faltan)',
                    onTap: _verRecorrido,
                  ),
                if (venta == null && widget.ventas.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Toca un punto para ver la venta y cómo llegar',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: HomeEstilo.textoSuave(context),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResumen(BuildContext context, Recorrido recorrido) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${recorrido.distancia} · ${recorrido.tiempo}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: HomeEstilo.acento(context),
              ),
            ),
            Text(
              recorrido.idaVuelta
                  ? 'Ida y vuelta al almacén, sin contar paradas. '
                        'Los números son el orden sugerido.'
                  : 'Desde el almacén, solo ida',
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ],
        ),
      ),
      IconButton(
        onPressed: _ocultarRecorrido,
        tooltip: 'Ocultar recorrido',
        icon: const Icon(Icons.close),
      ),
    ],
  );

  Widget _buildVenta(BuildContext context, Venta venta) => InkWell(
    onTap: () =>
        Navigator.pushNamed(context, '/venta-detalle', arguments: venta.id),
    child: Row(
      children: [
        _foto(venta, 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _nombre(venta),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '#${venta.id} · ${montoTexto(venta.total)}',
                style: TextStyle(
                  fontSize: 13,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
              const SizedBox(height: 4),
              EstadoEtiqueta(venta.estadoLogistico, venta.estadoLogisticoColor),
            ],
          ),
        ),
        Icon(Icons.chevron_right, color: HomeEstilo.textoSuave(context)),
      ],
    ),
  );
}
