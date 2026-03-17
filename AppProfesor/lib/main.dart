import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:math';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyBwS-L6YvC9X79ZJ9-H6y3YI9Y9Y9Y9Y9Y",
        appId: "1:652418365636:android:b20f065a3d0028e0861614",
        messagingSenderId: "652418365636",
        projectId: "kahoot-f4354",
        databaseURL: "https://kahoot-practica-default-rtdb.europe-west1.firebasedatabase.app/",
      ),
    );
  } catch (e) { debugPrint("Error: $e"); }
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: TeacherScreen()));
}

class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key});
  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  String _pinPartida = "----";
  List<String> _alumnos = [];
  int _preguntaIndex = 0;
  String _fase = "esperando";

  // BANCO DE PREGUNTAS (Más de 3 y con multirespuesta)
  final List<Map<String, dynamic>> _preguntas = [
    {
      "texto": "¿Qué lenguajes se pueden usar en desarrollo móvil?",
      "A": "Dart", "B": "Kotlin", "C": "HTML", "D": "Cobol",
      "correctas": ["A", "B"] // Multirespuesta
    },
    {
      "texto": "¿Cuál es el widget principal en Flutter?",
      "A": "Scaffold", "B": "Div", "C": "MaterialApp", "D": "Body",
      "correctas": ["C"]
    },
    {
      "texto": "¿Qué base de datos estamos usando?",
      "A": "MySQL", "B": "Firebase", "C": "Oracle", "D": "Cloud DB",
      "correctas": ["B", "D"] // Ambas se dan por buenas
    },
    {
      "texto": "¿En qué año salió Flutter 1.0?",
      "A": "2015", "B": "2017", "C": "2018", "D": "2020",
      "correctas": ["C"]
    },
    {
      "texto": "¿Qué comando descarga dependencias?",
      "A": "flutter build", "B": "flutter pub get", "C": "npm install", "D": "flutter get",
      "correctas": ["B"]
    },
  ];

  @override
  void initState() {
    super.initState();
    _dbRef.child("jugadores").onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data != null) {
        setState(() => _alumnos = data.values.map((v) => v["nombre"].toString()).toList());
      } else { setState(() => _alumnos = []); }
    });
  }

  void _iniciarPartida() async {
    String nuevoPin = (Random().nextInt(9000) + 1000).toString();
    setState(() { _pinPartida = nuevoPin; _fase = "esperando"; _preguntaIndex = 0; });

    await _dbRef.child("jugadores").remove();
    await _dbRef.child("respuestas_actuales").remove();
    await _dbRef.child("puntos_totales").remove();
    await _dbRef.child("partida").set({"codigo_actual": nuevoPin, "estado": "esperando", "fase": "esperando"});
  }

  void _enviarPregunta() async {
    if (_preguntaIndex < _preguntas.length) {
      await _dbRef.child("respuestas_actuales").remove();
      await _dbRef.child("partida").update({
        "estado": "jugando", "fase": "votando", "pregunta_actual": "p$_preguntaIndex",
        "pregunta_texto": _preguntas[_preguntaIndex]["texto"],
        "opciones": {"A": _preguntas[_preguntaIndex]["A"], "B": _preguntas[_preguntaIndex]["B"], "C": _preguntas[_preguntaIndex]["C"], "D": _preguntas[_preguntaIndex]["D"]}
      });
      setState(() => _fase = "jugando");
    } else {
      setState(() => _fase = "fin");
      await _dbRef.child("partida").update({"fase": "fin"});
    }
  }

  void _mostrarResultados() async {
    DataSnapshot snap = await _dbRef.child("respuestas_actuales").get();
    if (snap.exists) {
      Map resps = snap.value as Map;
      List correctas = _preguntas[_preguntaIndex]["correctas"];

      for (var entry in resps.values) {
        // Lógica de puntuación multirespuesta
        if (correctas.contains(entry["opcion"])) {
          String nombre = entry["alumno"];
          DatabaseReference pRef = _dbRef.child("puntos_totales/$nombre");
          DataSnapshot pSnap = await pRef.get();
          int puntosActuales = (pSnap.value as int? ?? 0);
          await pRef.set(puntosActuales + 100);
        }
      }
    }
    await _dbRef.child("partida").update({"fase": "resultados"});
    setState(() { _fase = "resultados"; _preguntaIndex++; });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("PROFESOR - Kahoot"), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            if (_fase != "fin") Text("PIN: $_pinPartida", style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),

            Text("Pregunta: ${_preguntaIndex + 1} / ${_preguntas.length}", style: const TextStyle(fontSize: 18)),

            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              ElevatedButton(onPressed: _iniciarPartida, child: const Text("NUEVA PARTIDA")),
              const SizedBox(width: 10),
              if (_pinPartida != "----" && _fase != "jugando" && _fase != "fin")
                ElevatedButton(onPressed: _enviarPregunta, style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    child: Text(_fase == "resultados" ? "SIGUIENTE" : "EMPEZAR")),
            ]),

            if (_fase == "jugando")
              ElevatedButton(onPressed: _mostrarResultados, style: ElevatedButton.styleFrom(backgroundColor: Colors.orange), child: const Text("VER RESULTADOS")),

            const Divider(),
            if (_fase == "fin") _buildPodioFinal()
            else if (_fase == "resultados" || _fase == "jugando") _buildTablaPuntos()
            else ...[
                Text("Alumnos en sala: ${_alumnos.length}"),
                ListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: _alumnos.length, itemBuilder: (context, index) => ListTile(title: Text(_alumnos[index]), leading: const Icon(Icons.person))),
              ]
          ],
        ),
      ),
    );
  }

  // (Mantenemos los widgets _buildTablaPuntos y _buildPodioFinal igual que antes,
  // solo actualizamos la lógica de marcar el check/error en multirespuesta)
  Widget _buildTablaPuntos() {
    return StreamBuilder(
        stream: _dbRef.child("respuestas_actuales").onValue,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Text("Esperando respuestas...");
          Map resps = snapshot.data!.snapshot.value as Map;
          int idx = (_fase == "resultados") ? _preguntaIndex - 1 : _preguntaIndex;
          List correctas = _preguntas[idx]["correctas"];

          return Column(children: [
            Text(_fase == "resultados" ? "RESULTADOS" : "VOTANDO...", style: const TextStyle(fontWeight: FontWeight.bold)),
            DataTable(
              columns: const [DataColumn(label: Text("Alumno")), DataColumn(label: Text("Estado"))],
              rows: resps.values.map((v) => DataRow(cells: [
                DataCell(Text(v["alumno"])),
                DataCell(_fase == "resultados"
                    ? Icon(correctas.contains(v["opcion"]) ? Icons.check : Icons.close, color: correctas.contains(v["opcion"]) ? Colors.green : Colors.red)
                    : const Icon(Icons.timer))
              ])).toList(),
            )
          ]);
        }
    );
  }

  Widget _buildPodioFinal() {
    return StreamBuilder(
        stream: _dbRef.child("puntos_totales").onValue,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.snapshot.value == null) return const Text("Fin del juego");
          Map puntos = snapshot.data!.snapshot.value as Map;
          var lista = puntos.entries.toList()..sort((a,b) => b.value.compareTo(a.value));
          return Column(children: [
            const Text(" PODIO FINAL ", style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.orange)),
            ...lista.map((e) => ListTile(title: Text(e.key, style: const TextStyle(fontSize: 20)), trailing: Text("${e.value} pts", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)))).toList(),
          ]);
        }
    );
  }
}