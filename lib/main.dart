import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  // Enable local persistence for offline access and speed
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  runApp(const CleventApp());
}

// --- CLOUDINARY UPLOAD HELPER ---
Future<String?> uploadToCloudinary(File imageFile) async {
  try {
    final url = Uri.parse('https://api.cloudinary.com/v1_1/dep3cvs16/image/upload');
    final request = http.MultipartRequest('POST', url)
      ..fields['upload_preset'] = 'images'
      ..files.add(await http.MultipartFile.fromPath('file', imageFile.path));

    final response = await request.send();
    if (response.statusCode == 200) {
      final responseData = await response.stream.bytesToString();
      final jsonMap = jsonDecode(responseData);
      return jsonMap['secure_url']; 
    }
  } catch (e) {
    debugPrint("Cloudinary Upload Error: $e");
  }
  return null;
}

// --- TIMESTAMP FORMATTER ---
String _formatTimestamp(dynamic timestamp) {
  if (timestamp == null) return '';
  final dateTime = timestamp is Timestamp ? timestamp.toDate() : DateTime.now();
  final now = DateTime.now();
  final difference = now.difference(dateTime);

  if (difference.inDays == 0) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  } else if (difference.inDays == 1) {
    return 'Yesterday ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  } else if (difference.inDays < 7) {
    final weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return '${weekdays[dateTime.weekday - 1]} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  } else {
    return '${dateTime.day}/${dateTime.month} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}

class CleventApp extends StatelessWidget {
  const CleventApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Clevent',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        primaryColor: Colors.blueAccent,
        cardColor: const Color(0xFF1E293B),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0F172A),
          elevation: 0,
          centerTitle: true,
        ),
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme)
            .apply(bodyColor: Colors.white, displayColor: Colors.white),
      ),
      home: const SplashScreen(),
    );
  }
}

// --- 1. SPLASH SCREEN (PREMIUM DESIGN) ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    await Future.delayed(const Duration(seconds: 3));
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snapshot) {
            if (snapshot.hasData) return const HomeScreen();
            return const AuthScreen();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Colors.blueAccent.withOpacity(0.3), blurRadius: 40, spreadRadius: 5)
                ],
              ),
              child: Text("C", style: GoogleFonts.exo2(fontSize: 80, fontWeight: FontWeight.w900, color: Colors.blueAccent)),
            ),
            const SizedBox(height: 30),
            Text("CLEVENT", style: GoogleFonts.exo2(fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: 10)),
            const SizedBox(height: 12),
            const Text("Be Event Ready. Be Clevent.", style: TextStyle(fontSize: 16, color: Colors.white70, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }
}

// --- 2. AUTH SCREEN (FORGOT PASSWORD INCLUDED) ---
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController(); 
  bool isLogin = true;
  bool _hide = true;
  bool _isLoading = false;

  Future<void> _submit() async {
    setState(() => _isLoading = true);
    try {
      if (isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
      } else {
        if (_name.text.trim().isEmpty) throw Exception("Please enter your name");
        UserCredential cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: _email.text.trim(), password: _pass.text.trim());
        await cred.user?.updateDisplayName(_name.text.trim());
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (_email.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enter email first")));
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email.text.trim());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Reset link sent!")));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  InputDecoration _inputDecoration(String label, {Widget? prefixIcon, Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label, labelStyle: const TextStyle(color: Colors.white54),
      filled: true, fillColor: const Color(0xFF1E293B),
      prefixIcon: prefixIcon, suffixIcon: suffixIcon,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              children: [
                Text("C", style: GoogleFonts.exo2(fontSize: 60, fontWeight: FontWeight.w900, color: Colors.blueAccent)),
                const SizedBox(height: 10),
                Text(isLogin ? "Welcome Back" : "Create Account", style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 40),
                if (!isLogin) ...[
                  TextField(controller: _name, decoration: _inputDecoration("Full Name", prefixIcon: const Icon(Icons.person))),
                  const SizedBox(height: 16),
                ],
                TextField(controller: _email, decoration: _inputDecoration("Email Address", prefixIcon: const Icon(Icons.email))),
                const SizedBox(height: 16),
                TextField(controller: _pass, obscureText: _hide, decoration: _inputDecoration("Password", prefixIcon: const Icon(Icons.lock), suffixIcon: IconButton(icon: Icon(_hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => _hide = !_hide)))),
                if (isLogin) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _resetPassword, child: const Text("Forgot Password?", style: TextStyle(color: Colors.blueAccent)))),
                const SizedBox(height: 30),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 60), backgroundColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : Text(isLogin ? "Login" : "Register", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                const SizedBox(height: 20),
                TextButton(onPressed: () => setState(() => isLogin = !isLogin), child: Text(isLogin ? "New here? Create account" : "Back to Login")),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- 3. HOME SCREEN ---
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: Text("CLEVENT", style: GoogleFonts.exo2(fontWeight: FontWeight.bold, letterSpacing: 2)),
        actions: [
          IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AboutScreen())), icon: const Icon(Icons.info_outline)),
          IconButton(onPressed: () => FirebaseAuth.instance.signOut(), icon: const Icon(Icons.logout, color: Colors.redAccent)),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Hello, ${user?.displayName?.split(' ')[0] ?? 'User'} 👋", style: GoogleFonts.exo2(fontSize: 28, fontWeight: FontWeight.bold)),
                const Text("What are we planning today?", style: TextStyle(color: Colors.white54)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                _menuItem(context, "Browse Events", "Upcoming activities", Icons.calendar_month, const EventListScreen(title: "Upcoming Events", statusFilter: "Upcoming"), iconColor: Colors.blueAccent),
                _menuItem(context, "Event History", "Past events", Icons.history, const EventListScreen(title: "History", statusFilter: "Completed"), iconColor: Colors.purpleAccent),
                _menuItem(context, "Global Chat", "Community discussion", Icons.public, const ChatScreen(), iconColor: Colors.greenAccent),
                _menuItem(context, "Notifications", "System alerts", Icons.notifications, const NotificationScreen(), stream: FirebaseFirestore.instance.collection('chats').where('uid', isEqualTo: 'SYSTEM').snapshots(), iconColor: Colors.redAccent),
                _menuItem(context, "My Profile", "Account settings", Icons.person, const ProfileScreen(), iconColor: Colors.orangeAccent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuItem(BuildContext context, String t, String s, IconData i, Widget target, {Stream<QuerySnapshot>? stream, Color iconColor = Colors.blueAccent}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        leading: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(i, color: iconColor)),
        title: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(s, style: const TextStyle(fontSize: 12, color: Colors.white54)),
        trailing: stream != null ? StreamBuilder<QuerySnapshot>(stream: stream, builder: (context, snap) {
          if (!snap.hasData || snap.data!.docs.isEmpty) return const Icon(Icons.chevron_right);
          return CircleAvatar(radius: 10, backgroundColor: Colors.redAccent, child: Text("${snap.data!.docs.length}", style: const TextStyle(fontSize: 10, color: Colors.white)));
        }) : const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => target)),
      ),
    );
  }
}

// --- 4. PROFILE SCREEN (AVATAR UPLOAD) ---
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final user = FirebaseAuth.instance.currentUser;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _name.text = user?.displayName ?? "";
  }

  Future<void> _updateAvatar() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (pickedFile == null) return;
    setState(() => _isUploading = true);
    String? url = await uploadToCloudinary(File(pickedFile.path));
    if (url != null) {
      await user?.updatePhotoURL(url);
      await user?.reload();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Avatar Updated")));
    }
    setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Profile")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            GestureDetector(
              onTap: _updateAvatar,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 70, backgroundColor: const Color(0xFF1E293B),
                    backgroundImage: user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                    child: _isUploading ? const CircularProgressIndicator() : (user?.photoURL == null ? const Icon(Icons.person, size: 50) : null),
                  ),
                  Container(padding: const EdgeInsets.all(8), decoration: const BoxDecoration(color: Colors.blueAccent, shape: BoxShape.circle), child: const Icon(Icons.camera_alt, size: 18, color: Colors.white)),
                ],
              ),
            ),
            const SizedBox(height: 40),
            TextField(controller: _name, decoration: const InputDecoration(labelText: "Display Name", border: OutlineInputBorder())),
            const SizedBox(height: 30),
            ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 60), backgroundColor: Colors.blueAccent),
              onPressed: () async {
                await user?.updateDisplayName(_name.text);
                await user?.reload();
                if (mounted) Navigator.pop(context);
              }, child: const Text("Save Changes", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
            ),
          ],
        ),
      ),
    );
  }
}

// --- 5. EVENT LIST SCREEN (SEARCH & GOING COUNT FIXED) ---
class EventListScreen extends StatefulWidget {
  final String title;
  final String statusFilter;
  const EventListScreen({super.key, required this.title, required this.statusFilter});
  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  String query = "";

  void _confirmDelete(String id) {
    showDialog(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      title: const Text("Delete Event?"),
      content: const Text("This will remove the event and all data permanently."),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
        TextButton(onPressed: () async { 
          await FirebaseFirestore.instance.collection('events').doc(id).delete();
          if (mounted) Navigator.pop(ctx);
        }, child: const Text("Delete", style: TextStyle(color: Colors.redAccent))),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      floatingActionButton: widget.statusFilter == "Upcoming" ? FloatingActionButton.extended(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const EventEditScreen())), label: const Text("New Event"), icon: const Icon(Icons.add)) : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: TextField(
              onChanged: (v) => setState(() => query = v.toLowerCase()),
              decoration: InputDecoration(hintText: "Search events...", prefixIcon: const Icon(Icons.search), filled: true, fillColor: const Color(0xFF1E293B), border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none)),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('events').where('status', isEqualTo: widget.statusFilter).snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                var docs = snap.data!.docs.where((d) => d['name'].toString().toLowerCase().contains(query)).toList();
                
                if (docs.isEmpty) return const Center(child: Text("No events found."));

                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: docs.map((doc) {
                    final d = doc.data() as Map<String, dynamic>;
                    bool isCreator = d['creatorUid'] == user?.uid;
                    
                    // --- GOING COUNT LOGIC ---
                    Map rsvps = d['rsvps'] ?? {};
                    int goingCount = rsvps.values.where((val) => val == "Going").length;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 4))]),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        leading: d['imageUrl'] != null ? ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(d['imageUrl'], width: 60, height: 60, fit: BoxFit.cover)) : Container(width: 60, height: 60, decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.event, color: Colors.blueAccent)),
                        title: Text(d['name'] ?? "", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text("${d['date']} | ${d['location']}", style: const TextStyle(fontSize: 12, color: Colors.white54)),
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.people, size: 16, color: Colors.blueAccent),
                            Text("$goingCount Going", style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
                          ],
                        ),
                        onLongPress: isCreator ? () => _confirmDelete(doc.id) : null,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => EventDetailScreen(eventId: doc.id, eventData: d))),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// --- 5B. EVENT DETAIL SCREEN (RSVP & CHAT LINK) ---
class EventDetailScreen extends StatelessWidget {
  final String eventId;
  final Map<String, dynamic> eventData;
  const EventDetailScreen({super.key, required this.eventId, required this.eventData});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    bool isCreator = user?.uid == eventData['creatorUid'];

    return Scaffold(
      appBar: AppBar(title: const Text("Details"), actions: [
        if (isCreator) IconButton(icon: const Icon(Icons.delete_outline, color: Colors.redAccent), onPressed: () {
          FirebaseFirestore.instance.collection('events').doc(eventId).delete();
          Navigator.pop(context);
        })
      ]),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (eventData['imageUrl'] != null) ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.network(eventData['imageUrl'])),
            const SizedBox(height: 25),
            Text(eventData['name'] ?? "", style: GoogleFonts.exo2(fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text("🕒 ${eventData['date']} at ${eventData['time']}", style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 10),
            Text("📍 ${eventData['location']}", style: const TextStyle(color: Colors.white70)),
            const Divider(height: 50, color: Colors.white10),
            const Text("Event Description", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(eventData['description'] ?? "No description available.", style: const TextStyle(color: Colors.white70, height: 1.6)),
            const SizedBox(height: 40),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 60), backgroundColor: const Color(0xFF1E293B), side: BorderSide(color: Colors.blueAccent)),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => ChatScreen(eventId: eventId, eventName: eventData['name']))),
              icon: const Icon(Icons.chat_bubble_outline, color: Colors.blueAccent),
              label: const Text("Private Event Chat", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 40),
            const Text("RSVP Status", style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: ["Going", "Maybe", "No"].map((s) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(side: BorderSide(color: Colors.blueAccent), foregroundColor: Colors.blueAccent),
                    onPressed: () {
                      FirebaseFirestore.instance.collection('events').doc(eventId).set({'rsvps': {user?.uid: s}}, SetOptions(merge: true));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("RSVP: $s")));
                    }, child: Text(s)),
                ),
              )).toList(),
            )
          ],
        ),
      ),
    );
  }
}

// --- 6. EVENT EDIT SCREEN (CLOUDINARY IMAGE UPLOAD) ---
class EventEditScreen extends StatefulWidget {
  final String? eventId;
  final Map<String, dynamic>? existingData;
  const EventEditScreen({super.key, this.eventId, this.existingData});
  @override
  State<EventEditScreen> createState() => _EventEditScreenState();
}

class _EventEditScreenState extends State<EventEditScreen> {
  final _n = TextEditingController(), _l = TextEditingController(), _d = TextEditingController();
  String date = "Select Date", time = "Select Time", status = "Upcoming";
  String? imageUrl;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    if (widget.existingData != null) {
      _n.text = widget.existingData!['name']; _l.text = widget.existingData!['location'];
      _d.text = widget.existingData!['description']; date = widget.existingData!['date'];
      time = widget.existingData!['time']; status = widget.existingData!['status'];
      imageUrl = widget.existingData!['imageUrl'];
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (pickedFile == null) return;
    setState(() => _isUploading = true);
    imageUrl = await uploadToCloudinary(File(pickedFile.path));
    setState(() => _isUploading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.eventId == null ? "Add Event" : "Edit Event")),
      body: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          GestureDetector(onTap: _pickImage, child: Container(height: 180, decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(20), image: imageUrl != null ? DecorationImage(image: NetworkImage(imageUrl!), fit: BoxFit.cover) : null), child: _isUploading ? const Center(child: CircularProgressIndicator()) : (imageUrl == null ? const Icon(Icons.add_a_photo_outlined, size: 40, color: Colors.blueAccent) : null))),
          const SizedBox(height: 24),
          TextField(controller: _n, decoration: const InputDecoration(labelText: "Event Name", border: OutlineInputBorder())),
          const SizedBox(height: 16),
          TextField(controller: _l, decoration: const InputDecoration(labelText: "Location", border: OutlineInputBorder())),
          const SizedBox(height: 16),
          TextField(controller: _d, decoration: const InputDecoration(labelText: "Description", border: OutlineInputBorder()), maxLines: 3),
          const SizedBox(height: 20),
          Container(
            decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              title: Text(date, style: TextStyle(color: date == "Select Date" ? Colors.white54 : Colors.white)),
              trailing: const Icon(Icons.calendar_month, color: Colors.blueAccent),
              onTap: () async {
                DateTime? p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now(), lastDate: DateTime(2030));
                if (p != null) setState(() => date = p.toString().substring(0, 10));
              }
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(value: status, items: ["Upcoming", "Completed"].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), decoration: const InputDecoration(border: OutlineInputBorder()), onChanged: (v) => setState(() => status = v!)),
          const SizedBox(height: 40),
          ElevatedButton(
            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 60), backgroundColor: Colors.blueAccent),
            onPressed: () async {
              final data = {'name': _n.text, 'location': _l.text, 'description': _d.text, 'date': date, 'time': time, 'status': status, 'imageUrl': imageUrl, 'creatorUid': FirebaseAuth.instance.currentUser?.uid};
              if (widget.eventId == null) {
                DocumentReference dr = await FirebaseFirestore.instance.collection('events').add(data);
                await FirebaseFirestore.instance.collection('chats').add({'text': "📢 NEW EVENT: ${_n.text}", 'uid': 'SYSTEM', 'eventId': dr.id, 'time': FieldValue.serverTimestamp()});
              } else {
                await FirebaseFirestore.instance.collection('events').doc(widget.eventId).update(data);
              }
              if (mounted) Navigator.pop(context);
            }, child: const Text("Save Event", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white))),
        ],
      ),
    );
  }
}

// --- 7. CHAT SCREEN (WITH AVATARS & DELETE) ---
class ChatScreen extends StatefulWidget {
  final String? eventId, eventName;
  const ChatScreen({super.key, this.eventId, this.eventName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController msg = TextEditingController();
  bool _isTyping = false;
  String _searchQuery = '';

  void _showReactionPicker(BuildContext context, DocumentReference docRef) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E293B),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('React to message', style: TextStyle(color: Colors.white, fontSize: 18)),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: ['👍', '❤️', '😂', '😮', '😢', '😡'].map((emoji) => 
                GestureDetector(
                  onTap: () async {
                    await docRef.update({'reaction': emoji});
                    if (context.mounted) Navigator.pop(ctx);
                  },
                  child: Text(emoji, style: const TextStyle(fontSize: 30)),
                )
              ).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showSearchDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Search Messages', style: TextStyle(color: Colors.white)),
        content: TextField(
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Enter search term...',
            hintStyle: TextStyle(color: Colors.white70),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.blueAccent)),
          ),
          onChanged: (value) {
            setState(() {
              _searchQuery = value.toLowerCase();
            });
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _searchQuery = '';
              });
              Navigator.pop(ctx);
            },
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final chatCollection = widget.eventId != null 
        ? FirebaseFirestore.instance.collection('events').doc(widget.eventId).collection('messages')
        : FirebaseFirestore.instance.collection('chats');

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.eventName ?? "Global Chat"),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearchDialog(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: chatCollection.orderBy('time', descending: true).snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                
                final filteredDocs = snap.data!.docs.where((doc) {
                  if (_searchQuery.isEmpty) return true;
                  final d = doc.data() as Map<String, dynamic>;
                  final text = d['text']?.toString().toLowerCase() ?? '';
                  final name = d['name']?.toString().toLowerCase() ?? '';
                  return text.contains(_searchQuery) || name.contains(_searchQuery);
                }).toList();
                
                return ListView(
                  reverse: true, 
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_isTyping) const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Someone is typing...', style: TextStyle(color: Colors.blueAccent, fontSize: 12)),
                      ),
                    ),
                    ...filteredDocs.map((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      bool isMe = d['uid'] == user?.uid;
                      bool isSys = d['uid'] == 'SYSTEM';
                      return GestureDetector(
                        onLongPress: isMe ? () {
                          showDialog(context: context, builder: (ctx) => AlertDialog(
                            backgroundColor: const Color(0xFF1E293B),
                            title: const Text("Delete Message?"),
                            content: const Text("This will remove the message permanently."),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel")),
                              TextButton(onPressed: () async { 
                                await doc.reference.delete();
                                if (context.mounted) Navigator.pop(ctx);
                              }, child: const Text("Delete", style: TextStyle(color: Colors.redAccent))),
                            ],
                          ));
                        } : null,
                        onTap: () => _showReactionPicker(context, doc.reference),
                        child: Align(
                          alignment: isSys ? Alignment.center : (isMe ? Alignment.centerRight : Alignment.centerLeft),
                          child: Row(
                            mainAxisAlignment: isSys ? MainAxisAlignment.center : (isMe ? MainAxisAlignment.end : MainAxisAlignment.start),
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (!isMe && !isSys) CircleAvatar(radius: 14, backgroundColor: const Color(0xFF1E293B), backgroundImage: d['photo'] != null ? NetworkImage(d['photo']) : null, child: d['photo'] == null ? const Icon(Icons.person, size: 14) : null),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(14), margin: const EdgeInsets.symmetric(vertical: 4),
                                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
                                decoration: BoxDecoration(color: isMe ? Colors.blueAccent : const Color(0xFF1E293B), borderRadius: BorderRadius.circular(16)),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!isMe && !isSys) Text(d['name'] ?? "User", style: const TextStyle(fontSize: 10, color: Colors.blueAccent, fontWeight: FontWeight.bold)),
                                    Text(d['text'] ?? "", style: const TextStyle(fontSize: 15, color: Colors.white)),
                                    if (d['time'] != null) Text(
                                      _formatTimestamp(d['time']),
                                      style: TextStyle(fontSize: 10, color: Colors.white.withOpacity(0.6)),
                                    ),
                                    if (d['reaction'] != null) Text(
                                      d['reaction'],
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16), color: const Color(0xFF1E293B),
            child: Row(children: [
              Expanded(child: TextField(
                controller: msg, 
                decoration: InputDecoration(
                  hintText: "Type message...", 
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none), 
                  filled: true, 
                  fillColor: const Color(0xFF0F172A)
                ),
                onChanged: (text) {
                  setState(() {
                    _isTyping = text.isNotEmpty;
                  });
                },
              )),
              const SizedBox(width: 10),
              CircleAvatar(backgroundColor: Colors.blueAccent, child: IconButton(icon: const Icon(Icons.send, color: Colors.white), onPressed: () {
                if (msg.text.isEmpty) return;
                chatCollection.add({'text': msg.text, 'uid': user?.uid, 'name': user?.displayName, 'photo': user?.photoURL, 'time': FieldValue.serverTimestamp()});
                msg.clear();
                setState(() {
                  _isTyping = false;
                });
              })),
            ]),
          )
        ],
      ),
    );
  }
}

// --- 8. NOTIFICATION SCREEN (CLICKABLE NOTIFICATIONS) ---
class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Notifications")),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('chats').where('uid', isEqualTo: 'SYSTEM').snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          if (snap.data!.docs.isEmpty) return const Center(child: Text("No notifications yet.", style: TextStyle(color: Colors.white54)));
          return ListView(
            padding: const EdgeInsets.all(20),
            children: snap.data!.docs.map((doc) {
              final d = doc.data() as Map<String, dynamic>;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: const CircleAvatar(backgroundColor: Colors.redAccent, child: Icon(Icons.campaign, color: Colors.white)),
                  title: Text(d['text'] ?? ""),
                  subtitle: const Text("Tap to view details", style: TextStyle(fontSize: 11, color: Colors.white54)),
                  onTap: () async {
                    if (d['eventId'] != null) {
                      var ev = await FirebaseFirestore.instance.collection('events').doc(d['eventId']).get();
                      if (ev.exists && context.mounted) {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => EventDetailScreen(eventId: d['eventId'], eventData: ev.data()!)));
                      }
                    }
                  },
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

// --- 9. ABOUT SCREEN ---
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("About")),
      body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text("CLEVENT", style: GoogleFonts.exo2(fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: 5)),
        const Text("Be Event Ready. Be Clevent.", style: TextStyle(color: Colors.white54)),
        const SizedBox(height: 40),
        const Text("Developed by Carl Toston", style: TextStyle(fontSize: 18, color: Colors.white70)),
        const Text("v3.5.0 Stable Pro", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
      ])),
    );
  }
}