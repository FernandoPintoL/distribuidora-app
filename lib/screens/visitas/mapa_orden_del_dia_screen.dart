import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/orden_del_dia.dart';
import '../../widgets/widgets.dart';
import '../chofer/widgets/prestamo_piezas.dart';
import '../cliente/widgets/home/home_estilo.dart';
import 'widgets/orden_piezas.dart';

class MapaOrdenDelDiaScreen extends StatefulWidget {
  final List<ClienteOrdenDelDia> clientes;

  const MapaOrdenDelDiaScreen({super.key, required this.clientes});

  @override
  State<MapaOrdenDelDiaScreen> createState() => _MapaOrdenDelDiaScreenState();
}

class _MapaOrdenDelDiaScreenState extends State<MapaOrdenDelDiaScreen> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  MapType _mapType = MapType.normal;
  ClienteOrdenDelDia? _clienteSeleccionado;

  @override
  void initState() {
    super.initState();
    _buildMarkers();
  }

  void _buildMarkers() {
    final markers = <Marker>{};
    for (final cliente in widget.clientes) {
      if (!cliente.tieneMapa) continue;

      final hue = cliente.visitado
          ? BitmapDescriptor.hueGreen
          : BitmapDescriptor.hueYellow;

      markers.add(
        Marker(
          markerId: MarkerId('cliente_${cliente.clienteId}'),
          position: LatLng(
            cliente.direccion.latitud!,
            cliente.direccion.longitud!,
          ),
          infoWindow: InfoWindow(
            title: cliente.nombre,
            snippet: cliente.direccion.direccion ?? 'Sin dirección',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(hue),
          onTap: () {
            setState(() => _clienteSeleccionado = cliente);
          },
        ),
      );
    }
    _markers = markers;
  }

  void _fitMarkersInView() {
    if (_markers.isEmpty || _mapController == null) return;

    final positions = _markers.map((m) => m.position).toList();

    if (positions.length == 1) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(positions[0], 15),
      );
      return;
    }

    double minLat = positions[0].latitude;
    double maxLat = positions[0].latitude;
    double minLng = positions[0].longitude;
    double maxLng = positions[0].longitude;

    for (final pos in positions) {
      minLat = pos.latitude < minLat ? pos.latitude : minLat;
      maxLat = pos.latitude > maxLat ? pos.latitude : maxLat;
      minLng = pos.longitude < minLng ? pos.longitude : minLng;
      maxLng = pos.longitude > maxLng ? pos.longitude : maxLng;
    }

    final bounds = LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );

    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
  }

  @override
  Widget build(BuildContext context) {
    final conMapa = widget.clientes.where((c) => c.tieneMapa);
    final visitados = conMapa.where((c) => c.visitado).length;
    final sinMapa = widget.clientes.length - conMapa.length;
    final satelite = _mapType == MapType.satellite;
    final elegido = _clienteSeleccionado;

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Mapa de visitas',
        actions: [
          IconButton(
            icon: Icon(satelite ? Icons.map_outlined : Icons.satellite_alt),
            tooltip: satelite ? 'Ver mapa normal' : 'Ver satelital',
            onPressed: () => setState(
              () => _mapType = satelite ? MapType.normal : MapType.satellite,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _markers.firstOrNull?.position ?? const LatLng(0, 0),
                zoom: 13,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (mounted) _fitMarkersInView();
                });
              },
              markers: _markers,
              mapType: _mapType,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
            ),
          ),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(top: BorderSide(color: HomeEstilo.borde(context))),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        _leyenda(
                          const Color(0xFF16A34A),
                          'Visitados',
                          visitados,
                        ),
                        _leyenda(
                          const Color(0xFFFACC15),
                          'Pendientes',
                          conMapa.length - visitados,
                        ),
                        if (sinMapa > 0)
                          _leyenda(Colors.grey, 'Sin ubicación', sinMapa),
                      ],
                    ),
                    if (elegido != null) ...[
                      const SizedBox(height: 12),
                      _buildElegido(elegido),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leyenda(Color color, String nombre, int cantidad) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(radius: 5, backgroundColor: color),
      const SizedBox(width: 6),
      Text(
        '$nombre: $cantidad',
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ],
  );

  Widget _buildElegido(ClienteOrdenDelDia cliente) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PrestamoFoto(nombre: cliente.nombre, foto: cliente.fotoPerfil),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cliente.nombre,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [VisitaEtiqueta(cliente), Text(cliente.horario)],
            ),
            if (cliente.lugar.isNotEmpty)
              PrestamoDato(
                Icons.location_on_outlined,
                cliente.lugar,
                lineas: 3,
              ),
            if (cliente.visitado && cliente.detalleVisita.isNotEmpty)
              PrestamoDato(
                Icons.event_available_outlined,
                'Visita ${cliente.detalleVisita}',
              ),
          ],
        ),
      ),
      IconButton(
        onPressed: () => setState(() => _clienteSeleccionado = null),
        tooltip: 'Cerrar',
        icon: const Icon(Icons.close),
      ),
    ],
  );
}
