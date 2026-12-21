import 'package:flutter/material.dart';
import '../../../models/models.dart';
import '../../chofer/widgets/prestamo_campos.dart';
import '../../chofer/widgets/prestamo_piezas.dart';
import '../../cliente/widgets/home/filtro_chip.dart';
import '../../cliente/widgets/home/home_estilo.dart';
import '../../pedidos/widgets/entrega_piezas.dart';
import '../../pedidos/widgets/pedido_piezas.dart';
import 'orden_piezas.dart';

const _titulo = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);

/// Hoja que sube desde abajo.
Future<T?> abrirHoja<T>(BuildContext context, Widget hoja) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SafeArea(top: false, child: hoja),
    );

/// Todos los datos del cliente y lo que se puede hacer con él.
Future<void> verOrdenCliente(
  BuildContext context,
  ClienteOrdenDelDia cliente, {
  required VoidCallback? onVisita,
  required VoidCallback onPedido,
  required VoidCallback? onMapa,
}) => abrirHoja(
  context,
  _ClienteHoja(
    cliente: cliente,
    onVisita: onVisita,
    onPedido: onPedido,
    onMapa: onMapa,
  ),
);

class _ClienteHoja extends StatelessWidget {
  final ClienteOrdenDelDia cliente;
  final VoidCallback? onVisita;
  final VoidCallback onPedido;
  final VoidCallback? onMapa;

  const _ClienteHoja({
    required this.cliente,
    required this.onVisita,
    required this.onPedido,
    required this.onMapa,
  });

  @override
  Widget build(BuildContext context) {
    final telefono = cliente.telefono ?? '';
    final lugar = cliente.direccion;
    final limite = cliente.limiteCredito ?? 0;
    final datos = <(String, String?)>[
      ('Horario', cliente.horario),
      ('Localidad', cliente.nombreLocalidad),
      ('Dirección', lugar.direccion),
      ('Ciudad', lugar.ciudad),
      ('Referencia', lugar.observaciones),
      ('Correo', cliente.email),
      if (cliente.puedeTenerCredito)
        (
          'Límite de crédito',
          limite > 0 ? 'Bs ${limite.toStringAsFixed(2)}' : 'Sin límite',
        ),
      ('Preventista', cliente.preventistaAsignado),
      if (cliente.visitado) ('Visita', cliente.detalleVisita),
    ];
    final acciones = <(IconData, String, VoidCallback?)>[
      (Icons.check_circle_outline, 'Marcar visita', onVisita),
      (Icons.add_shopping_cart, 'Hacer pedido', onPedido),
      (Icons.map_outlined, 'Ver en el mapa', onMapa),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              PrestamoFoto(
                nombre: cliente.nombre,
                foto: cliente.fotoPerfil,
                lado: 64,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cliente.nombre, style: _titulo),
                    if (cliente.codigoCliente case final codigo?)
                      Text(
                        codigo,
                        style: TextStyle(
                          fontSize: 13,
                          color: HomeEstilo.textoSuave(context),
                        ),
                      ),
                    const SizedBox(height: 6),
                    VisitaEtiqueta(cliente),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (telefono.isNotEmpty) PrestamoTelefono(telefono),
          const SizedBox(height: 8),
          PedidoDatos([
            for (final (nombre, valor) in datos)
              if (valor != null && valor.isNotEmpty)
                (nombre, PedidoDatos.texto(valor)),
          ]),
          const SizedBox(height: 6),
          for (final (icono, texto, accion) in acciones)
            if (accion != null) ...[
              const SizedBox(height: 10),
              BotonSuave(
                icono,
                texto,
                onTap: () {
                  Navigator.pop(context);
                  accion();
                },
              ),
            ],
        ],
      ),
    );
  }
}

/// Elige una localidad, con lo visitado en cada una. Devuelve su nombre, ''
/// para todas, o null si se cerró sin elegir.
Future<String?> elegirLocalidad(
  BuildContext context,
  List<ClienteOrdenDelDia> clientes,
  String? elegida,
) => abrirHoja<String>(
  context,
  _LocalidadHoja(clientes: clientes, elegida: elegida ?? ''),
);

class _LocalidadHoja extends StatelessWidget {
  final List<ClienteOrdenDelDia> clientes;
  final String elegida;

  const _LocalidadHoja({required this.clientes, required this.elegida});

  @override
  Widget build(BuildContext context) {
    final grupos = <String, List<ClienteOrdenDelDia>>{};
    for (final cliente in clientes) {
      (grupos[cliente.nombreLocalidad] ??= []).add(cliente);
    }
    final nombres = grupos.keys.toList()
      ..sort((a, b) => grupos[b]!.length.compareTo(grupos[a]!.length));

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Localidad', style: _titulo),
        ),
        _buildFila(context, '', clientes),
        for (final nombre in nombres)
          _buildFila(context, nombre, grupos[nombre]!),
      ],
    );
  }

  Widget _buildFila(
    BuildContext context,
    String nombre,
    List<ClienteOrdenDelDia> suyos,
  ) {
    final hechas = suyos.where((c) => c.visitado).length;
    return ListTile(
      onTap: () => Navigator.pop(context, nombre),
      selected: nombre == elegida,
      selectedColor: HomeEstilo.acento(context),
      title: Text(
        nombre.isEmpty ? 'Todas' : nombre,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: Text('$hechas de ${suyos.length} visitados'),
      trailing: nombre == elegida ? const Icon(Icons.check) : null,
    );
  }
}

/// Elige una de [opciones]. Devuelve null si se cerró sin elegir.
Future<({T valor})?> elegirOpcion<T>(
  BuildContext context, {
  required String titulo,
  required List<(String, T)> opciones,
  required T elegida,
}) => abrirHoja<({T valor})>(
  context,
  Builder(
    builder: (hoja) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(titulo, style: _titulo),
        ),
        for (final (nombre, valor) in opciones)
          ListTile(
            onTap: () => Navigator.pop(hoja, (valor: valor)),
            selected: valor == elegida,
            selectedColor: HomeEstilo.acento(hoja),
            title: Text(
              nombre,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            trailing: valor == elegida ? const Icon(Icons.check) : null,
          ),
      ],
    ),
  ),
);

/// Entre qué horas empieza la visita ("08:00"); null = sin tope.
typedef RangoHoras = ({String? desde, String? hasta});

/// Elige un horario. Devuelve null si se cerró sin elegir.
Future<RangoHoras?> elegirHorario(
  BuildContext context,
  List<ClienteOrdenDelDia> clientes,
  RangoHoras actual,
) => abrirHoja<RangoHoras>(
  context,
  _HorarioHoja(clientes: clientes, actual: actual),
);

class _HorarioHoja extends StatefulWidget {
  final List<ClienteOrdenDelDia> clientes;
  final RangoHoras actual;

  const _HorarioHoja({required this.clientes, required this.actual});

  @override
  State<_HorarioHoja> createState() => _HorarioHojaState();
}

class _HorarioHojaState extends State<_HorarioHoja> {
  late RangoHoras _rango = widget.actual;

  /// Las horas en las que empieza algún cliente del día.
  late final List<String> _horas =
      widget.clientes
          .map((c) => horaCorta(c.ventanaHoraria.horaInicio))
          .nonNulls
          .toSet()
          .toList()
        ..sort();

  Future<void> _elegirHora({required bool desde}) async {
    final actual = (desde ? _rango.desde : _rango.hasta) ?? '08:00';
    final [hora, minuto] = actual.split(':').map(int.parse).toList();
    final elegida = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hora, minute: minuto),
    );
    if (elegida == null || !mounted) return;
    final texto = [
      elegida.hour,
      elegida.minute,
    ].map((n) => '$n'.padLeft(2, '0')).join(':');
    setState(
      () => _rango = desde
          ? (desde: texto, hasta: _rango.hasta)
          : (desde: _rango.desde, hasta: texto),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (:desde, :hasta) = _rango;
    final alReves =
        desde != null && hasta != null && desde.compareTo(hasta) > 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Hora de inicio de la visita', style: _titulo),
          const SizedBox(height: 12),
          Wrap(
            runSpacing: 8,
            children: [
              FiltroChip(
                nombre: 'Cualquier hora',
                activo: desde == null && hasta == null,
                onTap: () => Navigator.pop(context, (desde: null, hasta: null)),
              ),
              for (final hora in _horas)
                FiltroChip(
                  nombre: hora,
                  activo: desde == hora && hasta == hora,
                  onTap: () =>
                      Navigator.pop(context, (desde: hora, hasta: hora)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          CampoElegir(
            nombre: 'Desde',
            valor: desde,
            vacio: 'Sin tope',
            icono: Icons.schedule,
            onTap: () => _elegirHora(desde: true),
          ),
          const SizedBox(height: 12),
          CampoElegir(
            nombre: 'Hasta',
            valor: hasta,
            vacio: 'Sin tope',
            icono: Icons.schedule,
            onTap: () => _elegirHora(desde: false),
          ),
          if (alReves) ...[
            const SizedBox(height: 8),
            Text(
              '"Desde" tiene que ser antes que "Hasta"',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
          const SizedBox(height: 16),
          BotonSuave(
            Icons.check,
            'Aplicar',
            onTap: alReves ? null : () => Navigator.pop(context, _rango),
          ),
        ],
      ),
    );
  }
}
