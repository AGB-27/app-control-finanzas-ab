const List<String> _nombresMeses = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
];

String formatearMesAnio(DateTime fecha) {
  return '${_nombresMeses[fecha.month - 1]} ${fecha.year}';
}

String _formatearNumero(double valor) {
  final absValor = valor.abs();
  final partes = absValor.toStringAsFixed(2).split('.');
  final parteEntera = partes[0];
  final parteDecimal = partes[1];

  final buffer = StringBuffer();
  for (int i = 0; i < parteEntera.length; i++) {
    final posDesdeDerecha = parteEntera.length - i;
    buffer.write(parteEntera[i]);
    if (posDesdeDerecha > 1 && posDesdeDerecha % 3 == 1) {
      buffer.write('.');
    }
  }

  return '$buffer,$parteDecimal';
}

String formatearARS(double valor) {
  final signo = valor < 0 ? '-' : '';
  return '$signo\$ ${_formatearNumero(valor)}';
}

String formatearUSD(double valor) {
  final signo = valor < 0 ? '-' : '';
  return '${signo}US\$ ${_formatearNumero(valor)}';
}

String formatearFechaCorta(DateTime fecha) {
  final dia = fecha.day.toString().padLeft(2, '0');
  final mes = fecha.month.toString().padLeft(2, '0');
  final hora = fecha.hour.toString().padLeft(2, '0');
  final min = fecha.minute.toString().padLeft(2, '0');
  return '$dia/$mes · $hora:$min';
}

String formatearSoloFecha(DateTime fecha) {
  final dia = fecha.day.toString().padLeft(2, '0');
  final mes = fecha.month.toString().padLeft(2, '0');
  return '$dia/$mes/${fecha.year}';
}
