/// Por dónde va un pedido para el cliente, en el orden del recorrido.
/// La lista se filtra en el servidor (Proforma::ETAPAS).
/// Una compra ya está aprobada: nunca está en [porAprobar].
enum EtapaPedido {
  porAprobar('por_aprobar', 'Esperando aprobación', '#F59E0B'),
  preparando('preparando', 'Preparando', '#A855F7'),
  porRetirar('por_retirar', 'Para retirar', '#0EA5E9'),
  enTransito('en_transito', 'En tránsito', '#3B82F6'),
  entregado('entregado', 'Entregado', '#16A34A'),
  conProblema('con_problema', 'Con problema', '#DC2626');

  final String codigo;
  final String nombre;
  final String color;

  const EtapaPedido(this.codigo, this.nombre, this.color);

  /// Filtro aparte: de cualquier etapa sin terminar, con la fecha pasada.
  static const atrasados = 'atrasados';

  static bool es(String codigo) =>
      codigo == atrasados || values.any((e) => e.codigo == codigo);
}
