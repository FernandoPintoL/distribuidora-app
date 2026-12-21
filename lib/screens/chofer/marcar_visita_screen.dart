import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../services/image_compression_service.dart';
import '../../widgets/widgets.dart';
import '../clients/widgets/visitas_tab_widget.dart' show iconoVisita;
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import 'widgets/prestamo_piezas.dart';

/// Registra la visita a un cliente. Devuelve true si se guardó.
class MarcarVisitaScreen extends StatefulWidget {
  final Client cliente;

  const MarcarVisitaScreen({super.key, required this.cliente});

  @override
  State<MarcarVisitaScreen> createState() => _MarcarVisitaScreenState();
}

/// Por qué no hay ubicación y qué ajuste lo arregla (si hay uno).
typedef _FalloGps = ({
  String texto,
  String? accion,
  Future<bool> Function()? abrir,
});

class _MarcarVisitaScreenState extends State<MarcarVisitaScreen> {
  final _observaciones = TextEditingController();
  final _scroll = ScrollController();
  TipoVisitaPreventista _tipo = TipoVisitaPreventista.TOMA_PEDIDO;
  EstadoVisitaPreventista _estado = EstadoVisitaPreventista.EXITOSA;
  MotivoNoAtencionVisita? _motivo;

  Position? _ubicacion;
  _FalloGps? _falloGps;

  /// La búsqueda en curso, para esperarla al registrar.
  Future<void>? _buscando;

  File? _foto;
  String? _avisoHorario;
  bool _guardando = false;

  bool get _noAtendido => _estado == EstadoVisitaPreventista.NO_ATENDIDO;

  @override
  void initState() {
    super.initState();
    _buscando = _ubicar();
    _revisarHorario();
  }

  @override
  void dispose() {
    _observaciones.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ubicar() async {
    Position? ubicacion;
    _FalloGps? fallo;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        fallo = (
          texto: 'El GPS del teléfono está apagado.',
          accion: 'Ajustes',
          abrir: Geolocator.openLocationSettings,
        );
      } else {
        var permiso = await Geolocator.checkPermission();
        if (permiso == LocationPermission.denied) {
          permiso = await Geolocator.requestPermission();
        }
        if (permiso == LocationPermission.denied ||
            permiso == LocationPermission.deniedForever) {
          fallo = (
            texto: 'La app no tiene permiso para usar la ubicación.',
            accion: 'Ajustes',
            abrir: Geolocator.openAppSettings,
          );
        } else {
          ubicacion = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              timeLimit: Duration(seconds: 25),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error al obtener la ubicación: $e');
      fallo = (
        texto: 'No se pudo obtener la ubicación. Acércate a un lugar abierto.',
        accion: null,
        abrir: null,
      );
    }
    if (!mounted) return;
    setState(() {
      _ubicacion = ubicacion;
      _falloGps = fallo;
      _buscando = null;
    });
  }

  Future<void> _reintentarUbicacion() {
    final busqueda = _ubicar();
    setState(() {
      _falloGps = null;
      _buscando = busqueda;
    });
    return busqueda;
  }

  Future<void> _revisarHorario() async {
    final resultado = await context
        .read<VisitaProvider>()
        .validarHorarioCliente(widget.cliente.id);
    if (!mounted || resultado?['dentro_ventana'] != false) return;
    setState(
      () => _avisoHorario =
          resultado?['advertencia'] ?? 'Visita fuera de horario programado',
    );
  }

  Future<void> _tomarFoto() async {
    try {
      final imagen = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (imagen == null) return;
      final foto = await ImageCompressionService.comprimirYValidarImagen(
        File(imagen.path),
      );
      if (mounted) setState(() => _foto = foto);
    } catch (e) {
      debugPrint('Error al tomar la foto: $e');
      if (mounted) {
        avisarPrestamo(context, 'No se pudo tomar la foto', error: true);
      }
    }
  }

  Future<void> _registrar() async {
    FocusScope.of(context).unfocus();
    if (_noAtendido && _motivo == null) {
      avisarPrestamo(context, 'Elige por qué no te atendió', error: true);
      return;
    }

    final visitas = context.read<VisitaProvider>();
    setState(() => _guardando = true);
    if (_ubicacion == null) await (_buscando ?? _reintentarUbicacion());
    if (!mounted) return;
    final ubicacion = _ubicacion;
    if (ubicacion == null) {
      setState(() => _guardando = false);
      // El motivo y cómo arreglarlo están arriba
      _scroll.jumpTo(0);
      avisarPrestamo(context, 'Falta la ubicación', error: true);
      return;
    }

    final observaciones = _observaciones.text.trim();
    final registrada = await visitas.registrarVisita(
      clienteId: widget.cliente.id,
      fechaHoraVisita: DateTime.now(),
      tipoVisita: _tipo,
      estadoVisita: _estado,
      motivoNoAtencion: _noAtendido ? _motivo : null,
      latitud: ubicacion.latitude,
      longitud: ubicacion.longitude,
      fotoLocal: _foto,
      observaciones: observaciones.isEmpty ? null : observaciones,
    );
    if (!mounted) return;

    if (registrada) {
      avisarPrestamo(context, 'Visita registrada');
      Navigator.pop(context, true);
      return;
    }
    setState(() => _guardando = false);
    final error = visitas.errorMessage ?? '';
    avisarPrestamo(
      context,
      error.isEmpty ? 'No se pudo registrar la visita' : error,
      error: true,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_guardando,
    child: Scaffold(
      appBar: const CustomGradientAppBar(title: 'Marcar visita'),
      body: AbsorbPointer(
        absorbing: _guardando,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Cliente(widget.cliente),
              if (_avisoHorario case final aviso?) ...[
                const SizedBox(height: 10),
                PedidoAviso(
                  icono: Icons.schedule,
                  texto: aviso,
                  color: PrestamoCuenta.naranja(context),
                ),
              ],
              ..._buildUbicacion(context),
              const ResumenTitulo('¿Te atendió?'),
              _buildOpciones([
                for (final (estado, icono, nombre) in const [
                  (
                    EstadoVisitaPreventista.EXITOSA,
                    Icons.check_circle_outline,
                    'Sí, me atendió',
                  ),
                  (
                    EstadoVisitaPreventista.NO_ATENDIDO,
                    Icons.cancel_outlined,
                    'No me atendió',
                  ),
                ])
                  ResumenOpcion(
                    icono: icono,
                    titulo: nombre,
                    elegido: _estado == estado,
                    onTap: () => setState(() => _estado = estado),
                  ),
              ]),
              if (_noAtendido) ...[
                const ResumenTitulo('¿Por qué?'),
                _buildOpciones([
                  for (final motivo in MotivoNoAtencionVisita.values)
                    ResumenOpcion(
                      titulo: motivo.label,
                      elegido: _motivo == motivo,
                      onTap: () => setState(() => _motivo = motivo),
                    ),
                ]),
              ],
              const ResumenTitulo('Tipo de visita'),
              _buildOpciones([
                for (final tipo in TipoVisitaPreventista.values)
                  ResumenOpcion(
                    icono: iconoVisita(tipo),
                    titulo: tipo.label,
                    elegido: _tipo == tipo,
                    onTap: () => setState(() => _tipo = tipo),
                  ),
              ]),
              const ResumenTitulo('Foto del local (opcional)'),
              _buildFoto(),
              const SizedBox(height: 24),
              TextField(
                controller: _observaciones,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraAccion(
        texto: 'Registrar visita',
        ocupado: _guardando,
        onTap: _registrar,
      ),
    ),
  );

  /// De a dos por fila.
  Widget _buildOpciones(List<Widget> opciones) => Column(
    children: [
      for (var i = 0; i < opciones.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: opciones[i]),
            const SizedBox(width: 10),
            Expanded(child: opciones[i + 1]),
          ],
        ),
      ],
    ],
  );

  /// Solo mientras se busca o si falló.
  List<Widget> _buildUbicacion(BuildContext context) {
    final fallo = _falloGps;
    if (fallo != null) {
      return [
        const SizedBox(height: 10),
        PedidoAviso(
          icono: Icons.location_off_outlined,
          titulo: 'Sin ubicación',
          texto: '${fallo.texto} Hace falta para registrar la visita.',
          color: PedidoAviso.rojo(context),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (fallo.accion case final accion?) ...[
              Expanded(
                child: BotonSuave(
                  Icons.settings_outlined,
                  accion,
                  onTap: fallo.abrir,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: BotonSuave(
                Icons.refresh,
                'Reintentar',
                onTap: _reintentarUbicacion,
              ),
            ),
          ],
        ),
      ];
    }
    if (_ubicacion != null) return const [];
    return const [
      SizedBox(height: 10),
      PedidoAviso(icono: Icons.my_location, texto: 'Buscando tu ubicación…'),
    ];
  }

  Widget _buildFoto() {
    final foto = _foto;
    if (foto == null) {
      return BotonSuave(
        Icons.photo_camera_outlined,
        'Tomar foto',
        onTap: _tomarFoto,
      );
    }
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(HomeEstilo.radio),
          child: Image.file(
            foto,
            height: 220,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: BotonSuave(
                Icons.photo_camera_outlined,
                'Cambiar',
                onTap: _tomarFoto,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BotonSuave(
                Icons.delete_outline,
                'Quitar',
                onTap: () => setState(() => _foto = null),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A quién se visita.
class _Cliente extends StatelessWidget {
  final Client cliente;

  const _Cliente(this.cliente);

  @override
  Widget build(BuildContext context) {
    final telefono = cliente.telefono?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: HomeEstilo.tarjeta(context),
      child: Row(
        children: [
          PrestamoFoto(
            nombre: cliente.nombre,
            foto: cliente.fotoPerfil,
            lado: 64,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cliente.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (cliente.codigoCliente case final codigo?)
                  Text(
                    codigo,
                    style: TextStyle(
                      fontSize: 13,
                      color: HomeEstilo.textoSuave(context),
                    ),
                  ),
                if (telefono.isNotEmpty) PrestamoTelefono(telefono),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
