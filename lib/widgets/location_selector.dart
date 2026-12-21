import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:permission_handler/permission_handler.dart';
import '../screens/cliente/widgets/home/home_estilo.dart';
import '../screens/pedidos/widgets/entrega_piezas.dart';
import '../screens/pedidos/widgets/pedido_piezas.dart';
import '../screens/products/widgets/rangos_precio.dart';
import '../services/location_service.dart';
import 'map_location_selector.dart';
import 'mapa_estatico.dart';

class LocationSelector extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final Function(double?, double?, String?) onLocationSelected;
  final bool autoGetLocation;

  const LocationSelector({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    required this.onLocationSelected,
    this.autoGetLocation = true,
  });

  @override
  State<LocationSelector> createState() => _LocationSelectorState();
}

class _LocationSelectorState extends State<LocationSelector> {
  double? _latitude;
  double? _longitude;
  String? _address;
  bool _isLoading = false;
  String? _errorMessage;
  final _locationService = LocationService();

  /// Sube cada vez que se marca el punto a mano: así una búsqueda de GPS que
  /// termina después no pisa lo que se eligió en el mapa.
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _latitude = widget.initialLatitude;
    _longitude = widget.initialLongitude;

    // ✅ MEJORADO: Tiene prioridad las coordenadas iniciales (cuando edita)
    if (_latitude != null && _longitude != null) {
      // Ya tiene ubicación registrada, obtener dirección
      _getAddressFromCoordinates(_latitude!, _longitude!);
    } else if (widget.autoGetLocation) {
      // Solo obtener ubicación actual si NO tiene coordenadas iniciales (crear)
      _getCurrentLocation();
    }
  }

  @override
  void didUpdateWidget(LocationSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // ✅ Actualizar coordenadas si cambian desde el parent widget
    if (oldWidget.initialLatitude != widget.initialLatitude ||
        oldWidget.initialLongitude != widget.initialLongitude) {
      debugPrint('🔄 LocationSelector: actualizando coordenadas iniciales');
      _latitude = widget.initialLatitude;
      _longitude = widget.initialLongitude;

      if (_latitude != null && _longitude != null) {
        _getAddressFromCoordinates(_latitude!, _longitude!);
      }
    }
  }

  /// Buscar la ubicación tarda: puede terminar con la pantalla ya cerrada.
  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  Future<bool> _checkLocationServiceEnabled() async {
    final isEnabled = await _locationService.isLocationServiceEnabled();
    if (!isEnabled) {
      setState(() {
        _errorMessage =
            'El servicio de ubicación está deshabilitado. Por favor habilítalo en configuración.';
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('El servicio de ubicación está deshabilitado'),
            action: SnackBarAction(
              label: 'Ir a Configuración',
              onPressed: () => Geolocator.openLocationSettings(),
            ),
          ),
        );
      }
    }
    return isEnabled;
  }

  Future<bool> _requestLocationPermission() async {
    try {
      final hasPermission = await _locationService.requestLocationPermission();

      if (!hasPermission) {
        final status = await Permission.location.status;
        if (status.isDenied) {
          setState(() {
            _errorMessage =
                'Permiso de ubicación denegado. Por favor concédelo en configuración.';
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Se necesita permiso de ubicación para obtener la posición actual',
                ),
                action: SnackBarAction(
                  label: 'Configurar',
                  onPressed: openAppSettings,
                ),
              ),
            );
          }
        } else if (status.isPermanentlyDenied) {
          setState(() {
            _errorMessage =
                'Permiso de ubicación denegado permanentemente. Abre configuración de la app.';
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text(
                  'Permiso denegado permanentemente. Abre configuración de la app.',
                ),
                action: SnackBarAction(
                  label: 'Ir a Configuración',
                  onPressed: openAppSettings,
                ),
              ),
            );
          }
        }
      }

      return hasPermission;
    } catch (e) {
      setState(() {
        _errorMessage = 'Error al solicitar permisos: $e';
      });
      return false;
    }
  }

  Future<void> _getCurrentLocation() async {
    final version = ++_version;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Verificar que el servicio de ubicación esté habilitado
      final serviceEnabled = await _checkLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLoading = false);
        return;
      }

      // Solicitar permisos y validar que se hayan otorgado
      final hasPermission = await _requestLocationPermission();
      if (!hasPermission) {
        setState(() => _isLoading = false);
        return;
      }

      // Intentar obtener ubicación con reintentos
      final position = await _locationService.getCurrentLocationWithRetry(
        maxRetries: 2,
        retryDelay: const Duration(seconds: 1),
      );
      // Mientras tanto se eligió en el mapa: eso manda
      if (version != _version) return;

      if (position == null) {
        setState(() {
          _errorMessage =
              'No se pudo obtener la ubicación. Verifica los permisos y que el GPS esté habilitado.';
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('No se pudo obtener la ubicación'),
              backgroundColor: Colors.orange.shade700,
            ),
          );
        }
        setState(() => _isLoading = false);
        return;
      }

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });

      await _getAddressFromCoordinates(_latitude!, _longitude!);
      if (!mounted || version != _version) return;
      widget.onLocationSelected(_latitude, _longitude, _address);
    } catch (e) {
      setState(() {
        _errorMessage =
            'No se pudo obtener tu ubicación. Puedes elegirla en el mapa.';
      });
      debugPrint('❌ Error en _getCurrentLocation: $e');
    } finally {
      if (version == _version) setState(() => _isLoading = false);
    }
  }

  Future<void> _getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final address = [
          if (place.street != null && place.street!.isNotEmpty) place.street,
          if (place.locality != null && place.locality!.isNotEmpty)
            place.locality,
          if (place.administrativeArea != null &&
              place.administrativeArea!.isNotEmpty)
            place.administrativeArea,
          if (place.country != null && place.country!.isNotEmpty) place.country,
        ].join(', ');

        setState(() {
          _address = address;
        });
      }
    } catch (e) {
      setState(() {
        _address = 'Dirección no disponible';
      });
    }
  }

  void _openMapSelector() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MapLocationSelector(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
          onLocationSelected: (lat, lng, address) {
            _version++;
            setState(() {
              _isLoading = false;
              _errorMessage = null;
              _latitude = lat;
              _longitude = lng;
              _address = address;
            });
            widget.onLocationSelected(_latitude, _longitude, _address);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final marcada = _latitude != null && _longitude != null;
    final acento = HomeEstilo.acento(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (_isLoading)
                SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: acento,
                  ),
                )
              else
                Icon(
                  marcada ? Icons.check_circle : Icons.location_off_outlined,
                  color: marcada
                      ? RangoEnCarrito.verde(context)
                      : HomeEstilo.textoSuave(context),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _isLoading
                      ? 'Buscando tu ubicación...'
                      : marcada
                      ? 'Ubicación marcada en el mapa'
                      : 'Falta marcar la ubicación',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (_address != null && _address != 'Dirección no disponible') ...[
            const SizedBox(height: 6),
            Text(
              _address!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: HomeEstilo.textoSuave(context),
              ),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _errorMessage!,
              style: TextStyle(fontSize: 13, color: PedidoAviso.rojo(context)),
            ),
          ],
          // Con punto: la imagen fija lo muestra y, al tocarla, se corrige
          if (marcada && !_isLoading) ...[
            const SizedBox(height: 12),
            MapaEstatico(
              latitud: _latitude!,
              longitud: _longitude!,
              alto: 140,
              accion: 'Cambiar en el mapa',
              onTap: _openMapSelector,
            ),
          ],
          const SizedBox(height: 12),
          BotonSuave(
            Icons.my_location,
            'Usar mi ubicación actual',
            onTap: _isLoading ? null : _getCurrentLocation,
          ),
          if (!marcada || _isLoading) ...[
            const SizedBox(height: 8),
            BotonSuave(
              Icons.map_outlined,
              'Elegir en el mapa',
              onTap: _openMapSelector,
            ),
          ],
        ],
      ),
    );
  }
}
