import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../cliente/widgets/home/home_estilo.dart';

/// Las opciones en una sola tarjeta, una debajo de la otra.
class PerfilOpciones extends StatelessWidget {
  final List<Widget> opciones;

  const PerfilOpciones(this.opciones, {super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HomeEstilo.radio),
        side: BorderSide(color: HomeEstilo.borde(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, opcion) in opciones.indexed) ...[
            if (i > 0) Divider(height: 1, color: HomeEstilo.borde(context)),
            opcion,
          ],
        ],
      ),
    );
  }
}

/// Una opción: abre algo o, con [interruptor], se prende y se apaga.
class PerfilOpcion extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String titulo;
  final String detalle;
  final VoidCallback onTap;

  /// null = no es un interruptor.
  final bool? interruptor;

  const PerfilOpcion({
    super.key,
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.onTap,
    this.interruptor,
  });

  @override
  Widget build(BuildContext context) {
    final prendido = interruptor;
    final suave = HomeEstilo.textoSuave(context);

    final fila = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icono, size: 22, color: color),
      ),
      title: Text(
        titulo,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(detalle, style: TextStyle(fontSize: 13, color: suave)),
      trailing: prendido == null
          ? Icon(Icons.chevron_right, color: suave)
          : ExcludeFocus(
              child: Switch(
                value: prendido,
                onChanged: (_) => onTap(),
                activeTrackColor: AppColors.secondaryLight,
                activeThumbColor: AppColors.primaryDark,
              ),
            ),
    );
    return prendido == null ? fila : MergeSemantics(child: fila);
  }
}
