import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const FinanSmartApp());
}

class FinanSmartApp extends StatefulWidget {
  const FinanSmartApp({super.key});

  @override
  State<FinanSmartApp> createState() => _FinanSmartAppState();
}

class _FinanSmartAppState extends State<FinanSmartApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _alternarTema() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinanSmart UTS',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B5E20),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4CAF50),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: HomeScreen(
        esOscuro: _themeMode == ThemeMode.dark,
        onToggleTema: _alternarTema,
      ),
    );
  }
}

// ==========================================
// 1. MODELO DE DATOS
// ==========================================
class Gasto {
  final String id;
  final String descripcion;
  final double monto;
  final String categoria;
  final DateTime fecha;

  Gasto({
    required this.id,
    required this.descripcion,
    required this.monto,
    required this.categoria,
    required this.fecha,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'descripcion': descripcion,
        'monto': monto,
        'categoria': categoria,
        'fecha': fecha.toIso8601String(),
      };

  factory Gasto.fromJson(Map<String, dynamic> json) => Gasto(
        id: json['id'],
        descripcion: json['descripcion'],
        monto: (json['monto'] as num).toDouble(),
        categoria: json['categoria'],
        fecha: DateTime.parse(json['fecha']),
      );
}

// ==========================================
// 2. PANTALLA PRINCIPAL Y LÓGICA
// ==========================================
class HomeScreen extends StatefulWidget {
  final bool esOscuro;
  final VoidCallback onToggleTema;

  const HomeScreen({
    super.key,
    required this.esOscuro,
    required this.onToggleTema,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _indiceActual = 0;

  // Configuración financiera
  double _salario = 1300000;
  double _metaAhorro = 200000;
  String _periodoSeleccionado =
      'Mensual'; // 'Mensual', 'Quincena 1', 'Quincena 2'
  double _porcentajeAlerta = 80.0;
  List<Gasto> _gastos = [];

  // Filtros de historial
  String _busqueda = '';
  String _filtroCategoria = 'Todas';

  // Variables módulo IA y Simulador
  String _recomendacionIA =
      'Presiona "Analizar mis finanzas con IA" para obtener un diagnóstico detallado de tus hábitos de consumo y ahorro.';
  bool _cargandoIA = false;
  final TextEditingController _simuladorMontoCtrl = TextEditingController();
  final TextEditingController _simuladorDescCtrl = TextEditingController();
  String _resultadoSimulador = '';

  // Opcional: API Key de Google AI Studio (si está vacía, usa el motor local)
  final String _geminiApiKey = '';

  final List<String> _categorias = [
    'Alimentación',
    'Transporte',
    'Servicios',
    'Educación',
    'Ocio',
    'Otros',
  ];

  final Map<String, Color> _coloresCategoria = {
    'Alimentación': const Color(0xFFE53935),
    'Transporte': const Color(0xFF1E88E5),
    'Servicios': const Color(0xFFFB8C00),
    'Educación': const Color(0xFF8E24AA),
    'Ocio': const Color(0xFF00ACC1),
    'Otros': const Color(0xFF757575),
  };

  @override
  void initState() {
    super.initState();
    _cargarDatosLocales();
  }

  // Persistencia local con SharedPreferences
  Future<void> _cargarDatosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _salario = prefs.getDouble('salario') ?? 1300000;
      _metaAhorro = prefs.getDouble('metaAhorro') ?? 200000;
      _periodoSeleccionado = prefs.getString('periodo') ?? 'Mensual';
      _porcentajeAlerta = prefs.getDouble('alerta') ?? 80.0;

      final String? gastosJson = prefs.getString('gastos');
      if (gastosJson != null) {
        final List<dynamic> listaDecodificada = jsonDecode(gastosJson);
        _gastos = listaDecodificada.map((e) => Gasto.fromJson(e)).toList();
      }
    });
  }

  Future<void> _guardarDatosLocales() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('salario', _salario);
    await prefs.setDouble('metaAhorro', _metaAhorro);
    await prefs.setString('periodo', _periodoSeleccionado);
    await prefs.setDouble('alerta', _porcentajeAlerta);
    await prefs.setString(
      'gastos',
      jsonEncode(_gastos.map((g) => g.toJson()).toList()),
    );
  }

  // Filtrado por periodo
  List<Gasto> get _gastosDelPeriodo {
    final ahora = DateTime.now();
    return _gastos.where((g) {
      final mismoMes =
          g.fecha.month == ahora.month && g.fecha.year == ahora.year;
      if (!mismoMes) return false;
      if (_periodoSeleccionado == 'Quincena 1') return g.fecha.day <= 15;
      if (_periodoSeleccionado == 'Quincena 2') return g.fecha.day > 15;
      return true;
    }).toList();
  }

  // Filtrado por búsqueda y categoría en la pantalla principal
  List<Gasto> get _gastosVisibles {
    return _gastosDelPeriodo.where((g) {
      final coincideCat =
          _filtroCategoria == 'Todas' || g.categoria == _filtroCategoria;
      final coincideTexto = _busqueda.isEmpty ||
          g.descripcion.toLowerCase().contains(_busqueda.toLowerCase());
      return coincideCat && coincideTexto;
    }).toList();
  }

  double get _ingresoPeriodo =>
      _periodoSeleccionado == 'Mensual' ? _salario : _salario / 2;

  double get _ahorroPeriodo =>
      _periodoSeleccionado == 'Mensual' ? _metaAhorro : _metaAhorro / 2;

  // Presupuesto gastable real tras descontar la meta de ahorro
  double get _presupuestoGastable => max(0, _ingresoPeriodo - _ahorroPeriodo);

  double get _totalGastado =>
      _gastosDelPeriodo.fold(0, (suma, item) => suma + item.monto);

  double get _balanceDisponible => _presupuestoGastable - _totalGastado;

  String _formatoMoneda(double valor) {
    final int entero = valor.round();
    final String str = entero.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${valor < 0 ? '-' : ''}\$${buffer.toString()}';
  }

  void _registrarGastoDirecto(String desc, double monto, String cat) {
    setState(() {
      _gastos.insert(
        0,
        Gasto(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          descripcion: desc,
          monto: monto,
          categoria: cat,
          fecha: DateTime.now(),
        ),
      );
    });
    _guardarDatosLocales();
    _verificarAlerta();
  }

  void _cargarDatosDemo() {
    final ahora = DateTime.now();
    setState(() {
      _gastos = [
        Gasto(
            id: '1',
            descripcion: 'Almuerzo ejecutivo',
            monto: 14000,
            categoria: 'Alimentación',
            fecha: ahora),
        Gasto(
            id: '2',
            descripcion: 'Pasaje Metrolínea',
            monto: 6400,
            categoria: 'Transporte',
            fecha: ahora),
        Gasto(
            id: '3',
            descripcion: 'Impresiones proyecto UTS',
            monto: 8500,
            categoria: 'Educación',
            fecha: ahora),
        Gasto(
            id: '4',
            descripcion: 'Plan datos móviles',
            monto: 45000,
            categoria: 'Servicios',
            fecha: DateTime(ahora.year, ahora.month, 5)),
        Gasto(
            id: '5',
            descripcion: 'Mercado quincenal',
            monto: 240000,
            categoria: 'Alimentación',
            fecha: DateTime(ahora.year, ahora.month, 4)),
        Gasto(
            id: '6',
            descripcion: 'Salida cine fin de semana',
            monto: 55000,
            categoria: 'Ocio',
            fecha: DateTime(ahora.year, ahora.month, 10)),
        Gasto(
            id: '7',
            descripcion: 'Recibo energía eléctrica',
            monto: 95000,
            categoria: 'Servicios',
            fecha: DateTime(ahora.year, ahora.month, 12)),
      ];
    });
    _guardarDatosLocales();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Datos de demostración cargados.')),
    );
  }

  // ==========================================
  // DIÁLOGO: REGISTRAR GASTO DIARIO
  // ==========================================
  void _mostrarDialogoNuevoGasto() {
    final descController = TextEditingController();
    final montoController = TextEditingController();
    String categoriaSel = _categorias.first;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: StatefulBuilder(
          builder: (context, setModalState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Registrar Gasto Diario',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                decoration: const InputDecoration(
                  labelText: 'Descripción (ej. Almuerzo, Bus, Copias)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: montoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Monto (\$)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: categoriaSel,
                decoration: const InputDecoration(
                  labelText: 'Categoría',
                  border: OutlineInputBorder(),
                ),
                items: _categorias
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) => setModalState(() => categoriaSel = val!),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  final monto = double.tryParse(montoController.text) ?? 0;
                  if (descController.text.isEmpty || monto <= 0) return;
                  _registrarGastoDirecto(
                      descController.text.trim(), monto, categoriaSel);
                  Navigator.pop(ctx);
                },
                icon: const Icon(Icons.save),
                label: const Text('Guardar Gasto'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _verificarAlerta() {
    if (_presupuestoGastable <= 0) return;
    final porcentajeUsado = (_totalGastado / _presupuestoGastable) * 100;
    if (porcentajeUsado >= _porcentajeAlerta) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade800,
          content: Text(
            '¡ALERTA DE GASTO! Has consumido el ${porcentajeUsado.toStringAsFixed(1)}% de tu presupuesto ($_periodoSeleccionado).',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // ==========================================
  // DIÁLOGO: CONFIGURACIÓN FINANCIERA
  // ==========================================
  void _mostrarDialogoConfiguracion() {
    final salarioCtrl =
        TextEditingController(text: _salario.toStringAsFixed(0));
    final ahorroCtrl =
        TextEditingController(text: _metaAhorro.toStringAsFixed(0));
    String periodoTemp = _periodoSeleccionado;
    double alertaTemp = _porcentajeAlerta;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Configuración Financiera'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: salarioCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Salario Mensual (\$)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ahorroCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Meta de Ahorro Mensual (\$)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Periodo de reporte:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                DropdownButton<String>(
                  value: periodoTemp,
                  isExpanded: true,
                  items: ['Mensual', 'Quincena 1', 'Quincena 2']
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (val) => setDialogState(() => periodoTemp = val!),
                ),
                const SizedBox(height: 12),
                Text(
                  'Alerta al alcanzar: ${alertaTemp.round()}% del presupuesto',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Slider(
                  value: alertaTemp,
                  min: 30,
                  max: 100,
                  divisions: 14,
                  label: '${alertaTemp.round()}%',
                  onChanged: (val) => setDialogState(() => alertaTemp = val),
                ),
                const Divider(),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _cargarDatosDemo();
                    },
                    icon: const Icon(Icons.dataset),
                    label: const Text('Cargar datos de prueba (Demo)'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                setState(() {
                  _salario = double.tryParse(salarioCtrl.text) ?? _salario;
                  _metaAhorro = double.tryParse(ahorroCtrl.text) ?? _metaAhorro;
                  _periodoSeleccionado = periodoTemp;
                  _porcentajeAlerta = alertaTemp;
                });
                _guardarDatosLocales();
                Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // MÓDULO IA + SIMULADOR "¿PUEDO COMPRARLO?"
  // ==========================================
  void _simularCompra() {
    final monto = double.tryParse(_simuladorMontoCtrl.text) ?? 0;
    final desc = _simuladorDescCtrl.text.trim().isEmpty
        ? 'esta compra'
        : _simuladorDescCtrl.text.trim();
    if (monto <= 0) return;

    final nuevoTotal = _totalGastado + monto;
    final nuevoPorcentaje = _presupuestoGastable > 0
        ? (nuevoTotal / _presupuestoGastable) * 100
        : 100.0;
    final saldoRestante = _presupuestoGastable - nuevoTotal;

    setState(() {
      if (saldoRestante < 0) {
        _resultadoSimulador =
            '❌ NO RECOMENDADO: Comprar "$desc" (${_formatoMoneda(monto)}) dejaría tu balance en negativo (${_formatoMoneda(saldoRestante)}) y comprometería tu meta de ahorro.';
      } else if (nuevoPorcentaje >= _porcentajeAlerta) {
        _resultadoSimulador =
            '⚠️ PRECAUCIÓN: Es viable, pero elevaría tu consumo al ${nuevoPorcentaje.toStringAsFixed(1)}%, activando tu alerta de gasto. Te quedarían ${_formatoMoneda(saldoRestante)}.';
      } else {
        _resultadoSimulador =
            '✅ VIABLE: Puedes realizar "$desc" sin superar tu límite de alerta. Tu consumo subiría a ${nuevoPorcentaje.toStringAsFixed(1)}% y mantendrías ${_formatoMoneda(saldoRestante)} disponibles.';
      }
    });
  }

  Future<void> _generarRecomendacionesIA() async {
    if (_gastosDelPeriodo.isEmpty) {
      setState(() {
        _recomendacionIA =
            'Registra al menos un gasto en el periodo actual para que la IA analice tus hábitos de consumo.';
      });
      return;
    }

    setState(() => _cargandoIA = true);

    final Map<String, double> porCategoria = {};
    for (var g in _gastosDelPeriodo) {
      porCategoria[g.categoria] = (porCategoria[g.categoria] ?? 0) + g.monto;
    }

    final resumenTexto = porCategoria.entries
        .map((e) => '${e.key}: ${_formatoMoneda(e.value)}')
        .join(', ');

    if (_geminiApiKey.isNotEmpty) {
      try {
        final url = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_geminiApiKey');
        final prompt =
            'Actúa como asesor financiero personal. Periodo: $_periodoSeleccionado. Presupuesto gastable: ${_formatoMoneda(_presupuestoGastable)}. Meta ahorro: ${_formatoMoneda(_ahorroPeriodo)}. Total gastado: ${_formatoMoneda(_totalGastado)}. Desglose: $resumenTexto. Dame 3 recomendaciones breves y prácticas en español.';

        final response = await http.post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ]
          }),
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final textoIA = data['candidates'][0]['content']['parts'][0]['text'];
          setState(() {
            _recomendacionIA = textoIA;
            _cargandoIA = false;
          });
          return;
        }
      } catch (_) {}
    }

    await Future.delayed(const Duration(milliseconds: 600));
    final categoriaMayor =
        porCategoria.entries.reduce((a, b) => a.value > b.value ? a : b);
    final porcentajeMayor =
        (categoriaMayor.value / _totalGastado * 100).toStringAsFixed(1);
    final porcentajeTotal = _presupuestoGastable > 0
        ? (_totalGastado / _presupuestoGastable * 100).toStringAsFixed(1)
        : '100';

    setState(() {
      _recomendacionIA = '''
📊 DIAGNÓSTICO INTELIGENTE ($_periodoSeleccionado)

1. Mayor fuga de dinero (${categoriaMayor.key}):
Concentra el $porcentajeMayor% de tus egresos (${_formatoMoneda(categoriaMayor.value)}). Reducir un 15% este rubro liberaría ${_formatoMoneda(categoriaMayor.value * 0.15)} adicionales.

2. Protección de Meta de Ahorro (${_formatoMoneda(_ahorroPeriodo)}):
Has utilizado el $porcentajeTotal% de tu presupuesto libre. ${_balanceDisponible >= 0 ? 'Tu meta de ahorro está protegida y aún cuentas con ${_formatoMoneda(_balanceDisponible)} para el resto del corte.' : 'Has excedido tu presupuesto libre en ${_formatoMoneda(_balanceDisponible.abs())}, lo cual está consumiendo tu ahorro programado.'}

3. Recomendación de Hábito:
Utiliza los accesos rápidos para registrar gastos hormiga diarios; controlar pequeños consumos evita fugas de hasta el 12% del ingreso mensual.
''';
      _cargandoIA = false;
    });
  }

  // ==========================================
  // CONSTRUCCIÓN DE VISTAS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final porcentajeUsado = _presupuestoGastable > 0
        ? (_totalGastado / _presupuestoGastable).clamp(0.0, 1.0)
        : 1.0;
    final enAlerta = _presupuestoGastable > 0 &&
        (_totalGastado / _presupuestoGastable) * 100 >= _porcentajeAlerta;

    final List<Widget> vistas = [
      // --- VISTA 1: GASTOS DIARIOS Y BALANCE ---
      Column(
        children: [
          // Tarjeta Principal de Balance + Meta de Ahorro
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: enAlerta
                    ? [Colors.red.shade800, Colors.red.shade600]
                    : [const Color(0xFF1B5E20), const Color(0xFF388E3C)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Corte: $_periodoSeleccionado',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Meta Ahorro: ${_formatoMoneda(_ahorroPeriodo)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('Balance Disponible para Gastar',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
                Text(
                  _formatoMoneda(_balanceDisponible),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: porcentajeUsado,
                  backgroundColor: Colors.white24,
                  color:
                      enAlerta ? Colors.amberAccent : Colors.lightGreenAccent,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Gastado: ${_formatoMoneda(_totalGastado)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13)),
                    Text(
                        'Tope (${_porcentajeAlerta.round()}%): ${_formatoMoneda(_presupuestoGastable)}',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ],
            ),
          ),

          // Accesos Rápidos de 1 Toque
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text('Rápido: ',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ActionChip(
                    avatar: const Icon(Icons.directions_bus, size: 16),
                    label: const Text('Bus \$3.200'),
                    onPressed: () => _registrarGastoDirecto(
                        'Pasaje Bus', 3200, 'Transporte'),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(Icons.restaurant, size: 16),
                    label: const Text('Almuerzo \$12.000'),
                    onPressed: () => _registrarGastoDirecto(
                        'Almuerzo del día', 12000, 'Alimentación'),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(Icons.local_cafe, size: 16),
                    label: const Text('Café \$3.000'),
                    onPressed: () => _registrarGastoDirecto(
                        'Café / Refrigerio', 3000, 'Alimentación'),
                  ),
                  const SizedBox(width: 6),
                  ActionChip(
                    avatar: const Icon(Icons.print, size: 16),
                    label: const Text('Copias \$2.000'),
                    onPressed: () => _registrarGastoDirecto(
                        'Copias / Impresión', 2000, 'Educación'),
                  ),
                ],
              ),
            ),
          ),

          // Buscador y Filtro por Categoría
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: TextField(
                      onChanged: (val) => setState(() => _busqueda = val),
                      decoration: InputDecoration(
                        hintText: 'Buscar gasto...',
                        prefixIcon: const Icon(Icons.search, size: 18),
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _filtroCategoria,
                  items: ['Todas', ..._categorias]
                      .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text(c, style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (val) => setState(() => _filtroCategoria = val!),
                ),
              ],
            ),
          ),

          // Lista de movimientos
          Expanded(
            child: _gastosVisibles.isEmpty
                ? const Center(
                    child: Text('No hay gastos registrados con este filtro.'),
                  )
                : ListView.builder(
                    itemCount: _gastosVisibles.length,
                    itemBuilder: (ctx, i) {
                      final g = _gastosVisibles[i];
                      final colorCat =
                          _coloresCategoria[g.categoria] ?? Colors.green;
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          backgroundColor: colorCat.withOpacity(0.15),
                          child: Text(g.categoria[0],
                              style: TextStyle(
                                  color: colorCat,
                                  fontWeight: FontWeight.bold)),
                        ),
                        title: Text(g.descripcion,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            '${g.categoria} • ${g.fecha.day}/${g.fecha.month}/${g.fecha.year}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '-${_formatoMoneda(g.monto)}',
                              style: const TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 19),
                              onPressed: () {
                                setState(() => _gastos
                                    .removeWhere((item) => item.id == g.id));
                                _guardarDatosLocales();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),

      // --- VISTA 2: REPORTES Y GRÁFICO CIRCULAR ---
      _construirVistaReportes(),

      // --- VISTA 3: APRENDIZAJE IA Y SIMULADOR ---
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Simulador "¿Puedo comprarlo?"',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _simuladorDescCtrl,
                            decoration: const InputDecoration(
                              labelText: '¿Qué deseas comprar?',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _simuladorMontoCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Valor (\$)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _simularCompra,
                        icon: const Icon(Icons.calculate),
                        label: const Text('Evaluar Impacto en mi Balance'),
                      ),
                    ),
                    if (_resultadoSimulador.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        _resultadoSimulador,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ]
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Asesor Financiero con IA',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _cargandoIA ? null : _generarRecomendacionesIA,
              icon: const Icon(Icons.auto_awesome),
              label: Text(_cargandoIA
                  ? 'Analizando patrones...'
                  : 'Analizar mis finanzas con IA'),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _recomendacionIA,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('FinanSmart'),
        actions: [
          IconButton(
            icon: Icon(widget.esOscuro ? Icons.light_mode : Icons.dark_mode),
            tooltip: 'Cambiar Tema',
            onPressed: widget.onToggleTema,
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Configurar Salario y Ahorro',
            onPressed: _mostrarDialogoConfiguracion,
          ),
        ],
      ),
      body: vistas[_indiceActual],
      floatingActionButton: _indiceActual == 0
          ? FloatingActionButton.extended(
              onPressed: _mostrarDialogoNuevoGasto,
              icon: const Icon(Icons.add),
              label: const Text('Nuevo Gasto'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indiceActual,
        onDestinationSelected: (idx) => setState(() => _indiceActual = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wallet), label: 'Gastos'),
          NavigationDestination(icon: Icon(Icons.pie_chart), label: 'Reportes'),
          NavigationDestination(
              icon: Icon(Icons.psychology), label: 'Aprendizaje IA'),
        ],
      ),
    );
  }

  // ==========================================
  // VISTA DE REPORTES + GRÁFICO CIRCULAR NATIVO
  // ==========================================
  Widget _construirVistaReportes() {
    final Map<String, double> totalesCategoria = {};
    for (var g in _gastosDelPeriodo) {
      totalesCategoria[g.categoria] =
          (totalesCategoria[g.categoria] ?? 0) + g.monto;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Reporte del Periodo',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              DropdownButton<String>(
                value: _periodoSeleccionado,
                items: ['Mensual', 'Quincena 1', 'Quincena 2']
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (val) {
                  setState(() => _periodoSeleccionado = val!);
                  _guardarDatosLocales();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _filaResumen('Ingreso ($_periodoSeleccionado):',
                      _formatoMoneda(_ingresoPeriodo), Colors.blue.shade700),
                  const Divider(),
                  _filaResumen('Meta de Ahorro Reservada:',
                      _formatoMoneda(_ahorroPeriodo), Colors.teal),
                  const Divider(),
                  _filaResumen('Total Egresos:', _formatoMoneda(_totalGastado),
                      Colors.red),
                  const Divider(),
                  _filaResumen(
                      'Balance Neto Disponible:',
                      _formatoMoneda(_balanceDisponible),
                      _balanceDisponible >= 0
                          ? Colors.green.shade800
                          : Colors.red),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Distribución Gráfica por Categoría',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (totalesCategoria.isEmpty)
            const Text('Sin datos para graficar en este periodo.')
          else ...[
            SizedBox(
              height: 170,
              child: CustomPaint(
                painter: DonutChartPainter(
                  datos: totalesCategoria,
                  colores: _coloresCategoria,
                  total: _totalGastado,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Total Gastos',
                          style: TextStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        _formatoMoneda(_totalGastado),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ...totalesCategoria.entries.map((entry) {
              final porcentaje =
                  _totalGastado > 0 ? entry.value / _totalGastado : 0.0;
              final color = _coloresCategoria[entry.key] ?? Colors.green;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                    color: color, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Text(entry.key,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                        Text(
                            '${_formatoMoneda(entry.value)} (${(porcentaje * 100).toStringAsFixed(1)}%)'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: porcentaje,
                      color: color,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () {
              final reporteTexto = StringBuffer()
                ..writeln('=== REPORTE FINANSMART ($_periodoSeleccionado) ===')
                ..writeln('Ingreso Base: ${_formatoMoneda(_ingresoPeriodo)}')
                ..writeln('Meta Ahorro: ${_formatoMoneda(_ahorroPeriodo)}')
                ..writeln('Total Gastado: ${_formatoMoneda(_totalGastado)}')
                ..writeln(
                    'Balance Disponible: ${_formatoMoneda(_balanceDisponible)}')
                ..writeln('\n--- DETALLE DE GASTOS ---');
              for (var g in _gastosDelPeriodo) {
                reporteTexto.writeln(
                    '• ${g.fecha.day}/${g.fecha.month} | ${g.categoria} | ${g.descripcion}: ${_formatoMoneda(g.monto)}');
              }

              Clipboard.setData(ClipboardData(text: reporteTexto.toString()));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                      'Reporte copiado al portapapeles. Listo para pegar en Excel o WhatsApp.'),
                ),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copiar Reporte del Periodo (CSV / Texto)'),
          ),
        ],
      ),
    );
  }

  Widget _filaResumen(String titulo, String valor, Color colorValor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(titulo, style: const TextStyle(fontSize: 14)),
        Text(valor,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.bold, color: colorValor)),
      ],
    );
  }
}

// ==========================================
// 3. PINTOR PERSONALIZADO: GRÁFICO CIRCULAR
// ==========================================
class DonutChartPainter extends CustomPainter {
  final Map<String, double> datos;
  final Map<String, Color> colores;
  final double total;

  DonutChartPainter({
    required this.datos,
    required this.colores,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 10;
    const strokeWidth = 26.0;

    double startAngle = -pi / 2;

    datos.forEach((categoria, valor) {
      final sweepAngle = (valor / total) * 2 * pi;
      final paint = Paint()
        ..color = colores[categoria] ?? Colors.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
      startAngle += sweepAngle;
    });
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
