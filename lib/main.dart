import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'journey.dart';

typedef Data = Map<String, dynamic>;
typedef Doc = DocumentSnapshot<Data>;
const ink = Color(0xff102e3c);
const teal = Color(0xff006e70);
const orange = Color(0xffffb53c);
const defaults = [
  'Towing',
  'Mobile mechanic',
  'Tyre repair',
  'Battery service',
];
const project = String.fromEnvironment('PROJECT_ID');
final db = FirebaseFirestore.instance;
final auth = FirebaseAuth.instance;
CollectionReference<Data> records(String path) => db.collection(path);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (project.isNotEmpty) {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: const String.fromEnvironment('API_KEY'),
        appId: kIsWeb
            ? const String.fromEnvironment('APP_ID')
            : '1:765594826797:android:834b49d37f2a825be9e0a4',
        messagingSenderId: const String.fromEnvironment('SENDER_ID'),
        projectId: project,
        authDomain: '$project.firebaseapp.com',
      ),
    );
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TowFinder',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: teal, primary: teal),
        scaffoldBackgroundColor: const Color(0xfff2f5f7),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12))),
          filled: true,
          fillColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
      home: const Home(),
    ),
  );
}

double distance(GeoPoint a, GeoPoint b) {
  const rad = math.pi / 180;
  final h = math.pow(math.sin((a.latitude - b.latitude) * rad / 2), 2) +
      math.cos(a.latitude * rad) *
          math.cos(b.latitude * rad) *
          math.pow(math.sin((a.longitude - b.longitude) * rad / 2), 2);
  return 12742 * math.asin(math.sqrt(h.clamp(0, 1)));
}

Widget panel(List<Widget> children) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xffdce6e3)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0c102e3c), blurRadius: 18, offset: Offset(0, 6))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
Widget heading(String value) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        value,
        style: const TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.bold,
          color: ink,
        ),
      ),
    );
Widget field(
  TextEditingController controller,
  String label, {
  bool secret = false,
}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        obscureText: secret,
        maxLength: secret ? null : 200,
        decoration: InputDecoration(
            labelText: label,
            counterText: '',
            prefixIcon: secret
                ? const Icon(Icons.lock_outline)
                : label == 'Email address'
                    ? const Icon(Icons.mail_outline)
                    : null),
        keyboardType: label == 'Email address'
            ? TextInputType.emailAddress
            : TextInputType.text,
      ),
    );
Widget watch<T>(Stream<T> stream, Widget Function(T) render) =>
    StreamBuilder<T>(
      stream: stream,
      builder: (_, snap) {
        if (snap.hasError)
          return const Text('Access denied or connection unavailable.');
        if (!snap.hasData) return const LinearProgressIndicator();
        return render(snap.requireData);
      },
    );
Widget list(Query<Data> query, Widget Function(List<Doc>) render) =>
    watch(query.snapshots(), (result) => render(result.docs));

Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

const serviceIcons = [
  Icons.local_shipping_rounded,
  Icons.build_rounded,
  Icons.tire_repair,
  Icons.battery_charging_full_rounded,
];

IconData serviceIcon(String service) {
  final index = defaults.indexOf(service);
  return index < 0 ? Icons.person_outline : serviceIcons[index];
}

Widget serviceGrid(
    List<String> choices, String active, ValueChanged<String> select) {
  return LayoutBuilder(builder: (context, box) {
    final count = box.maxWidth < 600 ? 2 : 4;
    final width = (box.maxWidth - 12 * (count - 1)) / count;
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final item in choices)
        Semantics(
          selected: item == active,
          button: true,
          child: SizedBox(
            width: width,
            height: count == 2 ? 132 : 166,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(fit: StackFit.expand, children: [
                if (defaults.contains(item))
                  AnimatedScale(
                    duration: motion(context, 380),
                    curve: Curves.easeOutCubic,
                    scale: active == item ? 1.08 : 1,
                    child: ClipRect(
                        child: FittedBox(
                            fit: BoxFit.cover,
                            child: SizedBox(
                                width: 768,
                                height: 512,
                                child: OverflowBox(
                                  minWidth: 1536,
                                  maxWidth: 1536,
                                  minHeight: 1024,
                                  maxHeight: 1024,
                                  alignment: Alignment(
                                      defaults.indexOf(item).isEven ? -1 : 1,
                                      defaults.indexOf(item) < 2 ? -1 : 1),
                                  child: Image.asset('assets/services.png',
                                      fit: BoxFit.cover),
                                )))),
                  ),
                AnimatedContainer(
                    duration: motion(context, 220),
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        active == item
                            ? const Color(0x55007676)
                            : const Color(0x10071c29),
                        active == item
                            ? const Color(0xff006365)
                            : const Color(0xf2092230)
                      ],
                    ))),
                Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => select(item),
                      child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Align(
                                  alignment: Alignment.topRight,
                                  child: AnimatedSwitcher(
                                    duration: motion(context, 220),
                                    child: active == item
                                        ? const CircleAvatar(
                                            radius: 14,
                                            backgroundColor: orange,
                                            child: Icon(Icons.check_rounded,
                                                size: 19, color: ink))
                                        : const SizedBox(height: 28),
                                  )),
                              const Spacer(),
                              Icon(serviceIcon(item),
                                  size: 24,
                                  color:
                                      active == item ? orange : Colors.white),
                              const SizedBox(height: 5),
                              Text(item,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15)),
                            ],
                          )),
                    )),
              ]),
            ),
          ),
        ),
    ]);
  });
}

Widget dashboardBanner(
        String title, String subtitle, Widget detail, bool provider) =>
    ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(children: [
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          colors: provider
                              ? [ink, const Color(0xff275270)]
                              : [
                                  const Color(0xff004f57),
                                  const Color(0xff008a83)
                                ])))),
          const Positioned(
              right: -70,
              top: -130,
              child: Icon(Icons.route_rounded,
                  size: 360, color: Color(0x19ffffff))),
          Padding(
              padding: const EdgeInsets.all(24),
              child: Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(subtitle,
                          style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                              fontSize: 14)),
                      const SizedBox(height: 7),
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 26,
                              letterSpacing: -.6)),
                      const SizedBox(height: 9),
                      detail,
                    ])),
                const SizedBox(width: 12),
                CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0x22ffffff),
                    child: Icon(
                        provider
                            ? Icons.local_shipping_rounded
                            : Icons.near_me_rounded,
                        color: orange,
                        size: 36)),
              ])),
        ]));

Widget requestHeader(String name, String service, String status) {
  final complete = status == 'Completed';
  final closed = status == 'Rejected' || status == 'Cancelled';
  final color = closed
      ? const Color(0xff9c3636)
      : status == 'Pending' || status == 'Request sent'
          ? const Color(0xff8d5001)
          : teal;
  return Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xffe2f3f0),
              child: Icon(serviceIcon(service), color: teal)),
          const SizedBox(width: 12),
          Flexible(
              child: Text(name,
                  style: const TextStyle(
                      color: ink, fontWeight: FontWeight.w800, fontSize: 20))),
        ]),
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
                color: color.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(30)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                  complete
                      ? Icons.check_circle
                      : closed
                          ? Icons.cancel
                          : Icons.circle,
                  size: 13,
                  color: color),
              const SizedBox(width: 7),
              Flexible(
                  child: Text(status,
                      style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.w700))),
            ])),
      ]);
}

Widget requestProgress(BuildContext context, int stage) => Row(children: [
      for (int i = 1; i <= 5; i++)
        Expanded(
            child: AnimatedContainer(
          height: 6,
          margin: const EdgeInsets.only(right: 4),
          duration: motion(context, 350),
          decoration: BoxDecoration(
              color: stage >= i ? teal : const Color(0xffe3ecef),
              borderRadius: BorderRadius.circular(6)),
        )),
    ]);

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) {
    if (project.isEmpty)
      return const Scaffold(
          body: Center(
              child: Text('Firebase configuration required. See README.md.')));
    return StreamBuilder<User?>(
        stream: auth.authStateChanges(),
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          final user = snapshot.data;
          final workspace = Workspace(key: ValueKey(user?.uid), uid: user?.uid);
          if (user == null)
            return Scaffold(
                backgroundColor: Colors.white,
                body: SafeArea(child: workspace));
          return Scaffold(
            appBar: AppBar(
                backgroundColor: ink,
                foregroundColor: Colors.white,
                title: const Row(children: [
                  Icon(Icons.local_shipping_rounded, color: orange),
                  SizedBox(width: 10),
                  Text('TowFinder')
                ]),
                actions: [
                  TextButton(
                      onPressed: auth.signOut,
                      child: const Text('Sign out',
                          style: TextStyle(color: Colors.white)))
                ]),
            body: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: workspace))),
          );
        });
  }
}

class Workspace extends StatefulWidget {
  final String? uid;
  const Workspace({super.key, required this.uid});
  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  final email = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController();
  final vehicle = TextEditingController(),
      phone = TextEditingController(),
      issue = TextEditingController();
  String role = 'Customer', service = defaults.first;
  bool signup = false, busy = false;
  int page = 0;
  GeoPoint? point;
  String get uid => widget.uid!;
  void message(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } on FirebaseException catch (e) {
      message(e.message ?? e.code);
    } catch (e) {
      message('Unable to finish. Check the details and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget button(String title, Future<void> Function() action) => FilledButton(
        onPressed: busy ? null : () => run(action),
        child: Text(title),
      );
  Future<String?> ask(String title, String label) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: field(controller, label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty)
                Navigator.pop(dialog, controller.text.trim());
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return result;
  }

  bool started = false;

  int slide = 0;
  Timer? slideTimer;
  bool paused = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    scheduleSlide();
  }

  void scheduleSlide() {
    slideTimer?.cancel();
    if (widget.uid != null ||
        started ||
        paused ||
        MediaQuery.disableAnimationsOf(context)) return;
    slideTimer = Timer(const Duration(seconds: 5), () => showSlide(slide + 1));
  }

  void showSlide(int index) {
    setState(() => slide = index % headlines.length);
    scheduleSlide();
  }

  static const headlines = [
    'Back on the road.',
    'Flat tyre?',
    'Battery trouble?'
  ];
  static const explanations = [
    'Find a nearby tow truck and get a quote before you book.',
    'Find a tyre technician who can come to your location.',
    'Request a jump-start or a battery check wherever you are.',
  ];

  Widget welcome() {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final image = Image.asset(
        slide == 0 ? 'assets/road.png' : 'assets/repairs.png',
        fit: BoxFit.cover,
        alignment: const Alignment(0, .3));
    return Stack(fit: StackFit.expand, children: [
      AnimatedSwitcher(
        duration: motion(context, 650),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(slide),
          duration: motion(context, 2800),
          tween: Tween(begin: 1.08, end: 1),
          curve: Curves.easeOutCubic,
          builder: (_, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: SizedBox.expand(
              child: slide == 0
                  ? image
                  : ClipRect(
                      child: LayoutBuilder(
                          builder: (_, box) => OverflowBox(
                                alignment: slide == 1
                                    ? Alignment.centerLeft
                                    : Alignment.centerRight,
                                minWidth: box.maxWidth * 2,
                                maxWidth: box.maxWidth * 2,
                                child: image,
                              )),
                    )),
        ),
      ),
      DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(
        begin: compact ? Alignment.topCenter : Alignment.centerRight,
        end: compact ? Alignment.bottomCenter : Alignment.centerLeft,
        colors: const [Color(0x26081825), Color(0x60081825), Color(0xf5081825)],
        stops: const [0, .45, 1],
      ))),
      LayoutBuilder(
          builder: (_, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: compact ? 24 : box.maxWidth * .075,
                        vertical: 30),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [
                            Icon(Icons.local_shipping_rounded,
                                color: orange, size: 34),
                            SizedBox(width: 10),
                            Text('TowFinder',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -.8)),
                          ]),
                          SizedBox(height: compact ? 120 : 70),
                          ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 490),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    AnimatedSwitcher(
                                        duration: motion(context, 380),
                                        layoutBuilder: (current, previous) =>
                                            Stack(
                                                alignment: Alignment.bottomLeft,
                                                children: [
                                                  ...previous,
                                                  if (current != null) current
                                                ]),
                                        child: Column(
                                            key: ValueKey(slide),
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(headlines[slide],
                                                  style: TextStyle(
                                                      fontSize:
                                                          compact ? 42 : 64,
                                                      color: Colors.white,
                                                      height: 1.05,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      letterSpacing: -1.8)),
                                              const SizedBox(height: 16),
                                              Text(explanations[slide],
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 18,
                                                      height: 1.45)),
                                            ])),
                                    const SizedBox(height: 24),
                                    Row(children: [
                                      for (int i = 0; i < headlines.length; i++)
                                        Semantics(
                                            selected: i == slide,
                                            button: true,
                                            label: headlines[i],
                                            child: InkWell(
                                                onTap: () => showSlide(i),
                                                child: SizedBox(
                                                    height: 44,
                                                    width: 52,
                                                    child: Center(
                                                        child:
                                                            AnimatedContainer(
                                                      duration:
                                                          motion(context, 280),
                                                      width:
                                                          i == slide ? 42 : 24,
                                                      height: 6,
                                                      decoration: BoxDecoration(
                                                          color: i == slide
                                                              ? orange
                                                              : Colors.white54,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6)),
                                                    ))))),
                                      const SizedBox(width: 10),
                                      IconButton(
                                          tooltip: 'Next image',
                                          color: Colors.white,
                                          icon: const Icon(
                                              Icons.arrow_forward_ios_rounded),
                                          onPressed: () =>
                                              showSlide(slide + 1)),
                                      if (!MediaQuery.disableAnimationsOf(
                                          context))
                                        IconButton(
                                          tooltip: paused
                                              ? 'Play slideshow'
                                              : 'Pause slideshow',
                                          color: Colors.white,
                                          icon: Icon(paused
                                              ? Icons.play_arrow_rounded
                                              : Icons.pause_rounded),
                                          onPressed: () {
                                            setState(() => paused = !paused);
                                            scheduleSlide();
                                          },
                                        ),
                                    ]),
                                    const SizedBox(height: 24),
                                    SizedBox(
                                        width: compact ? double.infinity : 250,
                                        child: FilledButton.icon(
                                          style: FilledButton.styleFrom(
                                              backgroundColor: orange,
                                              foregroundColor: ink),
                                          iconAlignment: IconAlignment.end,
                                          icon: const Icon(
                                              Icons.arrow_forward_rounded),
                                          label: const Text('Get started',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 17)),
                                          onPressed: () => setState(() {
                                            started = true;
                                            signup = false;
                                            slideTimer?.cancel();
                                          }),
                                        )),
                                  ])),
                          const SizedBox(height: 30),
                          const Row(children: [
                            Icon(Icons.location_on_rounded,
                                color: orange, size: 20),
                            SizedBox(width: 6),
                            Text('Sri Lanka',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))
                          ]),
                        ]),
                  ),
                ),
              )),
    ]);
  }

  Widget login(bool setup) {
    if (!started && !setup) return welcome();
    final form =
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Icon(Icons.local_shipping_rounded, color: teal, size: 32),
        const SizedBox(width: 10),
        const Text('TowFinder',
            style: TextStyle(
                color: ink,
                fontSize: 23,
                fontWeight: FontWeight.w900,
                letterSpacing: -.8)),
        const Spacer(),
        if (!setup)
          IconButton(
              tooltip: 'Welcome',
              onPressed: () {
                setState(() => started = false);
                scheduleSlide();
              },
              icon: const Icon(Icons.arrow_back_rounded)),
      ]),
      const SizedBox(height: 28),
      ...[
        Text(
            setup
                ? 'Complete your profile'
                : signup
                    ? 'Create your account'
                    : 'Sign in',
            style: const TextStyle(
                color: ink,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -1)),
        const SizedBox(height: 22),
        if (signup || setup) ...[
          const Text('How will you use TowFinder?',
              style: TextStyle(
                  color: ink, fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 12),
          Row(children: [
            for (final option in ['Customer', 'Provider']) ...[
              if (option == 'Provider') const SizedBox(width: 12),
              Expanded(
                  child: Semantics(
                      selected: role == option,
                      button: true,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => setState(() => role = option),
                          borderRadius: BorderRadius.circular(18),
                          child: AnimatedContainer(
                            duration: motion(context, 300),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: role == option
                                    ? ink
                                    : const Color(0xffedf3f5),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: role == option
                                        ? ink
                                        : const Color(0xffd7e2e6))),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    Icon(
                                        option == 'Customer'
                                            ? Icons.directions_car_rounded
                                            : Icons.local_shipping_rounded,
                                        color: role == option ? orange : teal,
                                        size: 28),
                                    const Spacer(),
                                    AnimatedSwitcher(
                                        duration: motion(context, 220),
                                        child: Icon(
                                            role == option
                                                ? Icons.check_circle
                                                : Icons.radio_button_unchecked,
                                            key: ValueKey(role == option),
                                            size: 20,
                                            color: role == option
                                                ? orange
                                                : teal)),
                                  ]),
                                  const SizedBox(height: 14),
                                  Text(option,
                                      style: TextStyle(
                                          color: role == option
                                              ? Colors.white
                                              : ink,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text(
                                      option == 'Customer'
                                          ? 'I need help'
                                          : 'I offer services',
                                      style: TextStyle(
                                          color: role == option
                                              ? Colors.white70
                                              : ink,
                                          fontSize: 13)),
                                ]),
                          ),
                        ),
                      ))),
            ],
          ]),
          const SizedBox(height: 20),
          field(name, 'Full name'),
        ],
        if (!setup) ...[
          field(email, 'Email address'),
          field(password, 'Password', secret: true),
          if (!signup)
            Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                            final address = email.text.trim();
                            if (address.isEmpty) {
                              message('Enter your email address first.');
                              return;
                            }
                            await auth.sendPasswordResetEmail(email: address);
                            message(
                                'Check your email for a password reset link.');
                          }),
                  child: const Text('Forgot password?'),
                )),
        ],
        SizedBox(
            width: double.infinity,
            child: button(
              setup
                  ? 'Save profile'
                  : signup
                      ? 'Register'
                      : 'Sign in',
              () async {
                if (!setup && !signup) {
                  await auth.signInWithEmailAndPassword(
                    email: email.text.trim(),
                    password: password.text,
                  );
                  return;
                }
                if (name.text.trim().isEmpty) {
                  message('Enter your name');
                  return;
                }
                final id = setup
                    ? uid
                    : (await auth.createUserWithEmailAndPassword(
                        email: email.text.trim(),
                        password: password.text,
                      ))
                        .user!
                        .uid;
                await records('users').doc(id).set(
                    {'name': name.text.trim(), 'role': role, 'enabled': true});
              },
            )),
        if (!setup && !signup)
          Center(
              child: TextButton.icon(
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Try demo mode'),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute<void>(builder: (_) => const Demo())),
          )),
        if (!setup)
          TextButton(
            onPressed: () => setState(() => signup = !signup),
            child: Text(
              signup ? 'Already registered? Sign in' : 'Create an account',
            ),
          ),
      ]
    ]);
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 760;
      final photo = Stack(fit: StackFit.expand, children: [
        TweenAnimationBuilder<double>(
          duration: motion(context, 2400),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 1.12, end: 1),
          builder: (_, zoom, child) =>
              Transform.scale(scale: zoom, child: child),
          child: Image.asset('assets/road.png',
              fit: BoxFit.cover, alignment: const Alignment(0, .25)),
        ),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00071e2b), Color(0x12071e2b), Color(0xee071e2b)],
          stops: [0, .54, 1],
        ))),
        Positioned(
            left: compact ? 22 : 44,
            right: 20,
            bottom: compact ? 18 : 46,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.location_on_rounded, color: orange, size: 20),
                  SizedBox(width: 6),
                  Text('Sri Lanka',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700))
                ]),
                if (!compact) ...[
                  const SizedBox(height: 12),
                  const Text('Roadside assistance',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1)),
                  const SizedBox(height: 6),
                  const Text('Towing   /   Mechanic   /   Tyres   /   Battery',
                      style: TextStyle(color: Colors.white, fontSize: 15)),
                ],
              ],
            )),
      ]);
      final section = SingleChildScrollView(
        padding:
            EdgeInsets.symmetric(horizontal: compact ? 24 : 40, vertical: 28),
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              child: KeyedSubtree(key: ValueKey(signup), child: form)),
        )),
      );
      if (compact)
        return Column(children: [
          SizedBox(height: 120, child: photo),
          Expanded(child: section),
        ]);
      return Row(children: [
        Expanded(flex: 11, child: photo),
        Expanded(flex: 9, child: section),
      ]);
    });
  }

  Widget gps() => Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.my_location),
            label: const Text('Use my GPS location'),
            onPressed: () => run(() async {
              final location = await currentGps();
              if (mounted) setState(() => point = location);
            }),
          ),
          if (point != null)
            Text(
              '${point!.latitude.toStringAsFixed(5)}, ${point!.longitude.toStringAsFixed(5)}',
            ),
        ],
      );
  Widget categories() => list(records('categories'), (docs) {
        final choices =
            docs.isEmpty ? defaults : docs.map((d) => d.id).toList();
        if (!choices.contains(service)) service = choices.first;
        return serviceGrid(
            choices, service, (value) => setState(() => service = value));
      });
  Widget search() => Column(
        children: [
          panel([
            heading('What do you need?'),
            const SizedBox(height: 8),
            categories(),
            const SizedBox(height: 20),
            const Text('Your location',
                style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 10),
            gps(),
            const Divider(height: 32),
            OutlinedButton.icon(
                icon: const Icon(Icons.science_outlined),
                label: const Text('Test providers'),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => Demo(
                            initialService: defaults.contains(service)
                                ? defaults.indexOf(service)
                                : 0,
                            signedIn: true)))),
          ]),
          if (point != null)
            list(
              records('service_providers')
                  .where('available', isEqualTo: true)
                  .where('verified', isEqualTo: true)
                  .where('service', isEqualTo: service),
              (providers) {
                double km(Doc d) => distance(point!, d['base']);
                final nearby = providers.toList()
                  ..sort((a, b) => km(a).compareTo(km(b)));
                return Column(
                  children: [
                    if (providers.isEmpty)
                      const Text(
                        'No verified providers available for this service.',
                      ),
                    if (nearby.isNotEmpty)
                      heading('Closest available provider'),
                    for (final p in nearby.take(1))
                      panel([
                        requestHeader(p['name'], p['service'], 'Available'),
                        const SizedBox(height: 12),
                        Text(
                          '${km(p).toStringAsFixed(1)} km away  •  ${p['phone']}',
                        ),
                        list(
                          records('reviews').where('provider', isEqualTo: p.id),
                          (reviews) => Text(
                            reviews.isEmpty
                                ? 'No ratings yet'
                                : '★ ${(reviews.fold<int>(0, (n, r) => n + (r['stars'] as int)) / reviews.length).toStringAsFixed(1)} (${reviews.length})',
                          ),
                        ),
                        const SizedBox(height: 12),
                        button('Request assistance', () async {
                          final location = point!;
                          final saved =
                              await records('vehicles').doc(uid).get();
                          if (!mounted) return;
                          vehicle.text = saved.data()?['vehicle'] ?? '';
                          issue.clear();
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              title: Text('Request ${p['name']}'),
                              content: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    field(vehicle, 'Vehicle and registration'),
                                    field(issue, 'Breakdown details'),
                                    const Text(
                                      'Your GPS location becomes visible to this provider after acceptance.',
                                    ),
                                  ],
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dialog, true),
                                  child: const Text('Send request'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true) return;
                          if (vehicle.text.trim().isEmpty ||
                              issue.text.trim().isEmpty) {
                            message('Enter vehicle and breakdown details');
                            return;
                          }
                          final job = records('service_requests').doc();
                          final batch = db.batch();
                          batch.set(job, {
                            'customer': uid,
                            'provider': p.id,
                            'vehicle': vehicle.text.trim(),
                            'issue': issue.text.trim(),
                            'service': p['service'],
                            'status': 'Pending',
                            'created': FieldValue.serverTimestamp(),
                            'updated': FieldValue.serverTimestamp(),
                          });
                          batch.set(job.collection('private').doc('location'), {
                            'point': location,
                          });
                          batch.set(records('vehicles').doc(uid), {
                            'vehicle': vehicle.text.trim(),
                          });
                          await batch.commit();
                          if (mounted) setState(() => page = 1);
                        }),
                      ]),
                  ],
                );
              },
            ),
        ],
      );

  Widget profile(bool provider, Data user) => panel([
        requestHeader(user['name'], '', provider ? 'Provider' : 'Customer'),
        const SizedBox(height: 12),
        if (provider)
          watch(records('service_providers').doc(uid).snapshots(), (doc) {
            final data = doc.data();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data != null) ...[
                  Text(
                      '${data['name']} • ${data['service']} • ${data['phone']}'),
                  Text(data['verified'] ? 'Verified' : 'Awaiting verification'),
                  SwitchListTile(
                    title: const Text('Available for requests'),
                    subtitle: const Text(
                        'Going online shares your current position with customers.'),
                    value: data['available'],
                    onChanged: data['verified']
                        ? (value) => run(() async {
                              final position =
                                  value ? await currentGps() : null;
                              await doc.reference.update({
                                'available': value,
                                if (position != null) 'base': position
                              });
                            })
                        : null,
                  ),
                ],
                categories(),
                const SizedBox(height: 16),
                field(name, 'Business name'),
                field(phone, 'Phone number'),
                gps(),
                const SizedBox(height: 12),
                button('Save for verification', () async {
                  if (point == null ||
                      name.text.trim().isEmpty ||
                      phone.text.trim().isEmpty) {
                    message(
                      'Enter business details and set the service base with GPS.',
                    );
                    return;
                  }
                  await doc.reference.set({
                    'name': name.text.trim(),
                    'phone': phone.text.trim(),
                    'service': service,
                    'base': point,
                    'available': false,
                    'verified': false,
                  });
                  message('Saved. Turn on availability after verification.');
                }),
              ],
            );
          })
        else ...[
          watch(
            records('vehicles').doc(uid).snapshots(),
            (doc) => Text(doc.data()?['vehicle'] ?? 'Add a vehicle'),
          ),
          const SizedBox(height: 12),
          field(vehicle, 'Vehicle and registration'),
          button('Save vehicle', () async {
            await records('vehicles')
                .doc(uid)
                .set({'vehicle': vehicle.text.trim()});
            message('Vehicle saved');
          }),
        ],
        const Divider(),
        TextButton(
          onPressed: () => run(() async {
            final details = await ask('Report an issue', 'Describe the issue');
            if (details != null) {
              await records('reports')
                  .add({'owner': uid, 'issue': details, 'resolved': false});
              message('Report sent');
            }
          }),
          child: const Text('Report an issue'),
        ),
      ]);
  Widget jobs(bool provider) => list(
        records('service_requests')
            .where(provider ? 'provider' : 'customer', isEqualTo: uid),
        (jobs) {
          final history = jobs.toList()
            ..sort(
              (a, b) =>
                  ((b['created'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
                      .compareTo(
                (a['created'] as Timestamp?)?.millisecondsSinceEpoch ?? 0,
              ),
            );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading(provider ? 'Jobs and history' : 'Requests and history'),
              if (jobs.isEmpty)
                panel([
                  Center(
                      child: Column(children: [
                    const CircleAvatar(
                        radius: 34,
                        backgroundColor: Color(0xffe2f3f0),
                        child:
                            Icon(Icons.inbox_outlined, size: 36, color: teal)),
                    const SizedBox(height: 16),
                    heading(provider ? 'No incoming jobs' : 'No requests yet'),
                    Text(
                        provider
                            ? 'New requests will appear here when you are online.'
                            : 'Choose a service in Find help to send a request.',
                        textAlign: TextAlign.center),
                  ])),
                ]),
              for (final job in history) jobCard(job, provider),
            ],
          );
        },
      );
  Widget jobCard(Doc job, bool provider) {
    final data = job.data()!;
    final status = data['status'];
    Widget transition(String label, String next) => button(
          label,
          () => job.reference.update({
            'status': next,
            'updated': FieldValue.serverTimestamp(),
          }),
        );
    return panel([
      requestHeader(data['service'], data['service'], status),
      const SizedBox(height: 16),
      if (status != 'Cancelled' && status != 'Rejected') ...[
        requestProgress(
            context,
            ['Pending', 'Accepted', 'Approved', 'On the way', 'Completed']
                    .indexOf(status) +
                1),
        const SizedBox(height: 16),
      ],
      if (!provider)
        watch(records('service_providers').doc(data['provider']).snapshots(),
            (doc) => Text(doc.data()?['name'] ?? 'Assigned provider')),
      const SizedBox(height: 8),
      Text('${data['vehicle']}  ·  ${data['issue']}',
          style: const TextStyle(fontWeight: FontWeight.w600, color: ink)),
      if (data['created'] != null)
        Text(
          (data['created'] as Timestamp)
              .toDate()
              .toLocal()
              .toString()
              .split('.')
              .first,
        ),
      if (data['quote'] != null)
        Text(
          'Quotation  LKR ${data['quote']}',
          style: const TextStyle(
            fontSize: 18,
            color: teal,
            fontWeight: FontWeight.bold,
          ),
        ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          if (provider && status == 'Pending') ...[
            button('Accept and quote', () async {
              final value = await ask('Accept request', 'Amount in LKR');
              if (value == null) return;
              final amount = int.tryParse(value);
              if (amount == null || amount <= 0) {
                message('Enter a positive whole number');
                return;
              }
              await job.reference.update({
                'status': 'Accepted',
                'quote': amount,
                'updated': FieldValue.serverTimestamp(),
              });
            }),
            transition('Reject', 'Rejected'),
          ],
          if (!provider && status == 'Accepted')
            transition('Approve quote', 'Approved'),
          if (!provider && ['Pending', 'Accepted'].contains(status))
            transition('Cancel', 'Cancelled'),
          if (provider && status == 'Approved')
            transition('Start journey', 'On the way'),
          if (provider && status == 'On the way')
            transition('Complete', 'Completed'),
        ],
      ),
      if (['Accepted', 'Approved', 'On the way'].contains(status))
        LiveJourney(
            key: ValueKey(job.id),
            request: job.reference,
            provider: provider,
            travelling: status == 'On the way'),
      if (status == 'Completed')
        watch(records('reviews').doc(job.id).snapshots(), (review) {
          if (review.exists)
            return Text('★ ${review['stars']} / 5  •  ${review['comment']}');
          if (provider) return const Text('Awaiting review');
          return button('Rate service', () async {
            final value = await ask('Rate service', 'Stars from 1 to 5');
            if (value == null) return;
            final stars = int.tryParse(value);
            if (stars == null || stars < 1 || stars > 5) {
              message('Enter 1 to 5 stars');
              return;
            }
            final comment = await ask('Review', 'Your experience');
            if (comment != null)
              await review.reference.set({
                'provider': data['provider'],
                'stars': stars,
                'comment': comment,
              });
          });
        }),
    ]);
  }

  Widget admin() => Column(
        children: [
          panel([
            heading('Users'),
            list(
              records('users'),
              (docs) => Column(
                children: [
                  for (final d in docs)
                    SwitchListTile(
                      title: Text('${d['name']} • ${d['role']}'),
                      value: d['enabled'],
                      onChanged: d.id == uid
                          ? null
                          : (v) =>
                              run(() => d.reference.update({'enabled': v})),
                    ),
                ],
              ),
            ),
          ]),
          panel([
            heading('Provider verification'),
            list(
              records('service_providers'),
              (docs) => Column(
                children: [
                  for (final d in docs)
                    SwitchListTile(
                      title: Text('${d['name']} • ${d['service']}'),
                      subtitle: Text(d['phone']),
                      value: d['verified'],
                      onChanged: (v) =>
                          run(() => d.reference.update({'verified': v})),
                    ),
                ],
              ),
            ),
          ]),
          panel([
            heading('Services'),
            list(
              records('categories'),
              (docs) => Wrap(
                children: [
                  for (final d in docs)
                    InputChip(
                      label: Text(d.id),
                      onDeleted: () => run(d.reference.delete),
                    ),
                ],
              ),
            ),
            button('Add category', () async {
              final category = await ask('New category', 'Service name');
              if (category != null && !category.contains('/'))
                await records('categories').doc(category).set({});
            }),
          ]),
          panel([
            heading('Open reports'),
            list(
              records('reports').where('resolved', isEqualTo: false),
              (docs) => Column(
                children: [
                  for (final d in docs)
                    ListTile(
                      title: Text(d['issue']),
                      subtitle: Text(d['owner']),
                      trailing: TextButton(
                        onPressed: () =>
                            run(() => d.reference.update({'resolved': true})),
                        child: const Text('Resolve'),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ],
      );
  @override
  Widget build(BuildContext context) {
    if (widget.uid == null) return login(false);
    return watch(records('users').doc(uid).snapshots(), (doc) {
      if (!doc.exists) return login(true);
      if (!doc['enabled']) return const Text('Account suspended');
      final provider = doc['role'] == 'Provider';
      return watch(records('admins').doc(uid).snapshots(), (access) {
        final tabs = [
          if (!provider) 'Find help',
          provider ? 'Incoming jobs' : 'Requests',
          'Profile',
          if (access.exists) 'Admin',
        ];
        final selected = provider && page > 0 ? page - 1 : page;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            dashboardBanner(
                'Hi, ${doc['name']}',
                provider ? 'Provider dashboard' : 'Customer dashboard',
                provider
                    ? watch(records('service_providers').doc(uid).snapshots(),
                        (profileDoc) {
                        final info = profileDoc.data();
                        final ready = info?['verified'] == true;
                        return Text(
                            info == null
                                ? 'Set up your business in Profile'
                                : !ready
                                    ? 'Waiting for verification'
                                    : info['available']
                                        ? 'Online · Accepting requests'
                                        : 'Offline · Turn on availability in Profile',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 15));
                      })
                    : const Text('Find roadside help near you',
                        style: TextStyle(color: Colors.white, fontSize: 15)),
                provider),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              children: [
                for (int i = 0; i < tabs.length; i++)
                  ChoiceChip(
                    avatar: Icon(
                        switch (tabs[i]) {
                          'Find help' => Icons.near_me_outlined,
                          'Requests' ||
                          'Incoming jobs' =>
                            Icons.receipt_long_outlined,
                          'Profile' => Icons.person_outline,
                          _ => Icons.admin_panel_settings_outlined,
                        },
                        size: 19),
                    label: Text(tabs[i]),
                    selected: selected == i,
                    selectedColor: const Color(0xffcfeae6),
                    backgroundColor: Colors.white,
                    showCheckmark: false,
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    onSelected: (_) => setState(() {
                      page = provider ? i + 1 : i;
                      point = null;
                      name.clear();
                      phone.clear();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TweenAnimationBuilder<double>(
              key: ValueKey(page),
              duration: motion(context, 320),
              tween: Tween(begin: 0, end: 1),
              curve: Curves.easeOutCubic,
              builder: (_, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                      offset: Offset(0, 14 * (1 - t)), child: child)),
              child: page == 2
                  ? profile(provider, doc.data()!)
                  : page == 3 && access.exists
                      ? admin()
                      : page == 1 || provider
                          ? jobs(provider)
                          : search(),
            ),
          ],
        );
      });
    });
  }

  @override
  void dispose() {
    slideTimer?.cancel();
    for (final c in [email, password, name, vehicle, phone, issue]) {
      c.dispose();
    }
    super.dispose();
  }
}

class Demo extends StatefulWidget {
  final int initialService;
  final bool signedIn;
  const Demo({super.key, this.initialService = 0, this.signedIn = false});
  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  late int service = widget.initialService;
  int stage = 0, rating = 0;
  bool providerView = false;
  static const providers = [
    [
      'City Tow',
      'Colombo Recovery',
      'Lanka Tow',
      'Metro Towing',
      'Rapid Recovery'
    ],
    [
      'Roadside Garage',
      'Mobile Auto Care',
      'City Mechanics',
      'Metro Motors',
      'Auto Rescue'
    ],
    [
      'Quick Tyres',
      'Roadside Tyres',
      'Tyre Rescue',
      'City Tyres',
      'Metro Wheels'
    ],
    [
      'Battery Assist',
      'City Batteries',
      'Jump Start Lanka',
      'Power Assist',
      'Battery Rescue'
    ]
  ];
  static const prices = [4500, 2800, 1500, 2100];
  static const distances = [2.4, 3.7, 5.1, 6.2, 7.4];
  static const steps = [
    'Request assistance',
    'Accept and quote',
    'Approve quote',
    'Start journey',
    'Complete service'
  ];
  static const statuses = [
    'Available',
    'Request sent',
    'Accepted · Quote received',
    'Approved',
    'On the way',
    'Completed'
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            backgroundColor: ink,
            foregroundColor: Colors.white,
            title: const Text('TowFinder  •  Demo')),
        body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      dashboardBanner(
                          providerView ? 'Incoming jobs' : 'Find roadside help',
                          providerView
                              ? 'Provider dashboard'
                              : 'Customer dashboard',
                          const Text('Test providers · Colombo, Sri Lanka',
                              style: TextStyle(color: Colors.white)),
                          providerView),
                      const SizedBox(height: 14),
                      const Text(
                          'Simulated requests and GPS. No real service will be dispatched.'),
                      const SizedBox(height: 12),
                      Wrap(spacing: 10, children: [
                        for (final isProvider in [false, true])
                          ChoiceChip(
                            label: Text(isProvider
                                ? 'Provider dashboard'
                                : 'Customer dashboard'),
                            selected: providerView == isProvider,
                            onSelected: (_) =>
                                setState(() => providerView = isProvider),
                          ),
                      ]),
                      const SizedBox(height: 18),
                      if (stage == 0 && !providerView) ...[
                        heading('What do you need?'),
                        serviceGrid(
                            defaults,
                            defaults[service],
                            (value) => setState(
                                () => service = defaults.indexOf(value))),
                        const SizedBox(height: 24),
                        heading('Closest available provider'),
                      ],
                      if (providerView && stage == 0)
                        panel([
                          heading('Incoming jobs'),
                          const Text(
                              'Waiting for a request. Switch to Customer dashboard to send one.')
                        ])
                      else
                        panel([
                          requestHeader(providers[service].first,
                              defaults[service], statuses[stage]),
                          const SizedBox(height: 12),
                          Text(
                              '${defaults[service]}  •  2.4 km away  •  ★ 4.8'),
                          if (stage > 0) ...[
                            if (stage >= 2 && stage < 5)
                              DemoJourney(
                                  travelling: stage == 4,
                                  provider: providerView),
                            const SizedBox(height: 12),
                            if (stage >= 2)
                              Text('Quotation · LKR ${prices[service]}'),
                            const SizedBox(height: 12),
                            requestProgress(context, stage),
                          ],
                          const SizedBox(height: 22),
                          if (stage < 5 &&
                              providerView ==
                                  [false, true, false, true, true][stage])
                            FilledButton(
                                onPressed: () => setState(() {
                                      stage++;
                                      if (widget.signedIn)
                                        providerView = [
                                          false,
                                          true,
                                          false,
                                          true,
                                          true,
                                          false
                                        ][stage];
                                    }),
                                child: Text(steps[stage]))
                          else if (stage < 5)
                            Text(providerView
                                ? 'Waiting for customer approval'
                                : 'Waiting for provider. Switch to Provider dashboard to continue.')
                          else if (providerView)
                            Text(rating == 0
                                ? 'Waiting for customer review'
                                : 'Customer review · $rating / 5 stars')
                          else if (rating == 0) ...[
                            const Text('Rate your service'),
                            Wrap(children: [
                              for (int i = 1; i <= 5; i++)
                                IconButton(
                                    tooltip: '$i stars',
                                    icon: const Icon(Icons.star_rounded,
                                        color: orange, size: 31),
                                    onPressed: () => setState(() => rating = i))
                            ]),
                          ] else
                            Text('Your review · $rating / 5 stars'),
                        ]),
                      if (stage == 0 && !providerView) ...[
                        heading('Other nearby providers'),
                        for (int i = 1; i < providers[service].length; i++)
                          panel([
                            ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                    backgroundColor: const Color(0xffe2f3f0),
                                    child: Icon(serviceIcon(defaults[service]),
                                        color: teal)),
                                title: Text(providers[service][i]),
                                subtitle: Text(
                                    '${defaults[service]} · ${distances[i]} km away'),
                                trailing: const Text('Available',
                                    style: TextStyle(color: teal))),
                          ]),
                      ],
                      if (stage > 0)
                        TextButton(
                            onPressed: () => setState(() {
                                  stage = 0;
                                  rating = 0;
                                  providerView = false;
                                }),
                            child: const Text('Start another demo')),
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(widget.signedIn
                              ? 'Back to dashboard'
                              : 'Back to sign in')),
                    ],
                  )),
            )),
      );
}
