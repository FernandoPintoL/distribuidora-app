import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../utils/mapa_externo.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';

class ClientLocationMapScreen extends StatefulWidget {
  final String clienteName;
  final double latitude;
  final double longitude;
  final String? address;

  const ClientLocationMapScreen({
    super.key,
    required this.clienteName,
    required this.latitude,
    required this.longitude,
    this.address,
  });

  @override
  State<ClientLocationMapScreen> createState() =>
      _ClientLocationMapScreenState();
}

class _ClientLocationMapScreenState extends State<ClientLocationMapScreen> {
  final Set<Marker> _markers = {};
  MapType _mapType = MapType.normal;

  @override
  void initState() {
    super.initState();
    _initializeMarker();
  }

  void _initializeMarker() {
    _markers.add(
      Marker(
        markerId: const MarkerId('client_location'),
        position: LatLng(widget.latitude, widget.longitude),
        infoWindow: InfoWindow(
          title: widget.clienteName,
          snippet: widget.address ?? 'Ubicación del cliente',
        ),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final satelite = _mapType == MapType.satellite;
    final direccion = widget.address ?? '';
    final suave = TextStyle(
      fontSize: 14,
      color: HomeEstilo.textoSuave(context),
    );

    return Scaffold(
      appBar: CustomGradientAppBar(
        title: 'Ubicación',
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
                target: LatLng(widget.latitude, widget.longitude),
                zoom: 15,
              ),
              markers: _markers,
              mapType: _mapType,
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
                    Text(
                      widget.clienteName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (direccion.isNotEmpty) Text(direccion, style: suave),
                    Text(
                      '${widget.latitude.toStringAsFixed(6)}, '
                      '${widget.longitude.toStringAsFixed(6)}',
                      style: suave,
                    ),
                    const SizedBox(height: 12),
                    BotonSuave(
                      Icons.directions_outlined,
                      'Abrir en Google Maps',
                      onTap: () => abrirEnMapa(
                        context,
                        widget.latitude,
                        widget.longitude,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
