import 'package:flutter/material.dart';

/// Pide por qué se anula o rechaza un pedido; null = se arrepintió.
Future<String?> pedirMotivo(
  BuildContext context, {
  required String titulo,
  required String texto,
  required String accion,
}) => showDialog<String>(
  context: context,
  builder: (_) => _MotivoDialogo(titulo, texto, accion),
);

class _MotivoDialogo extends StatefulWidget {
  final String titulo;
  final String texto;
  final String accion;

  const _MotivoDialogo(this.titulo, this.texto, this.accion);

  @override
  State<_MotivoDialogo> createState() => _MotivoDialogoState();
}

class _MotivoDialogoState extends State<_MotivoDialogo> {
  final _motivo = TextEditingController();
  bool _falta = false;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  void _aceptar() {
    final motivo = _motivo.text.trim();
    if (motivo.isEmpty) {
      setState(() => _falta = true);
      return;
    }
    Navigator.pop(context, motivo);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.titulo),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.texto),
        const SizedBox(height: 16),
        TextField(
          controller: _motivo,
          minLines: 1,
          maxLines: 3,
          // El límite del servidor
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Motivo',
            errorText: _falta ? 'Escribe el motivo' : null,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(
        onPressed: _aceptar,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFDC2626),
          foregroundColor: Colors.white,
        ),
        child: Text(widget.accion),
      ),
    ],
  );
}
