import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'database_helper.dart';
import 'dart:typed_data';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PanaderiaApp());
}

class PanColors {
  static const ocre = Color(0xFFE2B37E);
  static const dorado = Color(0xFFF3E5AB);
  static const cafe = Color(0xFFD7B19D);
  static const fondo = Color(0xFFFFF9F0);
  static const texto = Color(0xFF5D4037);
}

class PanaderiaApp extends StatelessWidget {
  const PanaderiaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(scaffoldBackgroundColor: PanColors.fondo),
      home: const VentanaPrincipal(),
    );
  }
}

class VentanaPrincipal extends StatefulWidget {
  const VentanaPrincipal({super.key});
  @override
  State<VentanaPrincipal> createState() => _VentanaPrincipalState();
}

class _VentanaPrincipalState extends State<VentanaPrincipal> {
  int indiceVentana = 0;
  List<Map<String, dynamic>> carrito = [];
  List<Map<String, dynamic>> misProductos = [];
  List<Map<String, dynamic>> listaCategorias = [];
  List<String> nombresCategorias = ["Todos", "⭐ Top 10"];
  List<Map<String, dynamic>> historialVentas = [];
  List<Map<String, dynamic>> historialFiltrado = [];
  List<String> top10Nombres = [];

  double ventaDiariaTotal = 0.0;
  String catSelVentas = "Todos";
  String catSelInventario = "Todos";
  String catSelGestion = "Todos";
  String filtroTiempo = "HOY";
  String busquedaInventario = "";

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final db = await DatabaseHelper.instance.database;
    final prods = await db.query('productos');
    final vtas = await db.query('ventas');
    final cats = await db.query('categorias');

    setState(() {
      misProductos = prods;
      historialVentas = vtas;
      listaCategorias = cats;
      nombresCategorias = [
        "Todos",
        "⭐ Top 10",
        ...cats.map((c) => c['nombre'].toString()),
      ];
      _calcularTop10(vtas);
      _aplicarFiltroTiempo(filtroTiempo);
      _calcularTotalHoy(vtas);
    });
  }

  void _calcularTop10(List<Map<String, dynamic>> vtas) {
    Map<String, double> ranking = {};
    for (var v in vtas) {
      v['detalle'].split("\n").forEach((linea) {
        if (linea.contains(" x")) {
          var partes = linea.split(" x");
          String nombre = partes[0];
          double cant =
              double.tryParse(partes[1].split(" ")[0].replaceAll("x", "")) ?? 0;
          ranking[nombre] = (ranking[nombre] ?? 0) + cant;
        }
      });
    }
    var listaOrdenada = ranking.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    top10Nombres = listaOrdenada.take(10).map((e) => e.key).toList();
  }

  void _calcularTotalHoy(List<Map<String, dynamic>> vtas) {
    String hoy = DateFormat('dd-MM-yyyy').format(DateTime.now());
    ventaDiariaTotal = vtas
        .where((v) => v['fecha'].toString().startsWith(hoy))
        .fold(
          0.0,
          (sum, item) =>
              sum + (double.tryParse(item['total'].toString()) ?? 0.0),
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: PanColors.ocre,
        title: const Text(
          "PANADERÍA POS",
          style: TextStyle(color: PanColors.texto, fontWeight: FontWeight.bold),
        ),
        actions: [
          _indicadorVentaHoy(),
          _botonNav(Icons.receipt_long, 1),
          _botonNav(Icons.inventory_2, 5),
          _botonNav(Icons.analytics, 3),
          _botonNav(Icons.settings, 2),
          const SizedBox(width: 10),
        ],
      ),
      body: _cuerpoSeleccionado(),
    );
  }

  Widget _botonNav(IconData icon, int index) => IconButton(
    icon: Icon(
      icon,
      color: indiceVentana == index ? Colors.white : PanColors.texto,
    ),
    onPressed: () => setState(() => indiceVentana = index),
  );

  Widget _indicadorVentaHoy() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    margin: const EdgeInsets.only(right: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      "Hoy: \$${ventaDiariaTotal.toStringAsFixed(0)}",
      style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
    ),
  );

  Widget _cuerpoSeleccionado() {
    switch (indiceVentana) {
      case 1:
        return _ventanaReportes();
      case 2:
        return _ventanaGestion();
      case 3:
        return _ventanaEstadisticas();
      case 5:
        return _ventanaInventario();
      default:
        return _ventanaVentas();
    }
  }

  // --- VENTANA VENTAS ---
  Widget _ventanaVentas() {
    double total = carrito.fold(0, (sum, item) => sum + item['subtotal']);
    double iva = total * 0.19;
    return Row(
      children: [
        Expanded(
          child: Column(
            children: [
              _barraCategorias(
                (val) => setState(() => catSelVentas = val),
                catSelVentas,
              ),
              Expanded(child: _gridVentas()),
            ],
          ),
        ),
        _panelCarrito(total, iva),
      ],
    );
  }

  Widget _panelCarrito(double total, double iva) {
    return Container(
      width: 350,
      color: Colors.white,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              "DETALLE DE VENTA",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: carrito.length,
              itemBuilder: (c, i) => ListTile(
                title: Text(carrito[i]['nombre']),
                subtitle: Text(
                  "${carrito[i]['cantidad'].toStringAsFixed(0)} ${carrito[i]['es_por_kilo'] == 1 ? 'gr' : 'unid'} - \$${carrito[i]['subtotal'].toStringAsFixed(0)}",
                ),
                trailing: carrito[i]['es_por_kilo'] == 0
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.remove_circle_outline,
                              color: Colors.red,
                            ),
                            onPressed: () => setState(() {
                              if (carrito[i]['cantidad'] > 1) {
                                carrito[i]['cantidad']--;
                                carrito[i]['subtotal'] -= carrito[i]['precio'];
                              } else {
                                carrito.removeAt(i);
                              }
                            }),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.add_circle_outline,
                              color: Colors.green,
                            ),
                            onPressed: () => setState(() {
                              carrito[i]['cantidad']++;
                              carrito[i]['subtotal'] += carrito[i]['precio'];
                            }),
                          ),
                        ],
                      )
                    : IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => setState(() => carrito.removeAt(i)),
                      ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(15),
            color: Colors.grey[100],
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("IVA (19%):"),
                    Text("\$${iva.toStringAsFixed(0)}"),
                  ],
                ),
                Text(
                  "TOTAL: \$${total.toStringAsFixed(0)}",
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 55,
                        child: ElevatedButton(
                          onPressed: () => setState(() => carrito.clear()),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                          ),
                          child: const Text(
                            "CANCELAR",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 55,
                        child: ElevatedButton(
                          onPressed: total == 0 ? null : () => _cobrar(total),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                          ),
                          child: const Text(
                            "COBRAR",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- VENTANA ESTADÍSTICAS ---
  Widget _ventanaEstadisticas() {
    Map<String, double> rankingCant = {};
    Map<String, double> rankingDinero = {};
    for (var v in historialFiltrado) {
      v['detalle'].split("\n").forEach((linea) {
        if (linea.contains(" x")) {
          var partes = linea.split(" x");
          String nombre = partes[0];
          double cant =
              double.tryParse(partes[1].split(" ")[0].replaceAll("x", "")) ?? 0;
          var prod = misProductos.firstWhere(
            (p) => p['nombre'] == nombre,
            orElse: () => {},
          );
          if (prod.isNotEmpty) {
            double precio = double.tryParse(prod['precio'].toString()) ?? 0;
            rankingCant[nombre] = (rankingCant[nombre] ?? 0) + cant;
            rankingDinero[nombre] =
                (rankingDinero[nombre] ?? 0) +
                (cant * (prod['es_por_kilo'] == 1 ? precio / 1000 : precio));
          }
        }
      });
    }
    var listaRanking = rankingCant.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    var top10List = listaRanking.take(10).toList();

    return Column(
      children: [
        _cabeceraSeccion("TOP 10 PRODUCTOS MÁS VENDIDOS"),
        _barraFiltrosTiempo(),
        Expanded(
          child: ListView.builder(
            itemCount: top10List.length,
            itemBuilder: (c, i) {
              String nombre = top10List[i].key;
              var prod = misProductos.firstWhere((p) => p['nombre'] == nombre);
              String unidad = prod['es_por_kilo'] == 1 ? "gr" : "unid";
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: i < 3 ? Colors.orange : PanColors.ocre,
                  child: Text(
                    "${i + 1}",
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                title: Text(
                  nombre,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  "Precio: \$${prod['precio']} | Total: \$${(rankingDinero[nombre] ?? 0).toStringAsFixed(0)}",
                ),
                trailing: Text(
                  "${top10List[i].value.toStringAsFixed(0)} $unidad",
                  style: const TextStyle(
                    color: Colors.blueGrey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- VENTANA INVENTARIO ---
  Widget _ventanaInventario() {
    var lista = misProductos
        .where(
          (p) =>
              (catSelInventario == "Todos" ||
                  p['categoria'] == catSelInventario) &&
              p['nombre'].toLowerCase().contains(
                busquedaInventario.toLowerCase(),
              ),
        )
        .toList();
    return Column(
      children: [
        _cabeceraSeccion("CONTROL DE STOCK"),
        _barraCategorias(
          (val) => setState(() => catSelInventario = val),
          catSelInventario,
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            onChanged: (v) => setState(() => busquedaInventario = v),
            decoration: const InputDecoration(
              labelText: "Buscar por nombre...",
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: lista.length,
            itemBuilder: (c, i) => ListTile(
              title: Text(lista[i]['nombre']),
              subtitle: Text(
                "Stock: ${(double.tryParse(lista[i]['stock'].toString()) ?? 0).toStringAsFixed(0)} ${lista[i]['es_por_kilo'] == 1 ? 'gr' : 'unid'} | ${lista[i]['categoria']}",
              ),
              trailing: ElevatedButton(
                onPressed: () => _modalCalculadoraStock(lista[i]),
                child: const Text("AJUSTAR"),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- VENTANA GESTIÓN ---
  Widget _ventanaGestion() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          _cabeceraSeccion("GESTIÓN DEL SISTEMA"),
          const TabBar(
            labelColor: Colors.brown,
            tabs: [
              Tab(text: "PRODUCTOS"),
              Tab(text: "CATEGORÍAS"),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _seccionGestionProductos(),
                _seccionGestionCategorias(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _seccionGestionProductos() {
    var lista = misProductos
        .where(
          (p) => catSelGestion == "Todos" || p['categoria'] == catSelGestion,
        )
        .toList();
    return Column(
      children: [
        _barraCategorias(
          (val) => setState(() => catSelGestion = val),
          catSelGestion,
        ),
        Expanded(
          child: ListView.builder(
            itemCount: lista.length,
            itemBuilder: (c, i) => ListTile(
              title: Text(lista[i]['nombre']),
              subtitle: Text(
                "\$${lista[i]['precio']} - ${lista[i]['categoria']}",
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () => _modalProducto(p: lista[i]),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _confirmarEliminarProducto(lista[i]),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: ElevatedButton(
            onPressed: () => _modalProducto(),
            child: const Text("AGREGAR PRODUCTO"),
          ),
        ),
      ],
    );
  }

  Widget _seccionGestionCategorias() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: listaCategorias.length,
            itemBuilder: (c, i) => ListTile(
              title: Text(listaCategorias[i]['nombre']),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.blue),
                    onPressed: () =>
                        _modalNuevaCategoria(cat: listaCategorias[i]),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _eliminarCategoria(listaCategorias[i]),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: ElevatedButton(
            onPressed: () => _modalNuevaCategoria(),
            child: const Text("NUEVA CATEGORÍA"),
          ),
        ),
      ],
    );
  }

  // --- COMPONENTES Y MODALES ---

  Widget _barraCategorias(Function(String) onSel, String actual) => Container(
    height: 55,
    color: Colors.white,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: nombresCategorias
          .map(
            (cat) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(cat),
                selected: actual == cat,
                onSelected: (s) => onSel(cat),
              ),
            ),
          )
          .toList(),
    ),
  );

  Widget _barraFiltrosTiempo() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      TextButton(
        onPressed: () => _aplicarFiltroTiempo("HOY"),
        child: Text(
          "DÍA",
          style: TextStyle(
            fontWeight: filtroTiempo == "HOY"
                ? FontWeight.bold
                : FontWeight.normal,
          ),
        ),
      ),
      TextButton(
        onPressed: () => _aplicarFiltroTiempo("MES"),
        child: Text(
          "MES",
          style: TextStyle(
            fontWeight: filtroTiempo == "MES"
                ? FontWeight.bold
                : FontWeight.normal,
          ),
        ),
      ),
      IconButton(
        icon: const Icon(Icons.calendar_month),
        onPressed: _seleccionarPeriodo,
      ),
    ],
  );

  void _aplicarFiltroTiempo(String tipo, {DateTimeRange? rango}) {
    DateTime ahora = DateTime.now();
    setState(() {
      filtroTiempo = tipo;
      if (tipo == "HOY") {
        String hoy = DateFormat('dd-MM-yyyy').format(ahora);
        historialFiltrado = historialVentas
            .where((v) => v['fecha'].toString().startsWith(hoy))
            .toList();
      } else if (tipo == "MES") {
        String mes = DateFormat('MM-yyyy').format(ahora);
        historialFiltrado = historialVentas
            .where((v) => v['fecha'].toString().contains(mes))
            .toList();
      } else if (tipo == "PERIODO" && rango != null) {
        historialFiltrado = historialVentas.where((v) {
          DateTime fv = DateFormat(
            'dd-MM-yyyy',
          ).parse(v['fecha'].toString().split(' ')[0]);
          return fv.isAfter(rango.start.subtract(const Duration(days: 1))) &&
              fv.isBefore(rango.end.add(const Duration(days: 1)));
        }).toList();
      }
    });
  }

  Future<void> _seleccionarPeriodo() async {
    DateTimeRange? p = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (p != null) _aplicarFiltroTiempo("PERIODO", rango: p);
  }

  Widget _cabeceraSeccion(String t) => Container(
    color: PanColors.cafe,
    padding: const EdgeInsets.all(8),
    child: Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => setState(() => indiceVentana = 0),
        ),
        Text(
          t,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );

  void _modalCalculadoraStock(Map<String, dynamic> p) {
    TextEditingController sc = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Stock: ${p['nombre']}"),
        content: TextField(
          controller: sc,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: "Cantidad"),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => _updateStock(p, sc.text, "RESTAR"),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text("-"),
          ),
          ElevatedButton(
            onPressed: () => _updateStock(p, sc.text, "SUMAR"),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text("+"),
          ),
          ElevatedButton(
            onPressed: () => _updateStock(p, sc.text, "SET"),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            child: const Text("="),
          ),
        ],
      ),
    );
  }

  Future<void> _updateStock(
    Map<String, dynamic> p,
    String val,
    String op,
  ) async {
    double n = double.tryParse(val) ?? 0;
    double act = double.tryParse(p['stock'].toString()) ?? 0;
    double res = op == "SUMAR"
        ? act + n
        : op == "RESTAR"
        ? act - n
        : n;
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'productos',
      {'stock': res.round() < 0 ? 0 : res.round()},
      where: 'id = ?',
      whereArgs: [p['id']],
    );
    Navigator.pop(context);
    _cargarDatos();
  }

  void _cobrar(double total) {
    TextEditingController tc = TextEditingController();
    double vuelto = 0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text("PAGO"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Total: \$${total.toStringAsFixed(0)}"),
              TextField(
                controller: tc,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: "Recibido \$"),
                onChanged: (v) =>
                    setS(() => vuelto = (double.tryParse(v) ?? 0) - total),
              ),
              Text(
                "Vuelto: \$${vuelto < 0 ? 0 : vuelto.toStringAsFixed(0)}",
                style: const TextStyle(fontSize: 24, color: Colors.green),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => _finalizarVenta(total),
              child: const Text("CONFIRMAR"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _finalizarVenta(double total) async {
    final db = await DatabaseHelper.instance.database;
    String det = carrito
        .map(
          (e) =>
              "${e['nombre']} x${e['cantidad'].toStringAsFixed(0)} (\$${e['subtotal'].toStringAsFixed(0)})",
        )
        .join("\n");
    await db.insert('ventas', {
      'fecha': DateFormat('dd-MM-yyyy HH:mm').format(DateTime.now()),
      'total': total,
      'iva': (total * 0.19).toStringAsFixed(0),
      'detalle': det,
    });
    for (var it in carrito) {
      var prod = misProductos.firstWhere((p) => p['nombre'] == it['nombre']);
      double nStock =
          (double.tryParse(prod['stock'].toString()) ?? 0) - it['cantidad'];
      await db.update(
        'productos',
        {'stock': nStock.round() < 0 ? 0 : nStock.round()},
        where: 'id = ?',
        whereArgs: [prod['id']],
      );
    }
    Navigator.pop(context);
    setState(() => carrito.clear());
    _cargarDatos();
  }

  Widget _ventanaReportes() => Column(
    children: [
      _cabeceraSeccion("REPORTES"),
      _barraFiltrosTiempo(),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: ElevatedButton.icon(
          icon: const Icon(Icons.picture_as_pdf),
          label: const Text("GENERAR PDF"),
          onPressed: () => _exportarPDF("PDF"),
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: historialFiltrado.length,
          itemBuilder: (c, i) => ListTile(
            onTap: () => _mostrarTicket(historialFiltrado[i]),
            title: Text(
              "Venta #${historialFiltrado[i]['id']} - \$${historialFiltrado[i]['total']}",
            ),
            subtitle: Text(
              "IVA: \$${historialFiltrado[i]['iva']} | ${historialFiltrado[i]['fecha']}",
            ),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
      ),
    ],
  );

  void _modalGenerarPDF() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Exportar Reporte"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
              title: const Text("Reporte en PDF"),
              onTap: () {
                Navigator.pop(ctx);
                _exportarArchivo("PDF");
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportarArchivo(String formato) async {
    if (formato == "PDF") {
      final pdf = pw.Document();
      pdf.addPage(
        pw.MultiPage(
          build: (pw.Context context) => [
            pw.Header(level: 0, child: pw.Text("REPORTE DE VENTAS")),
            pw.Text("Periodo: $filtroTiempo"),
            pw.SizedBox(height: 20),
            _tablaVentasPDF(),
          ],
        ),
      );
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );
    } else {
      // Generación de CSV para Excel
      String csv = "Fecha;Detalle;IVA;Total\n";
      for (var v in historialFiltrado) {
        csv +=
            "${v['fecha']};${v['detalle'].replaceAll("\n", " | ")};${v['iva']};${v['total']}\n";
      }
      final bytes = Uint8List.fromList(csv.codeUnits);
      await Printing.sharePdf(bytes: bytes, filename: 'reporte_ventas.csv');
    }
  }

  pw.Widget _tablaVentasPDF() {
    List<List<String>> filas = [];
    for (var v in historialFiltrado) {
      String detalleFormateado = "";
      v['detalle'].split("\n").forEach((linea) {
        if (linea.contains(" x")) {
          // Separamos nombre y cantidad/monto
          var partes = linea.split(" x");
          String nombre = partes[0];
          // Extraemos la cantidad del string "x500 ($1100)"
          String cantRaw = partes[1].split(" ")[0];
          String montoRaw = partes[1].contains("(")
              ? partes[1].split("(")[1].replaceAll(")", "")
              : "";

          // Buscamos si es kilo o unidad en nuestra lista de productos cargada
          var p = misProductos.firstWhere(
            (prod) => prod['nombre'] == nombre,
            orElse: () => {},
          );
          String tipo = (p['es_por_kilo'] == 1) ? "gr" : "un";

          detalleFormateado += "$nombre $cantRaw $tipo = $montoRaw\n";
        }
      });

      filas.add([
        v['fecha'].toString(),
        detalleFormateado,
        "\$${v['iva']}",
        "\$${v['total']}",
      ]);
    }

    return pw.Table.fromTextArray(
      headers: ['Fecha', 'Detalle de Productos', 'IVA', 'Total'],
      data: filas,
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      cellAlignment: pw.Alignment.centerLeft,
    );
  }

  // Reemplaza TODO tu _exportarPDF antiguo por este:
  Future<void> _exportarPDF(String filtro) async {
    final pdf = pw.Document();
    List<List<String>> filas = [];
    double tBruto = 0, tIva = 0;

    // 1. PROCESAMIENTO DE DATOS
    for (var v in historialFiltrado) {
      double totalVenta = double.tryParse(v['total'].toString()) ?? 0;
      double ivaVenta = double.tryParse(v['iva'].toString()) ?? 0;
      tBruto += totalVenta;
      tIva += ivaVenta;

      String detFormateado = "";
      List<String> lineas = v['detalle'].toString().split("\n");

      for (var linea in lineas) {
        if (linea.contains(" x")) {
          try {
            var partes = linea.split(" x");
            String nombre = partes[0].trim();
            String resto = partes[1].trim();
            // Extraemos cantidad (antes del espacio) y monto (entre paréntesis)
            String cant = resto.split(" ")[0].replaceAll("x", "");
            String monto = resto.contains("(")
                ? resto.split("(")[1].replaceAll(")", "")
                : "";

            // Buscamos el tipo de unidad en la lista de productos actual
            var p = misProductos.firstWhere(
              (prod) =>
                  prod['nombre'].toString().trim().toLowerCase() ==
                  nombre.toLowerCase(),
              orElse: () => {},
            );

            String tipo = (p.isNotEmpty && p['es_por_kilo'] == 1) ? "gr" : "un";
            detFormateado += "$nombre $cant $tipo = $monto\n";
          } catch (e) {
            // Si es una venta antigua con formato distinto, mantenemos la línea original
            detFormateado += "$linea\n";
          }
        } else if (linea.isNotEmpty) {
          detFormateado += "$linea\n";
        }
      }

      filas.add([
        v['fecha'].toString(),
        detFormateado.trim(),
        "\$${ivaVenta.toStringAsFixed(0)}",
        "\$${totalVenta.toStringAsFixed(0)}",
      ]);
    }

    // 2. ESTRUCTURA DEL DOCUMENTO PDF
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  "REPORTE DE VENTAS - PANADERIA",
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                pw.Text(
                  "Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}",
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ),
          pw.Text(
            "Filtro de periodo: $filtroTiempo",
            style: const pw.TextStyle(fontSize: 12),
          ),
          pw.SizedBox(height: 15),

          pw.Table.fromTextArray(
            headers: ['Fecha', 'Detalle de Productos', 'IVA', 'Total'],
            data: filas,
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.brown),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              0: pw.Alignment.topCenter,
              1: pw.Alignment.topLeft,
              2: pw.Alignment.topRight,
              3: pw.Alignment.topRight,
            },
          ),

          pw.SizedBox(height: 20),
          pw.Divider(),
          pw.Container(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  "DESGLOSE DE TOTALES",
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 5),
                pw.Text(
                  "Subtotal (Neto): \$${(tBruto - tIva).toStringAsFixed(0)}",
                ),
                pw.Text("IVA Total (19%): \$${tIva.toStringAsFixed(0)}"),
                pw.SizedBox(height: 5),
                pw.Text(
                  "TOTAL BRUTO: \$${tBruto.toStringAsFixed(0)}",
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green900,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  "Este documento es un resumen de gestión interna.",
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // 3. GUARDADO DEL ARCHIVO (MÉTODO COMPATIBLE SIN IMPRESORA)
    try {
      final bytes = await pdf.save();

      // Printing.sharePdf abre el explorador de Windows para elegir dónde guardar
      await Printing.sharePdf(
        bytes: bytes,
        filename:
            'Reporte_Ventas_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Seleccione la carpeta de destino para guardar el reporte",
          ),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error al generar el archivo: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _mostrarTicket(Map<String, dynamic> v) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("Ticket #${v['id']}"),
        content: Text(
          "${v['detalle']}\n\nIVA: \$${v['iva']}\nTOTAL: \$${v['total']}",
        ),
      ),
    );
  }

  void _modalNuevaCategoria({Map<String, dynamic>? cat}) {
    TextEditingController tc = TextEditingController(
      text: cat?['nombre'] ?? "",
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(cat == null ? "Nueva Categoría" : "Editar Categoría"),
        content: TextField(
          controller: tc,
          decoration: const InputDecoration(labelText: "Nombre"),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("CANCELAR"),
          ),
          ElevatedButton(
            onPressed: () async {
              final db = await DatabaseHelper.instance.database;
              if (cat == null)
                await db.insert('categorias', {'nombre': tc.text});
              else
                await db.update(
                  'categorias',
                  {'nombre': tc.text},
                  where: 'id=?',
                  whereArgs: [cat['id']],
                );
              Navigator.pop(ctx);
              _cargarDatos();
            },
            child: const Text("Guardar"),
          ),
        ],
      ),
    );
  }

  Future<void> _eliminarCategoria(Map<String, dynamic> cat) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Eliminar Categoría"),
        content: Text("¿Borrar '${cat['nombre']}'?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("NO"),
          ),
          ElevatedButton(
            onPressed: () async {
              final db = await DatabaseHelper.instance.database;
              await db.delete(
                'categorias',
                where: 'id = ?',
                whereArgs: [cat['id']],
              );
              Navigator.pop(ctx);
              _cargarDatos();
            },
            child: const Text("ELIMINAR"),
          ),
        ],
      ),
    );
  }

  void _confirmarEliminarProducto(Map<String, dynamic> p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Eliminar Producto"),
        content: Text("¿Borrar ${p['nombre']}?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("NO"),
          ),
          ElevatedButton(
            onPressed: () async {
              final db = await DatabaseHelper.instance.database;
              await db.delete(
                'productos',
                where: 'id = ?',
                whereArgs: [p['id']],
              );
              Navigator.pop(ctx);
              _cargarDatos();
            },
            child: const Text("ELIMINAR"),
          ),
        ],
      ),
    );
  }

  void _modalProducto({Map<String, dynamic>? p}) {
    bool esEd = p != null;
    TextEditingController nc = TextEditingController(text: p?['nombre'] ?? "");
    TextEditingController pc = TextEditingController(
      text: p?['precio']?.toString() ?? "",
    );
    String cSel = (esEd && nombresCategorias.contains(p['categoria']))
        ? p['categoria']
        : (nombresCategorias.length > 2
              ? nombresCategorias[2]
              : nombresCategorias[0]);
    int tipoVenta = p?['es_por_kilo'] ?? 0;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(esEd ? "Editar Producto" : "Nuevo Producto"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nc,
                  decoration: const InputDecoration(labelText: "Nombre"),
                ),
                TextField(
                  controller: pc,
                  decoration: const InputDecoration(labelText: "Precio"),
                  keyboardType: TextInputType.number,
                ),
                DropdownButtonFormField<String>(
                  value: cSel,
                  decoration: const InputDecoration(labelText: "Categoría"),
                  items: nombresCategorias
                      .where((c) => c != "Todos" && c != "⭐ Top 10")
                      .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                      )
                      .toList(),
                  onChanged: (v) => setS(() => cSel = v!),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Radio<int>(
                      value: 0,
                      groupValue: tipoVenta,
                      onChanged: (v) => setS(() => tipoVenta = v!),
                    ),
                    const Text("Unid"),
                    const SizedBox(width: 10),
                    Radio<int>(
                      value: 1,
                      groupValue: tipoVenta,
                      onChanged: (v) => setS(() => tipoVenta = v!),
                    ),
                    const Text("Kilo"),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("CANCELAR"),
            ),
            ElevatedButton(
              onPressed: () async {
                final db = await DatabaseHelper.instance.database;
                var d = {
                  'nombre': nc.text,
                  'precio': double.tryParse(pc.text) ?? 0,
                  'categoria': cSel,
                  'es_por_kilo': tipoVenta,
                  'stock': p?['stock'] ?? 0,
                };
                if (!esEd)
                  await db.insert('productos', d);
                else
                  await db.update(
                    'productos',
                    d,
                    where: 'id=?',
                    whereArgs: [p['id']],
                  );
                Navigator.pop(ctx);
                _cargarDatos();
              },
              child: const Text("Guardar"),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gridVentas() {
    List<Map<String, dynamic>> lista;
    if (catSelVentas == "⭐ Top 10") {
      lista = misProductos
          .where((p) => top10Nombres.contains(p['nombre']))
          .toList();
      lista.sort(
        (a, b) => top10Nombres
            .indexOf(a['nombre'])
            .compareTo(top10Nombres.indexOf(b['nombre'])),
      );
    } else if (catSelVentas == "Todos") {
      lista = misProductos;
    } else {
      lista = misProductos
          .where((p) => p['categoria'] == catSelVentas)
          .toList();
    }

    return GridView.builder(
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.25, // Botones un 20% más pequeños
      ),
      itemCount: lista.length,
      itemBuilder: (c, i) {
        double stock = double.tryParse(lista[i]['stock'].toString()) ?? 0;
        Color colorBoton = stock <= 1
            ? Colors.red[300]!
            : (stock < 5 ? Colors.orange[300]! : PanColors.dorado);

        return ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: colorBoton,
            padding: const EdgeInsets.all(4),
          ),
          onPressed: () => _addCarrito(lista[i]),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                lista[i]['nombre'],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PanColors.texto,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (stock < 5)
                Text(
                  "Stock: ${stock.toStringAsFixed(0)}",
                  style: const TextStyle(fontSize: 12, color: Colors.brown),
                ),
            ],
          ),
        );
      },
    );
  }

  void _addCarrito(Map<String, dynamic> p) {
    if (p['es_por_kilo'] == 1) {
      TextEditingController tc = TextEditingController();
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(p['nombre']),
          content: TextField(
            controller: tc,
            decoration: const InputDecoration(labelText: "Monto \$"),
            autofocus: true,
            keyboardType: TextInputType.number,
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                double m = double.tryParse(tc.text) ?? 0;
                double g = (m / p['precio']) * 1000;
                setState(
                  () => carrito.add({
                    'nombre': p['nombre'],
                    'precio': p['precio'] / 1000,
                    'cantidad': g,
                    'subtotal': m,
                    'es_por_kilo': 1,
                  }),
                );
                Navigator.pop(ctx);
              },
              child: const Text("Añadir"),
            ),
          ],
        ),
      );
    } else {
      setState(() {
        int idx = carrito.indexWhere((it) => it['nombre'] == p['nombre']);
        if (idx != -1) {
          carrito[idx]['cantidad']++;
          carrito[idx]['subtotal'] += p['precio'];
        } else {
          carrito.add({
            'nombre': p['nombre'],
            'precio': p['precio'],
            'cantidad': 1,
            'subtotal': p['precio'].toDouble(),
            'es_por_kilo': 0,
          });
        }
      });
    }
  }
}
