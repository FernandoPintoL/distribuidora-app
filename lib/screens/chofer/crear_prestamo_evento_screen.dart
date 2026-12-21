import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/venta.dart';
import '../../providers/prestamos_provider.dart';
import '../../widgets/map_location_selector.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/rangos_precio.dart';
import 'widgets/prestamo_campos.dart';
import 'widgets/prestamo_formulario.dart';
import 'widgets/prestamo_piezas.dart';

/// Nuevo préstamo para un evento. Devuelve true si se creó.
class CrearPrestamoEventoScreen extends StatefulWidget {
  /// Si viene, el formulario abre con esta venta ya cargada.
  final Venta? venta;

  const CrearPrestamoEventoScreen({super.key, this.venta});

  @override
  State<CrearPrestamoEventoScreen> createState() =>
      _CrearPrestamoEventoScreenState();
}

class _CrearPrestamoEventoScreenState extends State<CrearPrestamoEventoScreen>
    with PrestamoFormulario {
  final _nombre = TextEditingController();
  final _encargado = TextEditingController();
  final _direccion = TextEditingController();
  final _telefonoUno = TextEditingController();
  final _telefonoDos = TextEditingController();
  final _ventas = <Venta>[];

  /// Dónde es, si se marcó en el mapa.
  (double, double)? _punto;

  @override
  void dispose() {
    _nombre.dispose();
    _encargado.dispose();
    _direccion.dispose();
    _telefonoUno.dispose();
    _telefonoDos.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final venta = widget.venta;
    if (venta != null) {
      // Tras el primer frame: agregar los prestables muestra un aviso
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _usarVenta(venta);
      });
    }
  }

  @override
  Future<void> alBuscarVenta() async {
    final venta = await buscarVenta();
    if (venta == null || !mounted) return;
    _usarVenta(venta);
  }

  void _usarVenta(Venta venta) {
    if (_ventas.any((v) => v.id == venta.id)) {
      avisarPrestamo(context, 'Esa venta ya está agregada', error: true);
      return;
    }
    setState(() {
      _ventas.add(venta);
      ventaCampo.clear();
      agregarDeVenta(venta, todosLosEmbases: true);
    });
  }

  void _quitarVenta(Venta venta) => setState(() {
    _ventas.remove(venta);
    quitarItems((item) => item.ventaId == venta.id);
  });

  /// El mapa se cierra solo al elegir.
  void _marcarEnMapa() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => MapLocationSelector(
        initialLatitude: _punto?.$1,
        initialLongitude: _punto?.$2,
        onLocationSelected: (latitud, longitud, direccion) {
          if (!mounted) return;
          setState(() {
            _punto = (latitud, longitud);
            if (_direccion.text.trim().isEmpty) {
              _direccion.text = direccion ?? '';
            }
          });
        },
      ),
    ),
  );

  Future<void> _crear() async {
    FocusScope.of(context).unfocus();
    final completo = formulario.currentState!.validate();
    final falta = completo ? faltaAlgo : 'Revisa los campos en rojo';
    if (falta != null) {
      avisarPrestamo(context, falta, error: true);
      return;
    }

    String? texto(TextEditingController campo) =>
        campo.text.trim().isEmpty ? null : campo.text.trim();
    final direccion = texto(_direccion);
    final punto = _punto;
    final datos = {
      ...datosComunes,
      'nombre_evento': _nombre.text.trim(),
      'encargado_evento': texto(_encargado),
      'direccion_evento': direccion,
      'telefono_uno': texto(_telefonoUno),
      'telefono_dos': texto(_telefonoDos),
      'chofer_id': choferId,
      'vehiculo_id': vehiculoId,
      // En los eventos el servidor guarda el vehículo como texto
      'vehiculo_asignado': vehiculoNombre,
      'es_venta': false,
      'es_evento': true,
      'ventas_ids': [for (final venta in _ventas) venta.id],
      if (punto != null)
        'ubicacion': {
          'direccion': direccion ?? '',
          'observaciones': direccion ?? '',
          'latitud': punto.$1,
          'longitud': punto.$2,
          'es_ubicacion_manual': true,
        },
    };
    final prestamos = context.read<PrestamosProvider>();
    await guardar(
      () => prestamos.crearPrestamoEvento(datos),
      () => prestamos.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final verde = RangoEnCarrito.verde(context);

    return Scaffold(
      appBar: const CustomGradientAppBar(title: 'Préstamo a evento'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: formulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?buildFallo(),
              const ResumenTitulo('Evento', arriba: 0),
              _campo(
                _nombre,
                'Nombre del evento',
                Icons.event_outlined,
                validar: (texto) =>
                    texto.isEmpty ? 'Escribe el nombre del evento' : null,
              ),
              const SizedBox(height: 12),
              _campo(
                _encargado,
                'Encargado (opcional)',
                Icons.badge_outlined,
                mayusculas: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              _campo(
                _telefonoUno,
                'Teléfono (opcional)',
                Icons.phone_outlined,
                teclado: TextInputType.phone,
                largo: 25,
              ),
              const SizedBox(height: 12),
              _campo(
                _telefonoDos,
                'Otro teléfono (opcional)',
                Icons.phone_outlined,
                teclado: TextInputType.phone,
                largo: 25,
              ),
              const SizedBox(height: 12),
              _campo(
                _direccion,
                'Dirección (opcional)',
                Icons.location_on_outlined,
                lineas: 3,
              ),
              const SizedBox(height: 10),
              if (_punto == null)
                BotonSuave(
                  Icons.add_location_alt_outlined,
                  'Marcar en el mapa',
                  onTap: guardando ? null : _marcarEnMapa,
                )
              else
                Row(
                  children: [
                    Icon(Icons.check_circle_outline, size: 20, color: verde),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Marcado en el mapa',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: verde,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: guardando ? null : _marcarEnMapa,
                      style: TextButton.styleFrom(
                        foregroundColor: HomeEstilo.acento(context),
                      ),
                      child: const Text('Cambiar'),
                    ),
                    IconButton(
                      onPressed: guardando
                          ? null
                          : () => setState(() => _punto = null),
                      tooltip: 'Quitar del mapa',
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              const ResumenTitulo('Ventas (opcional)'),
              buildBuscarVenta(),
              for (final venta in _ventas)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: PrestamoPersona(
                    nombre: 'Venta #${venta.numero}',
                    detalle: venta.cliente?.nombre ?? 'Sin cliente',
                    foto: const PrestamoFoto(
                      nombre: '',
                      icono: Icons.receipt_long_outlined,
                    ),
                    accion: IconButton(
                      onPressed: guardando ? null : () => _quitarVenta(venta),
                      tooltip: 'Quitar la venta',
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ),
              ResumenTitulo(
                items.isEmpty ? 'Artículos' : 'Artículos (${items.length})',
              ),
              buildItems(),
              const ResumenTitulo('Datos del préstamo'),
              ...buildDatos(elegirAlmacen: true),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BarraAccion(
        texto: 'Crear préstamo',
        ocupado: guardando,
        onTap: _crear,
      ),
    );
  }

  Widget _campo(
    TextEditingController campo,
    String nombre,
    IconData icono, {
    TextInputType? teclado,
    TextCapitalization mayusculas = TextCapitalization.sentences,
    int largo = 255,
    int lineas = 1,
    String? Function(String texto)? validar,
  }) => TextFormField(
    controller: campo,
    enabled: !guardando,
    keyboardType: teclado,
    textCapitalization: mayusculas,
    maxLength: largo,
    minLines: 1,
    maxLines: lineas,
    textInputAction: lineas == 1 ? TextInputAction.next : null,
    decoration: InputDecoration(
      labelText: nombre,
      prefixIcon: Icon(icono),
      counterText: '',
    ),
    validator: (texto) => validar?.call((texto ?? '').trim()),
  );
}
