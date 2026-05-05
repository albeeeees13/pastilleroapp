import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:io';

// Librerías de Firebase y Google
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Librerías de tiempo
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // 👇 TU LLAVE REAL 👇
  await GoogleSignIn.instance.initialize(
    serverClientId: '832636761046-jjt0o7b7giedaunphqba7b5qpn14nur3.apps.googleusercontent.com', 
  );

  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('America/Mazatlan')); 

  runApp(const PastilleroApp());
}

class PastilleroApp extends StatelessWidget {
  const PastilleroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DoseLink', // <-- Marca DoseLink
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        primaryColor: const Color(0xFF152C5B),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF152C5B)),
        useMaterial3: true,
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.hasData) return const MainNavigation();
          return const LoginScreen();
        },
      ),
    );
  }
}

// ==========================================
// NAVEGACIÓN PRINCIPAL
// ==========================================
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});
  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _indiceActual = 0;

  final List<Widget> _pantallas = [
    const DashboardScreen(),     
    const BluetoothMockScreen(), 
    const HistoryMockScreen(),   
    const ProfileMockScreen(),   
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pantallas[_indiceActual],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _indiceActual,
        onTap: (index) => setState(() => _indiceActual = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF152C5B),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.alarm), label: 'Alarmas'),
          BottomNavigationBarItem(icon: Icon(Icons.bluetooth), label: 'Vincular'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Historial'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Perfil'),
        ],
      ),
    );
  }
}

// ==========================================
// PANTALLA PRINCIPAL (TU LÓGICA FUNCIONAL)
// ==========================================
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _compartimentoActivo = 1;
  List<Map<String, dynamic>> _medicamentos = List.generate(6, (i) => {"num": i + 1, "med": "Vacío", "time": "--:--", "lleno": false});
  final _np = FlutterLocalNotificationsPlugin();

  @override
  void initState() {
    super.initState();
    _iniciarNotificaciones();
    _cargar();
  }

  Future<void> _guardar() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u != null) await FirebaseFirestore.instance.collection('usuarios').doc(u.uid).set({'medicamentos': _medicamentos});
  }

  Future<void> _cargar() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u != null) {
      final doc = await FirebaseFirestore.instance.collection('usuarios').doc(u.uid).get();
      if (doc.exists) setState(() => _medicamentos = List<Map<String, dynamic>>.from(doc.data()!['medicamentos']));
    }
  }

  Future<void> _iniciarNotificaciones() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _np.initialize(settings: const InitializationSettings(android: android));
  }

  // Lógica para Eliminar
  void _eliminarAlarma(int i) async {
    setState(() {
      _medicamentos[i] = {"num": i + 1, "med": "Vacío", "time": "--:--", "lleno": false};
    });
    await _np.cancel(id: i + 1); // Se corrigió a sintaxis posicional estándar para evitar error
    _guardar();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Medicamento eliminado'), backgroundColor: Colors.redAccent)
      );
    }
  }

  // Formulario de Crear / Editar
  void _abrirForm(int i, {bool esEdicion = false}) {
    TextEditingController con = TextEditingController(text: esEdicion ? _medicamentos[i]["med"] : "");
    TimeOfDay horaSeleccionada = TimeOfDay.now();
    String horaStr = esEdicion ? _medicamentos[i]["time"] : horaSeleccionada.format(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 20, right: 20, top: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(esEdicion ? 'Editar Tapa ${i + 1}' : 'Tapa ${i + 1}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              TextField(controller: con, decoration: const InputDecoration(labelText: 'Medicamento')),
              const SizedBox(height: 10),
              ListTile(
                title: const Text("Hora de la toma:"),
                trailing: Text(horaStr, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF152C5B))),
                onTap: () async {
                  TimeOfDay? t = await showTimePicker(context: context, initialTime: horaSeleccionada);
                  if (t != null) {
                    horaSeleccionada = t;
                    setModalState(() => horaStr = t.format(context));
                  }
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  if (con.text.isNotEmpty) {
                    setState(() => _medicamentos[i] = {"num": i+1, "med": con.text, "time": horaStr, "lleno": true});
                    _guardar();
                    Navigator.pop(ctx);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF152C5B), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
                child: Text(esEdicion ? 'Actualizar' : 'Guardar'),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // Menú de Opciones (Editar/Eliminar)
  void _mostrarOpciones(int i) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit, color: Color(0xFF152C5B)),
              title: const Text('Editar Medicamento', style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _abrirForm(i, esEdicion: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.redAccent),
              title: const Text('Eliminar y Vaciar Tapa', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _eliminarAlarma(i);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DoseLink', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.2)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),
            // EL STACK ORIGINAL (TAMAÑO ORIGINAL)
            Center(
              child: Stack(
                children: [
                  Image.asset('assets/pastillero6.png', fit: BoxFit.contain),
                  Positioned.fill(
                    child: Row(
                      children: [
                        const Spacer(flex: 2),
                        ...List.generate(6, (i) => Expanded(
                          flex: 20,
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _compartimentoActivo = i + 1);
                              if (!_medicamentos[i]["lleno"]) {
                                _abrirForm(i);
                              } else {
                                _mostrarOpciones(i);
                              }
                            },
                            child: Container(color: Colors.transparent),
                          ),
                        )),
                        const Spacer(flex: 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            ..._medicamentos.map((m) {
              int index = m["num"] - 1;
              bool vacio = !m["lleno"];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: vacio ? Colors.grey.shade200 : const Color(0xFFE8EAF6),
                    child: Text("${m["num"]}", style: TextStyle(color: vacio ? Colors.grey : const Color(0xFF152C5B), fontWeight: FontWeight.bold)),
                  ),
                  title: Text(m["med"], style: TextStyle(fontWeight: FontWeight.bold, color: vacio ? Colors.grey : Colors.black87)),
                  subtitle: Text(vacio ? 'Compartimento Disponible' : 'Alarma: ${m["time"]}'),
                  trailing: Icon(vacio ? Icons.add_circle_outline : Icons.more_vert, color: vacio ? const Color(0xFF152C5B) : Colors.grey),
                  onTap: () {
                    setState(() => _compartimentoActivo = m["num"]);
                    if (vacio) {
                      _abrirForm(index);
                    } else {
                      _mostrarOpciones(index);
                    }
                  },
                ),
              );
            }),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// VISTAS SIMULADAS
// ==========================================
class BluetoothMockScreen extends StatefulWidget {
  const BluetoothMockScreen({super.key});
  @override
  State<BluetoothMockScreen> createState() => _BluetoothMockScreenState();
}

class _BluetoothMockScreenState extends State<BluetoothMockScreen> {
  bool _buscando = false;
  bool _encontrado = false;

  void _simularBusqueda() async {
    setState(() { _buscando = true; _encontrado = false; });
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() { _buscando = false; _encontrado = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vincular Pastillero', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_encontrado ? Icons.bluetooth_connected : Icons.bluetooth_searching, size: 80, color: _encontrado ? Colors.green : const Color(0xFF152C5B)),
            const SizedBox(height: 20),
            if (!_buscando && !_encontrado) ...[
              const Text('Asegúrate de que el pastillero esté encendido.', style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: _simularBusqueda,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF152C5B), foregroundColor: Colors.white),
                child: const Text('Buscar Dispositivos'),
              )
            ],
            if (_buscando) ...[
              const CircularProgressIndicator(color: Color(0xFF152C5B)),
              const SizedBox(height: 20),
              const Text('Escaneando dispositivos cercanos...', style: TextStyle(color: Colors.grey)),
            ],
            if (_encontrado) ...[
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 30),
                child: ListTile(
                  leading: const Icon(Icons.developer_board, color: Color(0xFF152C5B)),
                  title: const Text('ESP32_SmartPillbox_Kevin', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: const Text('Disponible para vincular'),
                  trailing: ElevatedButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('¡Conexión Exitosa!'), backgroundColor: Colors.green));
                    }, 
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    child: const Text('VINCULAR')
                  ),
                ),
              )
            ]
          ],
        ),
      ),
    );
  }
}

class HistoryMockScreen extends StatelessWidget {
  const HistoryMockScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial de Tomas', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          Text('Hoy', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF152C5B))),
          SizedBox(height: 10),
          ListTile(leading: Icon(Icons.check_circle, color: Colors.green, size: 30), title: Text('Paracetamol', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('08:00 AM - Tomado a tiempo')),
          Divider(),
          SizedBox(height: 10),
          Text('Ayer', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF152C5B))),
          SizedBox(height: 10),
          ListTile(leading: Icon(Icons.cancel, color: Colors.redAccent, size: 30), title: Text('Vitamina C', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('02:00 PM - Toma Omitida')),
          Divider(),
          ListTile(leading: Icon(Icons.check_circle, color: Colors.green, size: 30), title: Text('Paracetamol', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('08:05 AM - Tomado')),
        ],
      ),
    );
  }
}

// ==========================================
// VISTA DE PERFIL (CON DATOS RESTAURADOS)
// ==========================================
class ProfileMockScreen extends StatelessWidget {
  const ProfileMockScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Mi Perfil', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 40),
            CircleAvatar(radius: 50, backgroundColor: Colors.grey.shade300, backgroundImage: u?.photoURL != null ? NetworkImage(u!.photoURL!) : null, child: u?.photoURL == null ? const Icon(Icons.person, size: 50, color: Colors.white) : null),
            const SizedBox(height: 15),
            Text(u?.displayName ?? 'Usuario', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF152C5B))),
            Text(u?.email ?? '', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 30),
            const Divider(),
            
            const ListTile(
              leading: Icon(Icons.location_on, color: Color(0xFF152C5B)),
              title: Text('Ubicación', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Los Mochis, Sinaloa')
            ),
            const ListTile(
              leading: Icon(Icons.access_time, color: Color(0xFF152C5B)),
              title: Text('Zona Horaria', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('America/Mazatlan')
            ),
            const Divider(),

            ListTile(
              leading: const Icon(Icons.health_and_safety, color: Color(0xFF152C5B)),
              title: const Text('Panel de Cuidador', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Monitorea a tu paciente'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const CaregiverMockScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.workspace_premium, color: Colors.amber),
              title: const Text('DoseLink Premium', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Mejora tu experiencia'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const SubscriptionMockScreen()));
              },
            ),
            
            const Divider(),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ElevatedButton.icon(
                onPressed: () { GoogleSignIn.instance.signOut(); FirebaseAuth.instance.signOut(); },
                icon: const Icon(Icons.logout),
                label: const Text('CERRAR SESIÓN', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// VISTA SIMULADA: PANEL DE CUIDADOR (SIN LA PALABRA ADHERENCIA)
// ==========================================
class CaregiverMockScreen extends StatelessWidget {
  const CaregiverMockScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panel de Cuidador', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tarjeta de Información del Paciente
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const CircleAvatar(radius: 30, backgroundColor: Color(0xFF152C5B), child: Icon(Icons.person, color: Colors.white, size: 35)),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Paciente: Kevin', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF152C5B))),
                          SizedBox(height: 4),
                          // 👇 AQUÍ HICIMOS EL CAMBIO 👇
                          Text('Estado: Excelente (100%)', style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),
            
            const Text('Monitoreo de Hoy', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF152C5B))),
            const SizedBox(height: 15),
            
            // Lista de Medicamentos del Paciente
            const ListTile(
              leading: Icon(Icons.check_circle, color: Colors.green, size: 30),
              title: Text('Paracetamol - Tapa 1', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Tomado correctamente a las 08:00 AM'),
            ),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.access_time_filled, color: Colors.amber, size: 30),
              title: Text('Vitamina C - Tapa 2', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Próxima toma programada a las 02:00 PM'),
            ),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.access_time_filled, color: Colors.amber, size: 30),
              title: Text('Ibuprofeno - Tapa 3', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Próxima toma programada a las 08:00 PM'),
            ),
            
            const SizedBox(height: 40),
            
            // Botón de acción para el cuidador
            ElevatedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Notificación de recordatorio enviada a Kevin.'), backgroundColor: Colors.green));
              },
              icon: const Icon(Icons.notifications_active),
              label: const Text('Enviar Recordatorio Manual'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF152C5B), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// VISTA SIMULADA: SUSCRIPCIÓN PREMIUM
// ==========================================
class SubscriptionMockScreen extends StatelessWidget {
  const SubscriptionMockScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DoseLink Premium', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF152C5B), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.star_rounded, size: 120, color: Colors.amber),
            const SizedBox(height: 20),
            const Text('Desbloquea todo el potencial', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF152C5B)), textAlign: TextAlign.center),
            const SizedBox(height: 30),
            const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('Historial ilimitado en la nube', style: TextStyle(fontWeight: FontWeight.w600))),
            const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('Múltiples cuidadores enlazados', style: TextStyle(fontWeight: FontWeight.w600))),
            const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('Exportar reportes a PDF para tu doctor', style: TextStyle(fontWeight: FontWeight.w600))),
            const SizedBox(height: 40),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Redirigiendo a pasarela de pago...', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), 
                    backgroundColor: Colors.amber
                  )
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              child: const Text('Plan Mensual - \$49.00/mes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Redirigiendo a pasarela de pago...', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)), 
                    backgroundColor: Colors.amber
                  )
                );
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF152C5B), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
              child: const Text('Plan Anual - \$411.00/año', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PANTALLA DE LOGIN CON DISEÑO DOSELINK
// ==========================================
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/logo.png', 
                height: 160, 
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 20),
              const Text(
                'DoseLink', 
                style: TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: Color(0xFF152C5B), letterSpacing: 1.2)
              ),
              const SizedBox(height: 10),
              const Text(
                'Tu salud, a tiempo.', 
                style: TextStyle(fontSize: 16, color: Colors.grey, fontStyle: FontStyle.italic)
              ),
              const SizedBox(height: 60),
              
              ElevatedButton.icon(
                onPressed: () async {
                  try {
                    final googleUser = await GoogleSignIn.instance.authenticate();
                    if (googleUser == null) return; 
                    final googleAuth = await googleUser.authentication;
                    final credential = GoogleAuthProvider.credential(idToken: googleAuth.idToken);
                    await FirebaseAuth.instance.signInWithCredential(credential);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                    }
                  }
                },
                icon: const Icon(Icons.login),
                label: const Text('Continuar con Google'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDB4437), 
                  foregroundColor: Colors.white, 
                  minimumSize: const Size(280, 55), 
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}