import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';

void main() {
  runApp(const DrawingApp());
}

/// ================= USER MODEL =================
class User {
  final String id;
  final String name;
  final String email;
  final String avatarUrl;

  User({required this.id, required this.name, required this.email, required this.avatarUrl});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'email': email, 'avatarUrl': avatarUrl};

  factory User.fromMap(Map<String, dynamic> map) =>
      User(id: map['id'], name: map['name'], email: map['email'], avatarUrl: map['avatarUrl']);
}

/// ================= AUTH SERVICE =================
class AuthService {
  static const _usersKey = 'users_map';
  static const _currentUserKey = 'current_user_email';
  static AuthService? _instance;
  final SharedPreferences _prefs;

  AuthService._(this._prefs);
  static Future<AuthService> getInstance() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = AuthService._(prefs);
    return _instance!;
  }

  String _generateAvatarUrl(String email) => 'https://robohash.org/${Uri.encodeComponent(email)}.png?size=200x200';

  Future<String?> register({required String name, required String email, required String password}) async {
    final usersJson = _prefs.getString(_usersKey);
    final Map<String, dynamic> users = usersJson == null ? {} : jsonDecode(usersJson);
    if (users.containsKey(email)) return 'Email already exists';
    final id = const Uuid().v4();
    final user = User(id: id, name: name, email: email, avatarUrl: _generateAvatarUrl(email));
    users[email] = {'password': password, 'user': user.toMap()};
    await _prefs.setString(_usersKey, jsonEncode(users));
    await _prefs.setString(_currentUserKey, email);
    return null;
  }

  Future<String?> login({required String email, required String password}) async {
    final usersJson = _prefs.getString(_usersKey);
    if (usersJson == null) return 'No registered users';
    final Map<String, dynamic> users = jsonDecode(usersJson);
    if (!users.containsKey(email)) return 'No account found for this email';
    if (users[email]['password'] != password) return 'Incorrect password';
    await _prefs.setString(_currentUserKey, email);
    return null;
  }

  Future<void> logout() async => await _prefs.remove(_currentUserKey);

  Future<User?> getCurrentUser() async {
    final email = _prefs.getString(_currentUserKey);
    if (email == null) return null;
    final usersJson = _prefs.getString(_usersKey);
    if (usersJson == null) return null;
    final Map<String, dynamic> users = jsonDecode(usersJson);
    if (!users.containsKey(email)) return null;
    return User.fromMap(Map<String, dynamic>.from(users[email]['user']));
  }

  Future<String?> resetPassword(String email, String newPassword) async {
    final usersJson = _prefs.getString(_usersKey);
    if (usersJson == null) return 'No users';
    final Map<String, dynamic> users = jsonDecode(usersJson);
    if (!users.containsKey(email)) return 'Email not found';
    users[email]['password'] = newPassword;
    await _prefs.setString(_usersKey, jsonEncode(users));
    return null;
  }
}

/// ================= APP THEMES =================
class AppThemes {
  static final List<DrawingTheme> themes = [
    DrawingTheme(name: "Classic Light", bg: Colors.white, pen: Colors.black, icon: Icons.sunny),
    DrawingTheme(name: "Dark Mode", bg: Colors.grey.shade900, pen: Colors.white, icon: Icons.nightlight_round),
    DrawingTheme(name: "Ocean Blue", bg: Color(0xFF1e3a5f), pen: Color(0xFF64b5f6), icon: Icons.water),
    DrawingTheme(name: "Sunset", bg: Color(0xFFffeaa7), pen: Color(0xFFfd79a8), icon: Icons.wb_sunny),
    DrawingTheme(name: "Forest Green", bg: Color(0xFF27ae60), pen: Color(0xFFf1c40f), icon: Icons.forest),
    DrawingTheme(name: "Purple Dream", bg: Color(0xFF6c5ce7), pen: Color(0xFFffeaa7), icon: Icons.auto_awesome),
    DrawingTheme(name: "Neon Night", bg: Colors.black, pen: Color(0xFF00ff41), icon: Icons.flash_on),
    DrawingTheme(name: "Pastel Pink", bg: Color(0xFFffeaf3), pen: Color(0xFFff6b9d), icon: Icons.favorite),
  ];
}

class DrawingTheme {
  final String name;
  final Color bg;
  final Color pen;
  final IconData icon;
  DrawingTheme({required this.name, required this.bg, required this.pen, required this.icon});
}

/// ================= ROOT APP =================
class DrawingApp extends StatelessWidget {
  const DrawingApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Hamiltonian Drawing App",
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// ================= AUTH GATE =================
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with SingleTickerProviderStateMixin {
  User? currentUser;
  bool loading = true;
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _loadUser();
  }

  Future<void> _loadUser() async {
    final auth = await AuthService.getInstance();
    final user = await auth.getCurrentUser();
    setState(() {
      currentUser = user;
      loading = false;
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TweenAnimationBuilder(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(seconds: 2),
                builder: (context, double value, child) {
                  return Transform.rotate(
                    angle: value * 6.28,
                    child: child,
                  );
                },
                child: Icon(Icons.palette, size: 60, color: Colors.deepPurple),
              ),
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }
    return FadeTransition(
      opacity: _fadeAnimation,
      child: currentUser == null ? const LoginPage() : DrawingHomePage(user: currentUser!),
    );
  }
}

/// ================= LOGIN PAGE =================
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final emailCtl = TextEditingController();
  final passCtl = TextEditingController();
  bool loading = false;
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => loading = true);
    final auth = await AuthService.getInstance();
    final err = await auth.login(email: emailCtl.text.trim(), password: passCtl.text);
    setState(() => loading = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    final user = await auth.getCurrentUser();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => DrawingHomePage(user: user!),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade300, Colors.deepPurple.shade700],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: SlideTransition(
                position: _slideAnimation,
                child: Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _form,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Hero(
                            tag: 'app_logo',
                            child: Icon(Icons.palette, size: 80, color: Colors.deepPurple),
                          ),
                          const SizedBox(height: 16),
                          Text('Welcome Back', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: emailCtl,
                            decoration: InputDecoration(
                              labelText: 'Email',
                              prefixIcon: const Icon(Icons.email),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Email required';
                              if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(v)) return 'Enter valid email';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: passCtl,
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            obscureText: true,
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Password required';
                              if (v.length < 6) return 'At least 6 characters';
                              return null;
                            },
                          ),
                          const SizedBox(height: 24),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: loading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              child: loading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Text('Login', style: TextStyle(fontSize: 16)),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterPage())),
                                child: const Text('Register'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordPage())),
                                child: const Text('Forgot Password'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ================= REGISTER PAGE =================
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final nameCtl = TextEditingController();
  final emailCtl = TextEditingController();
  final passCtl = TextEditingController();
  final confirmCtl = TextEditingController();
  bool loading = false;

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    if (passCtl.text != confirmCtl.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match'), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    setState(() => loading = true);
    final auth = await AuthService.getInstance();
    final err = await auth.register(name: nameCtl.text.trim(), email: emailCtl.text.trim(), password: passCtl.text);
    setState(() => loading = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), behavior: SnackBarBehavior.floating));
      return;
    }
    final user = await auth.getCurrentUser();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => DrawingHomePage(user: user!)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Colors.blue.shade300, Colors.purple.shade700],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Hero(tag: 'app_logo', child: Icon(Icons.palette, size: 70, color: Colors.deepPurple)),
                        const SizedBox(height: 16),
                        Text('Create Account', style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: nameCtl,
                          decoration: InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: const Icon(Icons.person),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (v) => v == null || v.isEmpty ? 'Name required' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: emailCtl,
                          decoration: InputDecoration(
                            labelText: 'Email',
                            prefixIcon: const Icon(Icons.email),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Email required';
                            if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(v)) return 'Enter valid email';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: passCtl,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          obscureText: true,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Password required';
                            if (v.length < 6) return 'At least 6 characters';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: confirmCtl,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          obscureText: true,
                          validator: (v) => v == null || v.isEmpty ? 'Confirm password' : null,
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: loading ? null : _register,
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: loading
                                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Text('Register', style: TextStyle(fontSize: 16)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Already have an account? Login'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ================= FORGOT PASSWORD PAGE =================
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final emailCtl = TextEditingController();
  final passCtl = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool loading = false;

  Future<void> _reset() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => loading = true);
    final auth = await AuthService.getInstance();
    final err = await auth.resetPassword(emailCtl.text.trim(), passCtl.text);
    setState(() => loading = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), behavior: SnackBarBehavior.floating));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Password reset successful'), behavior: SnackBarBehavior.floating),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password'), elevation: 0),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.orange.shade300, Colors.red.shade700],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_reset, size: 70, color: Colors.orange),
                      const SizedBox(height: 16),
                      Text('Reset Password', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: emailCtl,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.email),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (v) => v == null || v.isEmpty ? 'Email required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: passCtl,
                        decoration: InputDecoration(
                          labelText: 'New Password',
                          prefixIcon: const Icon(Icons.lock),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        obscureText: true,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Password required';
                          if (v.length < 6) return 'At least 6 characters';
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: loading ? null : _reset,
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: loading
                              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Reset', style: TextStyle(fontSize: 16)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ================= DRAWING HOME PAGE =================
class DrawingHomePage extends StatefulWidget {
  final User user;
  const DrawingHomePage({super.key, required this.user});
  @override
  State<DrawingHomePage> createState() => _DrawingHomePageState();
}

class _DrawingHomePageState extends State<DrawingHomePage> with TickerProviderStateMixin {
  List<DrawnLine> lines = [];
  List<TextElement> texts = [];
  List<dynamic> redoStack = [];
  Color selectedColor = Colors.black;
  double strokeWidth = 4.0;
  String selectedFont = "Roboto";
  double fontSize = 24.0;
  bool eraserMode = false;
  Color backgroundColor = Colors.white;
  String? backgroundImage;
  int? selectedTextIndex;
  final List<String> fontOptions = ["Roboto", "Courier", "Verdana", "Lato", "Oswald"];
  
  late AnimationController _fabController;
  late Animation<double> _fabAnimation;

  @override
  void initState() {
    super.initState();
    _fabController = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
    _fabAnimation = CurvedAnimation(parent: _fabController, curve: Curves.easeInOut);
    _fabController.forward();
  }

  @override
  void dispose() {
    _fabController.dispose();
    super.dispose();
  }

  void selectColor() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Pick a Pen Color"),
        content: SingleChildScrollView(
          child: BlockPicker(
            pickerColor: selectedColor,
            onColorChanged: (c) => setState(() => selectedColor = c),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      ),
    );
  }

  void selectBackgroundColor() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Pick Background Color"),
        content: SingleChildScrollView(
          child: BlockPicker(
            pickerColor: backgroundColor,
            onColorChanged: (c) {
              setState(() {
                backgroundColor = c;
                backgroundImage = null;
              });
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      ),
    );
  }

  void showThemeSelector() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text('Choose Theme', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                ),
                itemCount: AppThemes.themes.length,
                itemBuilder: (context, index) {
                  final theme = AppThemes.themes[index];
                  return InkWell(
                    onTap: () {
                      setState(() {
                        backgroundColor = theme.bg;
                        selectedColor = theme.pen;
                        backgroundImage = null;
                      });
                      Navigator.pop(context);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      decoration: BoxDecoration(
                        color: theme.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(theme.icon, color: theme.pen, size: 32),
                          const SizedBox(height: 8),
                          Text(
                            theme.name,
                            style: TextStyle(color: theme.pen, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void clearCanvas() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear Canvas'),
        content: const Text('Are you sure you want to clear everything?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              setState(() {
                lines.clear();
                texts.clear();
                redoStack.clear();
              });
              Navigator.pop(context);
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void undo() {
    if (lines.isNotEmpty) {
      setState(() => redoStack.add(lines.removeLast()));
    } else if (texts.isNotEmpty) {
      setState(() => redoStack.add(texts.removeLast()));
    }
  }

  void redo() {
    if (redoStack.isNotEmpty) {
      var last = redoStack.removeLast();
      setState(() {
        if (last is DrawnLine) lines.add(last);
        if (last is TextElement) texts.add(last);
      });
    }
  }

  void addText() {
    TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.text_fields, color: selectedColor),
            const SizedBox(width: 8),
            const Text("Add Text"),
          ],
        ),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: "Enter your text",
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(child: const Text("Cancel"), onPressed: () => Navigator.of(context).pop()),
          ElevatedButton(
            child: const Text("Add"),
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  texts.add(TextElement(
                    text: controller.text,
                    position: const Offset(100, 100),
                    color: selectedColor,
                    font: selectedFont,
                    size: fontSize,
                  ));
                });
              }
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  Future<void> logout() async {
    final auth = await AuthService.getInstance();
    await auth.logout();
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const LoginPage(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: Drawer(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.deepPurple.shade400, Colors.deepPurple.shade800],
            ),
          ),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              UserAccountsDrawerHeader(
                decoration: BoxDecoration(color: Colors.transparent),
                accountName: Text(widget.user.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                accountEmail: Text(widget.user.email),
                currentAccountPicture: Hero(
                  tag: 'user_avatar',
                  child: CircleAvatar(
                    backgroundImage: NetworkImage(widget.user.avatarUrl),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              _buildDrawerItem(Icons.palette, "Themes", () {
                Navigator.pop(context);
                showThemeSelector();
              }),
              _buildDrawerItem(Icons.color_lens, "Pen Color", selectColor),
              _buildDrawerItem(Icons.format_color_fill, "Background Color", selectBackgroundColor),
              const Divider(color: Colors.white24),
              _buildDrawerItem(Icons.text_fields, "Add Text", addText),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.brush, color: Colors.white70, size: 20),
                        const SizedBox(width: 12),
                        Text('Stroke: ${strokeWidth.toInt()}', style: const TextStyle(color: Colors.white)),
                      ],
                    ),
                    Slider(
                      min: 1,
                      max: 50,
                      value: strokeWidth,
                      activeColor: Colors.white,
                      inactiveColor: Colors.white24,
                      onChanged: (v) => setState(() => strokeWidth = v),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.format_size, color: Colors.white70, size: 20),
                        const SizedBox(width: 12),
                        Text('Font Size: ${fontSize.toInt()}', style: const TextStyle(color: Colors.white)),
                      ],
                    ),
                    Slider(
                      min: 12,
                      max: 72,
                      value: fontSize,
                      activeColor: Colors.white,
                      inactiveColor: Colors.white24,
                      onChanged: (v) => setState(() => fontSize = v),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.font_download, color: Colors.white70, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<String>(
                        value: selectedFont,
                        isExpanded: true,
                        dropdownColor: Colors.deepPurple.shade700,
                        style: const TextStyle(color: Colors.white),
                        items: fontOptions.map((f) => DropdownMenuItem(
                          value: f,
                          child: Text(f, style: TextStyle(fontFamily: f, color: Colors.white)),
                        )).toList(),
                        onChanged: (f) => setState(() => selectedFont = f!),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white24),
              _buildDrawerItem(Icons.auto_fix_high, eraserMode ? "Pen Mode" : "Eraser Mode", () {
                setState(() => eraserMode = !eraserMode);
              }),
              _buildDrawerItem(Icons.delete_sweep, "Clear Canvas", clearCanvas),
              const Divider(color: Colors.white24),
              _buildDrawerItem(Icons.logout, "Logout", logout),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: const Text("Drawing Canvas"),
        elevation: 0,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.deepPurple.shade400, Colors.deepPurple.shade700],
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: lines.isEmpty && texts.isEmpty ? null : undo,
            tooltip: 'Undo',
          ),
          IconButton(
            icon: const Icon(Icons.redo),
            onPressed: redoStack.isEmpty ? null : redo,
            tooltip: 'Redo',
          ),
        ],
      ),
      body: GestureDetector(
        onPanStart: (details) {
          for (int i = 0; i < texts.length; i++) {
            if (texts[i].getRect().contains(details.localPosition)) {
              selectedTextIndex = i;
              return;
            }
          }
          selectedTextIndex = null;
          lines.add(DrawnLine(
            points: [details.localPosition],
            color: eraserMode ? backgroundColor : selectedColor,
            width: strokeWidth,
          ));
          setState(() {});
        },
        onPanUpdate: (details) {
          if (selectedTextIndex != null) {
            texts[selectedTextIndex!] = texts[selectedTextIndex!].copyWith(position: details.localPosition);
          } else {
            lines.last.points.add(details.localPosition);
          }
          setState(() {});
        },
        onPanEnd: (_) => selectedTextIndex = null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          child: Stack(
            children: [
              if (backgroundImage != null)
                Positioned.fill(
                  child: Image.network(backgroundImage!, fit: BoxFit.cover),
                )
              else
                AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  color: backgroundColor,
                ),
              CustomPaint(
                painter: DrawingPainter(
                  lines: lines,
                  texts: texts,
                  backgroundColor: Colors.transparent,
                ),
                size: Size.infinite,
              ),
              if (eraserMode)
                Positioned(
                  top: 16,
                  right: 16,
                  child: AnimatedOpacity(
                    opacity: 1.0,
                    duration: const Duration(milliseconds: 300),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_fix_high, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          const Text('Eraser Mode', style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          ScaleTransition(
            scale: _fabAnimation,
            child: FloatingActionButton(
              heroTag: 'theme',
              onPressed: showThemeSelector,
              backgroundColor: Colors.deepPurple,
              child: const Icon(Icons.palette),
            ),
          ),
          const SizedBox(height: 12),
          ScaleTransition(
            scale: _fabAnimation,
            child: FloatingActionButton(
              heroTag: 'text',
              onPressed: addText,
              backgroundColor: Colors.blue,
              child: const Icon(Icons.text_fields),
            ),
          ),
          const SizedBox(height: 12),
          ScaleTransition(
            scale: _fabAnimation,
            child: FloatingActionButton(
              heroTag: 'color',
              onPressed: selectColor,
              backgroundColor: selectedColor,
              child: Icon(Icons.color_lens, color: selectedColor.computeLuminance() > 0.5 ? Colors.black : Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.white70),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
      hoverColor: Colors.white24,
    );
  }
}

/// ================= DRAWING MODELS =================
class DrawnLine {
  List<Offset> points;
  Color color;
  double width;
  DrawnLine({required this.points, required this.color, required this.width});
}

class TextElement {
  final String text;
  final Offset position;
  final Color color;
  final String font;
  final double size;

  TextElement({
    required this.text,
    required this.position,
    required this.color,
    required this.font,
    required this.size,
  });

  TextElement copyWith({Offset? position}) => TextElement(
    text: text,
    position: position ?? this.position,
    color: color,
    font: font,
    size: size,
  );

  Rect getRect() {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: font, color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )..layout();
    return Rect.fromLTWH(position.dx, position.dy, tp.width, tp.height);
  }
}

/// ================= DRAWING PAINTER =================
class DrawingPainter extends CustomPainter {
  final List<DrawnLine> lines;
  final List<TextElement> texts;
  final Color backgroundColor;

  DrawingPainter({
    required this.lines,
    required this.texts,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (var line in lines) {
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = line.width
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      for (int i = 0; i < line.points.length - 1; i++) {
        canvas.drawLine(line.points[i], line.points[i + 1], paint);
      }
    }
    for (var t in texts) {
      final tp = TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(fontFamily: t.font, color: t.color, fontSize: t.size),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, t.position);
    }
  }

  @override
  bool shouldRepaint(DrawingPainter old) => true;
}