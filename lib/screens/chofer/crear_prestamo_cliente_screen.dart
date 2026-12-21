import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/client.dart';
import '../../models/direccion_cliente.dart';
import '../../models/venta.dart';
import '../../providers/client_provider.dart';
import '../../providers/prestamos_provider.dart';
import '../../utils/mapa_externo.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import 'widgets/prestamo_campos.dart';
import 'widgets/prestamo_formulario.dart';
import 'widgets/prestamo_piezas.dart';

/// A quién se le presta: lo trae la venta o se busca por su nombre.
typedef _Cliente = ({int id, String nombre, String? telefono, String? foto});

/// Nuevo préstamo a un cliente. Devuelve true si se creó.
class CrearPrestamoClienteScreen extends StatefulWidget {
  /// Si viene, el formulario abre con esta venta ya cargada.
  final Venta? venta;

  const CrearPrestamoClienteScreen({super.key, this.venta});

  @override
  State<CrearPrestamoClienteScreen> createState() =>
      _CrearPrestamoClienteScreenState();
}

class _CrearPrestamoClienteScreenState extends State<CrearPrestamoClienteScreen>
    with PrestamoFormulario {
  final _observaciones = TextEditingController();
  _Cliente? _cliente;
  Venta? _venta;

  @override
  void dispose() {
    _observaciones.dispose();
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
    final cliente = venta.cliente;
    if (cliente == null) {
      avisarPrestamo(context, 'Esa venta no tiene cliente', error: true);
      return;
    }
    setState(() {
      quitarItems((_) => true);
      _venta = venta;
      _cliente = (
        id: cliente.id,
        nombre: cliente.nombre,
        telefono: cliente.telefono,
        foto: cliente.fotoPerfil,
      );
      agregarDeVenta(venta, todosLosEmbases: false);
    });
  }

  void _quitarVenta() => setState(() {
    quitarItems((item) => item.ventaId != null);
    _venta = null;
    _cliente = null;
    ventaCampo.clear();
  });

  Future<void> _elegirCliente() async {
    final elegido = await showModalBottomSheet<Client>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _BuscarCliente(),
    );
    if (elegido == null || !mounted) return;
    setState(
      () => _cliente = (
        id: elegido.id,
        nombre: elegido.nombre,
        telefono: elegido.telefono,
        foto: elegido.fotoPerfil,
      ),
    );
  }

  /// La de la venta o, si no tiene, la principal del cliente.
  DireccionCliente? get _direccion {
    final direcciones =
        _venta?.cliente?.direcciones ?? const <DireccionCliente>[];
    return _venta?.direccionCliente ??
        direcciones.where((d) => d.esPrincipal).firstOrNull ??
        direcciones.firstOrNull;
  }

  Future<void> _crear() async {
    FocusScope.of(context).unfocus();
    final cliente = _cliente;
    final falta = cliente == null ? 'Elige el cliente' : faltaAlgo;
    if (cliente == null || falta != null) {
      avisarPrestamo(context, falta!, error: true);
      return;
    }

    final venta = _venta;
    final direccion = _direccion;
    final observaciones = _observaciones.text.trim();
    final datos = {
      ...datosComunes,
      'cliente_id': cliente.id,
      'observaciones': observaciones.isEmpty ? null : observaciones,
      'es_venta': venta != null,
      'es_evento': false,
      'venta_id': ?venta?.id,
      'chofer_id': ?choferId,
      'vehiculo_id': ?vehiculoId,
      if (direccion != null)
        'ubicacion': {
          'direccion': direccion.direccion,
          'localidad_id': direccion.localidad?.id,
          'es_ubicacion_manual': false,
          'latitud': ?direccion.latitud,
          'longitud': ?direccion.longitud,
        },
    };
    final prestamos = context.read<PrestamosProvider>();
    await guardar(
      () => prestamos.crearPrestamoCliente(datos),
      () => prestamos.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final venta = _venta;
    final cliente = _cliente;
    final direccion = _direccion;

    return Scaffold(
      appBar: const CustomGradientAppBar(title: 'Préstamo a cliente'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: formulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?buildFallo(),
              const ResumenTitulo('Venta (opcional)', arriba: 0),
              if (venta == null)
                buildBuscarVenta()
              else
                PrestamoPersona(
                  nombre: 'Venta #${venta.numero}',
                  detalle: 'Total Bs ${venta.total.toStringAsFixed(2)}',
                  foto: const PrestamoFoto(
                    nombre: '',
                    icono: Icons.receipt_long_outlined,
                  ),
                  accion: IconButton(
                    onPressed: guardando ? null : _quitarVenta,
                    tooltip: 'Quitar la venta',
                    icon: const Icon(Icons.close),
                  ),
                ),
              const ResumenTitulo('Cliente'),
              if (cliente == null)
                CampoElegir(
                  nombre: 'Cliente',
                  valor: null,
                  vacio: 'Buscar cliente',
                  icono: Icons.person_outline,
                  onTap: _elegirCliente,
                )
              else
                PrestamoPersona(
                  nombre: cliente.nombre,
                  detalle: cliente.telefono ?? '',
                  foto: PrestamoFoto(
                    nombre: cliente.nombre,
                    foto: cliente.foto,
                  ),
                  // El de una venta es el de la venta
                  accion: venta != null
                      ? null
                      : TextButton(
                          onPressed: guardando ? null : _elegirCliente,
                          style: TextButton.styleFrom(
                            foregroundColor: HomeEstilo.acento(context),
                          ),
                          child: const Text('Cambiar'),
                        ),
                ),
              if (direccion != null) ...[
                const SizedBox(height: 10),
                _Direccion(direccion),
              ],
              ResumenTitulo(
                items.isEmpty ? 'Artículos' : 'Artículos (${items.length})',
              ),
              buildItems(),
              const ResumenTitulo('Datos del préstamo'),
              ...buildDatos(elegirAlmacen: false),
              const SizedBox(height: 12),
              TextField(
                controller: _observaciones,
                minLines: 2,
                maxLines: 4,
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
        texto: 'Crear préstamo',
        ocupado: guardando,
        onTap: _crear,
      ),
    );
  }
}

/// Adónde va el préstamo, con lo anotado para encontrarla.
class _Direccion extends StatelessWidget {
  final DireccionCliente direccion;

  const _Direccion(this.direccion);

  @override
  Widget build(BuildContext context) {
    final d = direccion;
    final latitud = d.latitud ?? 0;
    final longitud = d.longitud ?? 0;
    final lineas = <String>{
      for (final t in [d.direccion, d.observaciones, d.localidad?.nombre])
        if ((t ?? '').trim().isNotEmpty) t!.trim(),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: HomeEstilo.tarjeta(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                color: HomeEstilo.acento(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  lineas.isEmpty ? 'Dirección sin detalle' : lineas.join('\n'),
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            ],
          ),
          if (latitud != 0 || longitud != 0) ...[
            const SizedBox(height: 12),
            BotonSuave(
              Icons.map_outlined,
              'Ver en el mapa',
              onTap: () => abrirEnMapa(context, latitud, longitud),
            ),
          ],
        ],
      ),
    );
  }
}

/// Busca clientes mientras se escribe. Devuelve el elegido.
class _BuscarCliente extends StatefulWidget {
  const _BuscarCliente();

  @override
  State<_BuscarCliente> createState() => _BuscarClienteState();
}

class _BuscarClienteState extends State<_BuscarCliente> {
  Timer? _espera;
  String _texto = '';

  /// null = buscando.
  List<Client>? _clientes = const [];

  @override
  void dispose() {
    _espera?.cancel();
    super.dispose();
  }

  void _escribir(String escrito) {
    final texto = escrito.trim();
    _espera?.cancel();
    setState(() {
      _texto = texto;
      _clientes = texto.isEmpty ? const [] : null;
    });
    if (texto.isEmpty) return;
    _espera = Timer(const Duration(milliseconds: 350), () async {
      final encontrados = await context.read<ClientProvider>().searchClients(
        texto,
        limit: 20,
      );
      // Mientras tanto pudo escribir otra cosa
      if (mounted && _texto == texto) setState(() => _clientes = encontrados);
    });
  }

  @override
  Widget build(BuildContext context) {
    final clientes = _clientes;
    final suave = HomeEstilo.textoSuave(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 4, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Elegir cliente',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                autofocus: true,
                onChanged: _escribir,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Nombre, teléfono o código',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: clientes == null
                  ? const Center(child: CircularProgressIndicator())
                  : clientes.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _texto.isEmpty
                            ? 'Escribe para buscar'
                            : 'Ningún cliente coincide',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14, color: suave),
                      ),
                    )
                  : ListView.separated(
                      itemCount: clientes.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: HomeEstilo.borde(context)),
                      itemBuilder: (context, i) {
                        final cliente = clientes[i];
                        return ListTile(
                          onTap: () => Navigator.pop(context, cliente),
                          leading: PrestamoFoto(
                            nombre: cliente.nombre,
                            foto: cliente.fotoPerfil,
                            lado: 40,
                          ),
                          title: Text(
                            cliente.nombre,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: (cliente.telefono ?? '').isEmpty
                              ? null
                              : Text(
                                  cliente.telefono!,
                                  style: TextStyle(fontSize: 13, color: suave),
                                ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
