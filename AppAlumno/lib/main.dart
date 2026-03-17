import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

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
  } catch (e) {
    debugPrint("Error al inicializar Firebase: $e");
  }
  runApp(const MaterialApp(home: StudentLogin(), debugShowCheckedModeBanner: false));
}

// --- PANTALLA DE LOGIN ---
class StudentLogin extends StatefulWidget {
  const StudentLogin({super.key});
  @override
  State<StudentLogin> createState() => _StudentLoginState();
}

class _StudentLoginState extends State<StudentLogin> {
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();

  bool _pinValidado = false;
  bool _buscando = false;
  static String nombreAlumno = "";

  void _comprobarPin() async {
    if (_pinController.text.isEmpty) return;
    setState(() => _buscando = true);

    try {
      DataSnapshot snap = await _dbRef.child("partida/codigo_actual")
          .get()
          .timeout(const Duration(seconds: 5));

      if (snap.exists && _pinController.text == snap.value.toString()) {
        setState(() {
          _pinValidado = true;
          _buscando = false;
        });
      } else {
        setState(() => _buscando = false);
        _mostrarError("PIN Incorrecto o partida no iniciada");
      }
    } catch (e) {
      setState(() => _buscando = false);
      _mostrarError("Error de conexión. Revisa el Wi-Fi");
    }
  }

  void _mostrarError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _registrarse() async {
    if (_nameController.text.isNotEmpty) {
      nombreAlumno = _nameController.text;
      await _dbRef.child("jugadores").push().set({"nombre": nombreAlumno});
      if (mounted) {
        Navigator.push(context, MaterialPageRoute(builder: (context) => const WaitingPage()));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.deepPurple,
      body: Padding(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text("KAHOOT!", style: TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.bold)),
            const SizedBox(height: 30),
            if (_buscando)
              const CircularProgressIndicator(color: Colors.white)
            else if (!_pinValidado) ...[
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: "PIN del Juego"),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                  onPressed: _comprobarPin,
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                  child: const Text("ENTRAR")
              ),
            ] else ...[
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(filled: true, fillColor: Colors.white, hintText: "Tu Nombre"),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: _registrarse,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50)
                ),
                child: const Text("¡LISTO!"),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// --- PANTALLA DE ESPERA ---
class WaitingPage extends StatefulWidget {
  const WaitingPage({super.key});
  @override
  State<WaitingPage> createState() => _WaitingPageState();
}

class _WaitingPageState extends State<WaitingPage> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();

  @override
  void initState() {
    super.initState();
    _dbRef.child("partida").onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data != null && data["estado"] == "jugando") {
        if (mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const GameScreen()));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
        backgroundColor: Colors.indigo,
        body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 20),
                const Text("¡Estás dentro!", style: TextStyle(color: Colors.white, fontSize: 24)),
                const Text("Espera a que el profesor empiece...", style: TextStyle(color: Colors.white70)),
              ],
            )
        )
    );
  }
}

// --- PANTALLA DE JUEGO / RESULTADOS ---
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final DatabaseReference _dbRef = FirebaseDatabase.instance.ref();
  String _pregunta = "";
  Map _ops = {};
  bool _contestado = false;
  String _preguntaId = "";
  String _fase = "votando";

  @override
  void initState() {
    super.initState();
    _dbRef.child("partida").onValue.listen((event) {
      final data = event.snapshot.value as Map?;
      if (data != null) {
        setState(() {
          _fase = data["fase"] ?? "votando";
          if (_preguntaId != data["pregunta_actual"]) {
            _preguntaId = data["pregunta_actual"];
            _contestado = false;
          }
          _pregunta = data["pregunta_texto"] ?? "";
          _ops = data["opciones"] ?? {};
        });
      }
    });
  }

  void _votar(String letra) async {
    setState(() => _contestado = true); // CORREGIDO AQUÍ
    await _dbRef.child("respuestas_actuales").push().set({
      "alumno": _StudentLoginState.nombreAlumno,
      "opcion": letra,
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_fase == "resultados" || _fase == "fin") {
      return Scaffold(
        appBar: AppBar(title: Text(_fase == "fin" ? "Clasificación Final" : "Puntuaciones")),
        body: _buildTablaPuntosAlumno(),
      );
    }

    if (_contestado) {
      return const Scaffold(
        backgroundColor: Colors.indigo,
        body: Center(
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  const SizedBox(height: 20),
                  const Text("¡Enviado! Esperando resultados...", style: TextStyle(color: Colors.white, fontSize: 20))
                ]
            )
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text("¡Responde!")),
      body: Column(
        children: [
          Padding(padding: const EdgeInsets.all(20), child: Text(_pregunta, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
          Expanded(
              child: ListView(
                  children: _ops.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: _getColor(e.key),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 60)
                          ),
                          onPressed: () => _votar(e.key),
                          child: Text("${e.key}: ${e.value}", style: const TextStyle(fontSize: 18))
                      )
                  )).toList()
              )
          ),
        ],
      ),
    );
  }

  Widget _buildTablaPuntosAlumno() {
    return StreamBuilder(
      stream: _dbRef.child("puntos_totales").onValue,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
          return const Center(child: Text("Cargando ranking..."));
        }
        Map puntos = snapshot.data!.snapshot.value as Map;
        var listaOrdenada = puntos.entries.toList()..sort((a, b) => (b.value as int).compareTo(a.value as int));

        return Column(
          children: [
            const Padding(padding: EdgeInsets.all(16), child: Text("🏆 Ranking 🏆", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold))),
            Expanded(
              child: ListView.builder(
                itemCount: listaOrdenada.length,
                itemBuilder: (context, index) {
                  final entry = listaOrdenada[index];
                  bool esYo = entry.key == _StudentLoginState.nombreAlumno;
                  return ListTile(
                    leading: CircleAvatar(backgroundColor: esYo ? Colors.orange : Colors.indigo, child: Text("${index + 1}", style: const TextStyle(color: Colors.white))),
                    title: Text(entry.key, style: TextStyle(fontWeight: esYo ? FontWeight.bold : FontWeight.normal)),
                    trailing: Text("${entry.value} pts", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    tileColor: esYo ? Colors.orange.withOpacity(0.1) : null,
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Color _getColor(String key) {
    switch (key) {
      case "A": return Colors.red;
      case "B": return Colors.blue;
      case "C": return Colors.orange;
      case "D": return Colors.green;
      default: return Colors.indigo;
    }
  }
}