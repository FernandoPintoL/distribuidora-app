import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// El día como lo pide el servidor: "2026-08-11".
String diaServidor(DateTime fecha) => fecha.toIso8601String().split('T').first;

/// Algo con id para elegir de una lista.
typedef Opcion = ({int id, String nombre});

/// Campo que no se escribe: al tocarlo se elige. Sin [onTap] es solo lectura.
class CampoElegir extends StatelessWidget {
  final String nombre;

  /// null = todavía no se eligió.
  final String? valor;
  final String vacio;
  final IconData icono;
  final VoidCallback? onTap;

  const CampoElegir({
    super.key,
    required this.nombre,
    required this.valor,
    this.vacio = 'Elegir',
    required this.icono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final suave = HomeEstilo.textoSuave(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: nombre,
          prefixIcon: Icon(icono),
          suffixIcon: onTap == null
              ? null
              : Icon(Icons.chevron_right, color: suave),
        ),
        child: Text(
          valor ?? vacio,
          style: TextStyle(fontSize: 16, color: valor == null ? suave : null),
        ),
      ),
    );
  }
}

/// Lista desplegable. Con [ninguno] se puede dejar sin elegir.
class CampoLista extends StatelessWidget {
  final String nombre;
  final IconData icono;
  final List<Opcion> opciones;
  final int? elegida;
  final String? ninguno;
  final ValueChanged<int?> onCambio;
  final String? Function(int?)? validar;

  const CampoLista({
    super.key,
    required this.nombre,
    required this.icono,
    required this.opciones,
    required this.elegida,
    this.ninguno,
    required this.onCambio,
    this.validar,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
    // El campo guarda su valor: al cambiar desde afuera hay que rehacerlo
    key: ValueKey((nombre, elegida, opciones.length)),
    initialValue: opciones.any((o) => o.id == elegida) ? elegida : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: nombre, prefixIcon: Icon(icono)),
    items: [
      if (ninguno != null)
        DropdownMenuItem(
          child: Text(
            ninguno!,
            style: TextStyle(color: HomeEstilo.textoSuave(context)),
          ),
        ),
      for (final opcion in opciones)
        DropdownMenuItem(
          value: opcion.id,
          child: Text(
            opcion.nombre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: onCambio,
    validator: validar,
  );
}

/// Campo para una cantidad de unidades. Vacío cuenta como 0.
class CampoCantidad extends StatelessWidget {
  final TextEditingController campo;
  final String nombre;

  /// null = no se puede cambiar.
  final ValueChanged<int>? onCambio;

  const CampoCantidad({
    super.key,
    required this.campo,
    required this.nombre,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: campo,
    enabled: onCambio != null,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    decoration: InputDecoration(labelText: nombre),
    // Así se escribe encima, sin tener que borrar lo que hay
    onTap: () => campo.selection = TextSelection(
      baseOffset: 0,
      extentOffset: campo.text.length,
    ),
    onChanged: (texto) => onCambio?.call(int.tryParse(texto) ?? 0),
  );
}

/// Una persona o un evento, con su foto y, si hace falta, un botón.
class PrestamoPersona extends StatelessWidget {
  final String nombre;
  final String detalle;
  final Widget foto;
  final Widget? accion;

  const PrestamoPersona({
    super.key,
    required this.nombre,
    required this.detalle,
    required this.foto,
    this.accion,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: HomeEstilo.tarjeta(context),
    child: Row(
      children: [
        foto,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nombre,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detalle.isNotEmpty)
                Text(
                  detalle,
                  style: TextStyle(
                    fontSize: 13,
                    color: HomeEstilo.textoSuave(context),
                  ),
                ),
            ],
          ),
        ),
        ?accion,
      ],
    ),
  );
}
