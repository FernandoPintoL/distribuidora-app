import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../config/app_colors.dart';
import '../../models/models.dart';
import '../../providers/providers.dart';
import '../../widgets/location_selector.dart';
import '../../widgets/notificaciones/notificacion_tile.dart';
import '../../widgets/select_search.dart';
import '../../widgets/widgets.dart';
import '../cliente/widgets/home/filtro_chip.dart';
import '../cliente/widgets/home/home_estilo.dart';
import '../pedidos/widgets/direccion_widget.dart';
import '../pedidos/widgets/entrega_piezas.dart';
import '../pedidos/widgets/pedido_estado_etiqueta.dart';
import '../pedidos/widgets/pedido_piezas.dart';
import '../pedidos/widgets/resumen_piezas.dart';
import '../products/widgets/catalogo_grilla.dart';
import 'direccion_form_screen_for_client.dart';
import 'widgets/change_password_modal.dart';
import 'widgets/cliente_foto_selector.dart';
import 'widgets/dia_visita_hoja.dart';
import 'widgets/visitas_tab_widget.dart';

/// Agrega un cliente o, con [client], lo edita. Devuelve true si cambió algo.
class ClientFormScreen extends StatefulWidget {
  final Client? client;

  const ClientFormScreen({super.key, this.client});

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _razonSocial = TextEditingController();
  final _nit = TextEditingController();
  final _email = TextEditingController();
  final _telefono = TextEditingController();
  final _limite = TextEditingController();

  // Solo al crear: después, cada dirección se corrige en su pantalla
  final _direccion = TextEditingController();
  final _referencias = TextEditingController();
  double? _latitud;
  double? _longitud;

  /// Lo último que se completó solo, para actualizarlo si cambia el punto.
  String? _direccionDelMapa;

  int? _localidadId;
  bool _activo = true;
  bool _puedeTenerCredito = false;
  bool _aceptaWhatsapp = false;
  bool _crearUsuario = true;
  List<VentanaEntregaCliente> _ventanas = [];
  final Set<int> _categorias = {};
  List<ClientAddress> _direcciones = [];
  File? _foto;

  /// Al editar, los datos completos; los de la lista pueden venir recortados.
  Client? _cliente;
  String? _errorCarga;

  List<Localidad>? _localidades;
  bool _fallaronLocalidades = false;
  List<CategoriaCliente> _catalogo = [];

  bool _guardando = false;
  String? _error;

  /// Las direcciones y el usuario se guardan aparte, aunque después se
  /// descarte el resto: al salir hay que avisar que algo cambió.
  bool _cambiaronDirecciones = false;

  /// Cómo estaba el formulario al abrirlo, para avisar si se pierden cambios.
  late String _inicial = _huella;

  bool get _editando => widget.client != null;

  /// El crédito tiene su propio permiso, aparte del de editar al cliente.
  bool get _cambiaCredito =>
      context.read<AuthProvider>().hasPermission('clientes.credito');

  String get _huella => [
    for (final c in [
      _nombre,
      _razonSocial,
      _nit,
      _email,
      _telefono,
      _referencias,
    ])
      c.text.trim(),
    _puedeTenerCredito ? _limiteIngresado : 0,
    _puedeTenerCredito,
    _aceptaWhatsapp,
    _activo,
    _localidadId,
    _foto?.path,
    if (_editando) ([..._categorias]..sort()),
    for (final v in _ventanas) '${v.diaSemana} ${horarioDe(v)} ${v.activo}',
  ].join('|');

  double get _limiteIngresado => double.tryParse(_limite.text) ?? 0;

  @override
  void initState() {
    super.initState();
    _inicial = _huella;
    // Los datos del cliente primero: las cargas comparten el error del provider
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [
      _nombre,
      _razonSocial,
      _nit,
      _email,
      _telefono,
      _limite,
      _direccion,
      _referencias,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    final clientes = context.read<ClientProvider>();
    final original = widget.client;
    if (original != null) {
      final cliente = await clientes.getClient(original.id);
      if (!mounted) return;
      if (cliente == null) {
        setState(
          () => _errorCarga = clientes.errorMessage ?? 'Error de conexión',
        );
        return;
      }
      setState(() => _mostrar(cliente));
    }
    await _cargarLocalidades();
    await clientes.loadCategoriasCliente();
    if (!mounted) return;
    setState(() {
      _catalogo = clientes.categoriasCliente;
      // Los que se crean desde la app quedan en la categoría APP
      if (!_editando && _categorias.isEmpty) {
        final app = _catalogo.where(
          (c) =>
              c.clave?.toUpperCase() == 'APP' ||
              c.nombre?.toUpperCase() == 'APP',
        );
        if (app.isNotEmpty) _categorias.add(app.first.id);
      }
    });
  }

  Future<void> _cargarLocalidades() async {
    final clientes = context.read<ClientProvider>();
    setState(() => _fallaronLocalidades = false);
    final bien = await clientes.loadLocalidades();
    if (!mounted) return;
    setState(() {
      _fallaronLocalidades = !bien;
      if (bien) {
        _localidades = clientes.localidades
            .where((l) => l.nombre.trim().isNotEmpty)
            .toList();
      }
    });
  }

  void _mostrar(Client cliente) {
    _cliente = cliente;
    _nombre.text = cliente.nombre;
    _razonSocial.text = cliente.razonSocial ?? '';
    _nit.text = cliente.nit ?? '';
    _email.text = cliente.email ?? '';
    _telefono.text = cliente.telefono ?? '';
    _localidadId = cliente.localidadId;
    _activo = cliente.activo;
    _puedeTenerCredito = cliente.puedeTenerCredito;
    _aceptaWhatsapp = cliente.aceptaWhatsapp;
    final limite = cliente.limiteCredito ?? 0;
    _limite.text = limite <= 0
        ? ''
        : limite.toStringAsFixed(limite == limite.roundToDouble() ? 0 : 2);
    _categorias
      ..clear()
      ..addAll([for (final c in cliente.categorias ?? const []) c.id]);
    _ventanas = [...?cliente.ventanasEntrega];
    _ordenarVentanas();
    _direcciones = [...?cliente.direcciones];
    _inicial = _huella;
  }

  void _ordenarVentanas() => _ventanas.sort((a, b) {
    final dia = a.diaSemana.compareTo(b.diaSemana);
    return dia != 0 ? dia : a.horaInicio.compareTo(b.horaInicio);
  });

  Future<void> _salir() async {
    if (_guardando) return;
    if (_huella != _inicial) {
      final descartar = await confirmarEliminacion(
        context,
        titulo: '¿Salir sin guardar?',
        texto: 'Se perderán los cambios que hiciste.',
        accion: 'Salir',
      );
      if (!descartar || !mounted) return;
    }
    Navigator.pop(context, _cambiaronDirecciones);
  }

  /// Cambia el día [indice] o, sin él, agrega uno o varios.
  Future<void> _editarDia([int? indice]) async {
    FocusScope.of(context).unfocus();
    final elegidas = await DiaVisitaHoja.abrir(
      context,
      indice == null ? null : _ventanas[indice],
    );
    if (elegidas == null || !mounted) return;
    setState(() {
      if (indice != null) _ventanas.removeAt(indice);
      for (final nueva in elegidas) {
        final repetida = _ventanas.any(
          (v) =>
              v.diaSemana == nueva.diaSemana &&
              horarioDe(v) == horarioDe(nueva),
        );
        if (!repetida) _ventanas.add(nueva);
      }
      _ordenarVentanas();
    });
  }

  Future<void> _abrirDireccion([ClientAddress? direccion]) async {
    final clientes = context.read<ClientProvider>();
    final id = widget.client!.id;
    final guardada = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DireccionFormScreenForClient(clientId: id, direccion: direccion),
      ),
    );
    if (guardada != true || !mounted) return;
    _cambiaronDirecciones = true;
    final direcciones = await clientes.getClientAddresses(id);
    if (!mounted || direcciones == null) return;
    setState(() => _direcciones = direcciones);
  }

  /// Usuario y contraseña con que entra el cliente. Se guarda en el momento,
  /// sin esperar a "Guardar cambios", y no toca lo que se esté editando.
  Future<void> _actualizarUsuario() async {
    final cliente = _cliente;
    if (cliente == null) return;
    FocusScope.of(context).unfocus();
    final clientes = context.read<ClientProvider>();
    final avisos = ScaffoldMessenger.of(context);
    final actualizado = await ChangePasswordModal.show(context, cliente);
    if (!actualizado || !mounted) return;
    _cambiaronDirecciones = true;
    avisos.showSnackBar(const SnackBar(content: Text('Usuario actualizado')));
    // Solo para mostrar el usuario nuevo: el formulario queda como está
    final recargado = await clientes.getClient(cliente.id);
    if (!mounted || recargado == null) return;
    setState(() => _cliente = recargado);
  }

  void _alMarcarPunto(double? latitud, double? longitud, String? calle) {
    setState(() {
      _latitud = latitud;
      _longitud = longitud;
    });
    // La calle que da el mapa no reemplaza a la que escribió alguien
    if (calle != null &&
        calle.isNotEmpty &&
        calle != 'Dirección no disponible' &&
        (_direccion.text.isEmpty || _direccion.text == _direccionDelMapa)) {
      _direccionDelMapa = calle;
      _direccion.text = calle;
    }
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      setState(() => _error = 'Revisa los datos marcados en rojo.');
      return;
    }
    final conPunto = _latitud != null && _longitud != null;
    if (!_editando &&
        !conPunto &&
        (_direccion.text.trim().isNotEmpty ||
            _referencias.text.trim().isNotEmpty)) {
      setState(() => _error = 'Falta marcar la dirección en el mapa.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });

    final clientes = context.read<ClientProvider>();
    final bien = _editando
        ? await _actualizar(clientes)
        : await _crear(clientes, conPunto: conPunto);
    if (!mounted) return;

    if (!bien) {
      setState(() {
        _guardando = false;
        _error = clientes.errorMessage ?? 'Inténtalo de nuevo.';
      });
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_editando ? 'Cliente actualizado' : 'Cliente creado'),
      ),
    );
    Navigator.pop(context, true);
  }

  /// Los datos vacíos también se mandan: si no, no se podrían borrar. Las
  /// direcciones no, porque el servidor borra las que no se le mandan.
  Future<bool> _actualizar(ClientProvider clientes) => clientes.updateClient(
    widget.client!.id,
    nombre: _nombre.text.trim(),
    razonSocial: _razonSocial.text.trim(),
    nit: _nit.text.trim(),
    email: _email.text.trim(),
    telefono: _telefono.text.trim(),
    localidadId: _localidadId,
    activo: _activo,
    aceptaWhatsapp: _aceptaWhatsapp,
    puedeTenerCredito: _cambiaCredito ? _puedeTenerCredito : null,
    limiteCredito: !_cambiaCredito
        ? null
        : _puedeTenerCredito
        ? _limiteIngresado
        : 0,
    ventanasEntrega: _ventanas,
    categoriasIds: _categorias.toList(),
    fotoPerfil: _foto,
  );

  Future<bool> _crear(ClientProvider clientes, {required bool conPunto}) {
    String? texto(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final telefono = texto(_telefono);

    return clientes.createClient(
      nombre: _nombre.text.trim(),
      razonSocial: texto(_razonSocial),
      nit: texto(_nit),
      email: texto(_email),
      telefono: telefono,
      localidadId: _localidadId,
      latitud: _latitud,
      longitud: _longitud,
      aceptaWhatsapp: _aceptaWhatsapp,
      crearUsuario: _crearUsuario,
      password: _crearUsuario ? telefono : null,
      direcciones: [
        if (conPunto)
          ClientAddress(
            direccion: texto(_direccion),
            observaciones: texto(_referencias),
            esPrincipal: true,
            latitud: _latitud,
            longitud: _longitud,
          ),
      ],
      ventanasEntrega: _ventanas,
      categoriasIds: _categorias.isEmpty ? null : _categorias.toList(),
      fotoPerfil: _foto,
    );
  }

  @override
  Widget build(BuildContext context) {
    final errorCarga = _errorCarga;
    final listo = !_editando || _cliente != null;
    final error = _error;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _salir();
      },
      child: Scaffold(
        appBar: CustomGradientAppBar(
          title: _editando ? 'Editar cliente' : 'Nuevo cliente',
        ),
        body: listo
            ? _buildFormulario()
            : errorCarga != null
            ? CatalogoMensaje(
                icono: Icons.cloud_off_outlined,
                titulo: 'No se pudieron cargar los datos',
                detalle: errorCarga,
                accion: 'Reintentar',
                onAccion: () {
                  setState(() => _errorCarga = null);
                  _cargar();
                },
              )
            : Center(
                child: CircularProgressIndicator(
                  color: HomeEstilo.acento(context),
                ),
              ),
        bottomNavigationBar: !listo
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: PedidoAviso(
                        icono: Icons.error_outline,
                        titulo: 'No se pudo guardar',
                        texto: error,
                        color: PedidoAviso.rojo(context),
                      ),
                    ),
                  BarraAccion(
                    texto: _editando ? 'Guardar cambios' : 'Crear cliente',
                    ocupado: _guardando,
                    onTap: _guardar,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildFormulario() {
    return Form(
      key: _formKey,
      child: AbsorbPointer(
        absorbing: _guardando,
        child: SingleChildScrollView(
          child: Column(
            children: [
              ClienteFotoSelector(
                cliente: _cliente,
                nueva: _foto,
                onCambio: (foto) => setState(() => _foto = foto),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._buildDatos(),
                    ..._buildContacto(),
                    ...(_editando
                        ? _buildDirecciones()
                        : _buildDireccionNueva()),
                    ..._buildDias(),
                    if (_editando) ...[
                      if (_catalogo.isNotEmpty) ..._buildCategorias(),
                      ..._buildConfiguracion(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildDatos() => [
    const ResumenTitulo('Datos', arriba: 0),
    _campo(
      _nombre,
      'Nombre',
      mayusculas: TextCapitalization.words,
      validar: (texto) => texto.isEmpty ? 'Escribe el nombre' : null,
    ),
    const SizedBox(height: 14),
    _campo(
      _razonSocial,
      'Razón social (opcional)',
      mayusculas: TextCapitalization.words,
    ),
    const SizedBox(height: 14),
    _campo(
      _nit,
      'NIT o CI (opcional)',
      teclado: TextInputType.number,
      soloNumeros: true,
      largo: 50,
    ),
  ];

  List<Widget> _buildContacto() => [
    const ResumenTitulo('Contacto'),
    _campo(
      _telefono,
      !_editando && _crearUsuario ? 'Teléfono' : 'Teléfono (opcional)',
      teclado: TextInputType.phone,
      soloNumeros: true,
      largo: 20,
      // El servidor usa el teléfono como contraseña, y pide 8
      validar: (texto) => !_editando && _crearUsuario && texto.length < 8
          ? 'Para crear su usuario debe tener al menos 8 números'
          : null,
    ),
    const SizedBox(height: 14),
    _Opciones([
      _Interruptor(
        titulo: 'Acepta avisos por WhatsApp',
        detalle: 'Actívalo solo si el cliente dijo que sí',
        valor: _aceptaWhatsapp,
        onCambio: (valor) => setState(() => _aceptaWhatsapp = valor),
      ),
    ]),
    const SizedBox(height: 14),
    _campo(
      _email,
      'Correo (opcional)',
      teclado: TextInputType.emailAddress,
      validar: (texto) =>
          texto.isEmpty || RegExp(r'^\S+@\S+\.\S+$').hasMatch(texto)
          ? null
          : 'El correo no es válido',
    ),
    const SizedBox(height: 14),
    _buildLocalidad(),
    if (_editando) ..._buildAcceso(),
    if (!_editando) ...[
      const SizedBox(height: 14),
      _Opciones([
        _Interruptor(
          titulo: 'Crear usuario para la app',
          detalle: 'Entra con su teléfono como usuario y contraseña',
          valor: _crearUsuario,
          onCambio: (valor) => setState(() => _crearUsuario = valor),
        ),
      ]),
    ],
  ];

  /// Solo si ya tiene usuario: sin él, el servidor no tiene qué cambiar.
  List<Widget> _buildAcceso() {
    final cliente = _cliente;
    if (cliente == null || (cliente.userId == null && cliente.user == null)) {
      return const [];
    }
    final usuario = cliente.user?.usernick;
    return [
      const SizedBox(height: 14),
      _Opciones([
        _Fila(
          icono: Icons.lock_outline,
          onTap: _actualizarUsuario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Usuario y contraseña',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              Text(
                usuario == null || usuario.isEmpty
                    ? 'Con los que entra a la app'
                    : 'Entra a la app como $usuario',
                style: TextStyle(
                  fontSize: 13,
                  color: HomeEstilo.textoSuave(context),
                ),
              ),
            ],
          ),
        ),
      ]),
    ];
  }

  Widget _buildLocalidad() {
    final localidades = _localidades;
    if (localidades == null) {
      return _fallaronLocalidades
          ? HomeAviso(
              icono: Icons.cloud_off_outlined,
              mensaje: 'No se cargaron las localidades',
              accion: 'Reintentar',
              onAccion: _cargarLocalidades,
            )
          : const LinearProgressIndicator();
    }
    return SelectSearch<Localidad>(
      label: 'Localidad',
      hintText: 'Buscar localidad…',
      items: localidades,
      value: localidades.where((l) => l.id == _localidadId).firstOrNull,
      displayString: (l) => l.nombre,
      onChanged: (l) => setState(() => _localidadId = l?.id),
    );
  }

  List<Widget> _buildDireccionNueva() => [
    const ResumenTitulo('Dirección de entrega'),
    LocationSelector(
      initialLatitude: _latitud,
      initialLongitude: _longitud,
      onLocationSelected: _alMarcarPunto,
    ),
    const SizedBox(height: 14),
    _campo(
      _direccion,
      'Dirección (opcional)',
      ejemplo: 'Calle, número y barrio',
      lineas: 2,
      mayusculas: TextCapitalization.sentences,
    ),
    const SizedBox(height: 14),
    _campo(
      _referencias,
      'Referencias (opcional)',
      ejemplo: 'Casa azul, portón negro, junto al mercado',
      lineas: 2,
      mayusculas: TextCapitalization.sentences,
    ),
  ];

  List<Widget> _buildDirecciones() {
    final direcciones = [
      ..._direcciones.where((d) => d.esPrincipal),
      ..._direcciones.where((d) => !d.esPrincipal),
    ];
    return [
      const ResumenTitulo('Direcciones'),
      if (direcciones.isNotEmpty) ...[
        _Opciones([
          for (final d in direcciones)
            _Fila(
              icono: d.esPrincipal
                  ? Icons.home_outlined
                  : Icons.location_on_outlined,
              onTap: () => _abrirDireccion(d),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (d.esPrincipal && direcciones.length > 1) ...[
                    const EstadoEtiqueta('Principal', '#16A34A'),
                    const SizedBox(height: 4),
                  ],
                  DireccionTexto(d),
                  if (!d.tienePunto)
                    Text(
                      'Falta marcarla en el mapa',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PedidoAviso.rojo(context),
                      ),
                    ),
                ],
              ),
            ),
        ]),
        const SizedBox(height: 10),
      ],
      BotonSuave(
        Icons.add_location_alt_outlined,
        'Agregar dirección',
        onTap: _abrirDireccion,
      ),
    ];
  }

  List<Widget> _buildDias() => [
    const ResumenTitulo('Días de visita'),
    if (_ventanas.isNotEmpty) ...[
      _Opciones([
        for (final (i, v) in _ventanas.indexed)
          _Fila(
            icono: Icons.event_outlined,
            onTap: () => _editarDia(i),
            accion: IconButton(
              onPressed: () => setState(() => _ventanas.removeAt(i)),
              tooltip: 'Quitar',
              icon: Icon(
                Icons.delete_outline,
                size: 22,
                color: PedidoAviso.rojo(context),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombreDia(v.diaSemana),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${horarioDe(v)}${v.activo ? '' : ' · Inactivo'}',
                  style: TextStyle(
                    fontSize: 13,
                    color: HomeEstilo.textoSuave(context),
                  ),
                ),
              ],
            ),
          ),
      ]),
      const SizedBox(height: 10),
    ],
    BotonSuave(Icons.add, 'Agregar días', onTap: _editarDia),
  ];

  List<Widget> _buildCategorias() => [
    const ResumenTitulo('Categorías'),
    Wrap(
      runSpacing: 8,
      children: [
        for (final c in _catalogo)
          FiltroChip(
            nombre: c.nombre ?? c.clave ?? 'Categoría ${c.id}',
            activo: _categorias.contains(c.id),
            onTap: () => setState(
              () => _categorias.contains(c.id)
                  ? _categorias.remove(c.id)
                  : _categorias.add(c.id),
            ),
          ),
      ],
    ),
  ];

  List<Widget> _buildConfiguracion() => [
    const ResumenTitulo('Configuración'),
    _Opciones([
      _Interruptor(
        titulo: 'Estado del cliente',
        detalle: _activo ? 'Activo' : 'Inactivo',
        valor: _activo,
        onCambio: (valor) => setState(() => _activo = valor),
      ),
      _Interruptor(
        titulo: 'Puede tener crédito',
        detalle: _cambiaCredito
            ? 'Permite que compre a crédito'
            : 'No tienes permiso para cambiarlo',
        valor: _puedeTenerCredito,
        onCambio: _cambiaCredito
            ? (valor) => setState(() => _puedeTenerCredito = valor)
            : null,
      ),
    ]),
    if (_puedeTenerCredito) ...[
      const SizedBox(height: 14),
      TextFormField(
        controller: _limite,
        enabled: _cambiaCredito,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
        ],
        decoration: const InputDecoration(
          labelText: 'Límite de crédito',
          prefixText: 'Bs ',
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _limite,
        builder: (context, _, _) => _limiteIngresado > 0
            ? const SizedBox.shrink()
            : const Padding(
                padding: EdgeInsets.only(top: 10),
                child: PedidoAviso(
                  icono: Icons.warning_amber_rounded,
                  titulo: 'Sin límite',
                  texto:
                      'El cliente puede comprar a crédito por cualquier '
                      'monto.',
                ),
              ),
      ),
    ],
  ];

  Widget _campo(
    TextEditingController controller,
    String nombre, {
    String? ejemplo,
    TextInputType? teclado,
    TextCapitalization mayusculas = TextCapitalization.none,
    bool soloNumeros = false,
    int largo = 255,
    int lineas = 1,
    String? Function(String texto)? validar,
  }) => TextFormField(
    controller: controller,
    keyboardType: teclado,
    textCapitalization: mayusculas,
    textInputAction: lineas == 1 ? TextInputAction.next : null,
    inputFormatters: [if (soloNumeros) FilteringTextInputFormatter.digitsOnly],
    maxLength: largo,
    minLines: lineas == 1 ? null : lineas,
    maxLines: lineas == 1 ? 1 : lineas + 2,
    decoration: InputDecoration(
      labelText: nombre,
      hintText: ejemplo,
      errorMaxLines: 2,
      alignLabelWithHint: true,
      counterText: '',
    ),
    validator: (texto) => validar?.call((texto ?? '').trim()),
  );
}

/// Tarjeta con filas separadas por una línea.
class _Opciones extends StatelessWidget {
  final List<Widget> filas;

  const _Opciones(this.filas);

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).cardColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(HomeEstilo.radio),
      side: BorderSide(color: HomeEstilo.borde(context)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, fila) in filas.indexed) ...[
          if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
          fila,
        ],
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  final IconData icono;
  final Widget child;
  final VoidCallback onTap;

  /// Por defecto, la flecha de que se puede abrir.
  final Widget? accion;

  const _Fila({
    required this.icono,
    required this.child,
    required this.onTap,
    this.accion,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.fromLTRB(14, 12, accion == null ? 12 : 4, 12),
      child: Row(
        children: [
          Icon(icono, color: HomeEstilo.acento(context)),
          const SizedBox(width: 12),
          Expanded(child: child),
          const SizedBox(width: 8),
          accion ??
              Icon(Icons.chevron_right, color: HomeEstilo.textoSuave(context)),
        ],
      ),
    ),
  );
}

class _Interruptor extends StatelessWidget {
  final String titulo;
  final String detalle;
  final bool valor;

  /// Sin esto se ve, pero no se puede cambiar.
  final ValueChanged<bool>? onCambio;

  const _Interruptor({
    required this.titulo,
    required this.detalle,
    required this.valor,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => SwitchListTile(
    value: valor,
    onChanged: onCambio,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    activeTrackColor: AppColors.secondaryLight,
    activeThumbColor: AppColors.primaryDark,
    title: Text(
      titulo,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      detalle,
      style: TextStyle(fontSize: 13, color: HomeEstilo.textoSuave(context)),
    ),
  );
}
