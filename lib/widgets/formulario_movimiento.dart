import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/movimiento.dart';
import '../utils/formatters.dart';

class FormularioMovimiento extends StatefulWidget {
  final TipoMovimiento tipoInicial;
  final Movimiento? movimientoInicial;
  final DateTime mesReferencia;
  final double? ultimaCotizacionUSD;
  final ValueChanged<Movimiento> onGuardar;
  final VoidCallback? onEliminar;

  const FormularioMovimiento({
    super.key,
    required this.tipoInicial,
    required this.mesReferencia,
    required this.onGuardar,
    this.movimientoInicial,
    this.ultimaCotizacionUSD,
    this.onEliminar,
  });

  @override
  State<FormularioMovimiento> createState() => _FormularioMovimientoState();
}

class _FormularioMovimientoState extends State<FormularioMovimiento> {
  final _formKey = GlobalKey<FormState>();
  final _montoController = TextEditingController();
  final _cotizacionController = TextEditingController();
  final _descripcionController = TextEditingController();
  final _categoriaCustomController = TextEditingController();

  late TipoMovimiento _tipo;
  late Moneda _moneda;
  late String _categoria;
  late MedioPago _medioPago;
  late DateTime _fecha;

  static const _categoriasIngreso = ['Sueldo', 'Extra', 'Reintegro', 'Otro'];
  static const _categoriasGasto = [
    'Comida',
    'Supermercado',
    'Auto / Nafta',
    'Servicios',
    'Salidas',
    'Otro',
  ];

  bool get _esEdicion => widget.movimientoInicial != null;

  List<String> get _categoriasActuales =>
      _tipo == TipoMovimiento.ingreso ? _categoriasIngreso : _categoriasGasto;

  double? get _equivalenteARS {
    if (_moneda != Moneda.usd) return null;
    final monto = double.tryParse(
      _montoController.text.trim().replaceAll(',', '.'),
    );
    final cot = double.tryParse(
      _cotizacionController.text.trim().replaceAll(',', '.'),
    );
    if (monto == null || cot == null || monto <= 0 || cot <= 0) return null;
    return monto * cot;
  }

  @override
  void initState() {
    super.initState();
    final mov = widget.movimientoInicial;
    if (mov != null) {
      _tipo = mov.tipo;
      _moneda = mov.moneda;
      // Si la categoría guardada no está en las predeterminadas, es personalizada
      if (_categoriasActuales.contains(mov.categoria)) {
        _categoria = mov.categoria;
      } else {
        _categoria = 'Otro';
        _categoriaCustomController.text = mov.categoria;
      }
      _medioPago = mov.medioPago ?? MedioPago.transferencia;
      _fecha = mov.fecha;
      _montoController.text = mov.monto
          .toStringAsFixed(2)
          .replaceAll(RegExp(r'\.00$'), '');
      if (mov.moneda == Moneda.usd) {
        _cotizacionController.text = mov.cotizacionUSD
            .toStringAsFixed(2)
            .replaceAll(RegExp(r'\.00$'), '');
      } else if (widget.ultimaCotizacionUSD != null) {
        _cotizacionController.text = widget.ultimaCotizacionUSD!
            .toStringAsFixed(2)
            .replaceAll(RegExp(r'\.00$'), '');
      }
      _descripcionController.text = mov.descripcion;
    } else {
      _tipo = widget.tipoInicial;
      _moneda = Moneda.ars;
      _categoria = _categoriasActuales.first;
      _medioPago = MedioPago.transferencia;
      if (widget.ultimaCotizacionUSD != null) {
        _cotizacionController.text = widget.ultimaCotizacionUSD!
            .toStringAsFixed(2)
            .replaceAll(RegExp(r'\.00$'), '');
      }
      final ahora = DateTime.now();
      if (widget.mesReferencia.year == ahora.year &&
          widget.mesReferencia.month == ahora.month) {
        _fecha = ahora;
      } else {
        _fecha = DateTime(
          widget.mesReferencia.year,
          widget.mesReferencia.month,
          1,
          ahora.hour,
          ahora.minute,
        );
      }
    }

    _montoController.addListener(() => setState(() {}));
    _cotizacionController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _montoController.dispose();
    _cotizacionController.dispose();
    _descripcionController.dispose();
    _categoriaCustomController.dispose();
    super.dispose();
  }

  void _cambiarTipo(TipoMovimiento nuevoTipo) {
    setState(() {
      _tipo = nuevoTipo;
      if (!_categoriasActuales.contains(_categoria)) {
        _categoria = _categoriasActuales.first;
      }
    });
  }

  Future<void> _seleccionarFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (elegida != null) {
      setState(() {
        _fecha = DateTime(
          elegida.year,
          elegida.month,
          elegida.day,
          _fecha.hour,
          _fecha.minute,
        );
      });
    }
  }

  Future<void> _confirmarEliminacion() async {
    final mov = widget.movimientoInicial;
    if (mov == null || widget.onEliminar == null) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar movimiento?'),
        content: Text('Se va a borrar "${mov.descripcion}".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar == true && mounted) {
      Navigator.pop(context);
      widget.onEliminar!();
    }
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;

    final monto = double.parse(
      _montoController.text.trim().replaceAll(',', '.'),
    );
    final cotizacion = _moneda == Moneda.usd
        ? double.parse(_cotizacionController.text.trim().replaceAll(',', '.'))
        : 1.0;

    final categoriaCustom = _categoriaCustomController.text.trim();
    final categoriaFinal = _categoria == 'Otro' && categoriaCustom.isNotEmpty
        ? categoriaCustom
        : _categoria;

    final descripcion = _descripcionController.text.trim().isEmpty
        ? categoriaFinal
        : _descripcionController.text.trim();

    widget.onGuardar(
      Movimiento(
        id:
            widget.movimientoInicial?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        tipo: _tipo,
        moneda: _moneda,
        monto: monto,
        cotizacionUSD: cotizacion,
        descripcion: descripcion,
        categoria: categoriaFinal,
        medioPago: _tipo == TipoMovimiento.gasto ? _medioPago : null,
        fecha: _fecha,
      ),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final paddingTeclado = MediaQuery.of(context).viewInsets.bottom;
    final colors = Theme.of(context).colorScheme;
    final eqARS = _equivalenteARS;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, paddingTeclado + 20),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _esEdicion
                    ? 'Editar movimiento'
                    : (_tipo == TipoMovimiento.ingreso
                          ? 'Cargar ingreso'
                          : 'Cargar gasto'),
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              SegmentedButton<TipoMovimiento>(
                segments: const [
                  ButtonSegment(
                    value: TipoMovimiento.gasto,
                    label: Text('Gasto'),
                    icon: Icon(Icons.remove_circle_outline),
                  ),
                  ButtonSegment(
                    value: TipoMovimiento.ingreso,
                    label: Text('Ingreso'),
                    icon: Icon(Icons.add_circle_outline),
                  ),
                ],
                selected: {_tipo},
                onSelectionChanged: (sel) => _cambiarTipo(sel.first),
              ),
              const SizedBox(height: 12),
              SegmentedButton<Moneda>(
                segments: const [
                  ButtonSegment(value: Moneda.ars, label: Text('Pesos (ARS)')),
                  ButtonSegment(
                    value: Moneda.usd,
                    label: Text('Dólares (USD)'),
                  ),
                ],
                selected: {_moneda},
                onSelectionChanged: (sel) =>
                    setState(() => _moneda = sel.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _montoController,
                autofocus: !_esEdicion,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: InputDecoration(
                  labelText: _moneda == Moneda.usd
                      ? 'Monto (USD)'
                      : 'Monto (ARS)',
                  prefixText: _moneda == Moneda.usd ? 'US\$ ' : '\$ ',
                  border: const OutlineInputBorder(),
                ),
                validator: (valor) {
                  if (valor == null || valor.trim().isEmpty) {
                    return 'Ingresá un monto';
                  }
                  final num = double.tryParse(
                    valor.trim().replaceAll(',', '.'),
                  );
                  if (num == null || num <= 0) {
                    return 'Ingresá un número mayor a 0';
                  }
                  return null;
                },
              ),
              if (_moneda == Moneda.usd) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cotizacionController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Cotización (cuántos ARS = 1 USD)',
                    prefixText: '\$ ',
                    hintText: 'Ej: 1500',
                    border: OutlineInputBorder(),
                  ),
                  validator: (valor) {
                    if (_moneda != Moneda.usd) return null;
                    if (valor == null || valor.trim().isEmpty) {
                      return 'Ingresá la cotización del dólar';
                    }
                    final num = double.tryParse(
                      valor.trim().replaceAll(',', '.'),
                    );
                    if (num == null || num <= 0) {
                      return 'Ingresá una cotización mayor a 0';
                    }
                    return null;
                  },
                ),
                if (eqARS != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Equivale a ${formatearARS(eqARS)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _descripcionController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: 'Descripción (opcional)',
                  hintText: _tipo == TipoMovimiento.ingreso
                      ? 'Ej: Sueldo diciembre'
                      : 'Ej: Compra en el súper',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _seleccionarFecha,
                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                label: Text('Fecha: ${formatearSoloFecha(_fecha)}'),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Categoría',
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _categoriasActuales.map((cat) {
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _categoria == cat,
                    onSelected: (_) => setState(() => _categoria = cat),
                  );
                }).toList(),
              ),
              if (_categoria == 'Otro') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _categoriaCustomController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la categoría (opcional)',
                    hintText: 'Ej: Educación, Gimnasio, Salud',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              if (_tipo == TipoMovimiento.gasto) ...[
                const SizedBox(height: 14),
                Text(
                  'Medio de pago',
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: MedioPago.values.map((mp) {
                    return ChoiceChip(
                      label: Text(mp.etiqueta),
                      selected: _medioPago == mp,
                      onSelected: (_) => setState(() => _medioPago = mp),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _guardar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _esEdicion
                        ? 'Guardar cambios'
                        : (_tipo == TipoMovimiento.ingreso
                              ? 'Guardar ingreso'
                              : 'Guardar gasto'),
                  ),
                ),
              ),
              if (_esEdicion && widget.onEliminar != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _confirmarEliminacion,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent.shade200,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Eliminar movimiento'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
