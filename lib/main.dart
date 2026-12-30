import 'dart:math' as math;
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:web/web.dart' as web;

typedef Data = Map<String, dynamic>;
typedef Doc = DocumentSnapshot<Data>;
const ink = Color(0xff102e3c);
const teal = Color(0xff007968);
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
      options: const FirebaseOptions(
        apiKey: String.fromEnvironment('API_KEY'),
        appId: String.fromEnvironment('APP_ID'),
        messagingSenderId: String.fromEnvironment('SENDER_ID'),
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
        scaffoldBackgroundColor: const Color(0xfff4f8f7),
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

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          toolbarHeight: 74,
          title: const Row(
            children: [
              Icon(Icons.local_shipping_rounded, color: orange, size: 32),
              SizedBox(width: 12),
              Text(
                'TowFinder',
                style:
                    TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.7),
              ),
            ],
          ),
          actions: [
            if (project.isNotEmpty)
              StreamBuilder<User?>(
                stream: auth.authStateChanges(),
                builder: (_, snapshot) => snapshot.data == null
                    ? const SizedBox()
                    : TextButton(
                        onPressed: auth.signOut,
                        child: const Text(
                          'Sign out',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
              ),
            const SizedBox(width: 12),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: project.isEmpty
                  ? const Text(
                      'Firebase configuration required. See README.md.')
                  : StreamBuilder<User?>(
                      stream: auth.authStateChanges(),
                      builder: (_, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting)
                          return const LinearProgressIndicator();
                        final user = snapshot.data;
                        return Workspace(
                            key: ValueKey(user?.uid), uid: user?.uid);
                      },
                    ),
            ),
          ),
        ),
      );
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

  Widget welcome(bool compact) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 1600);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 55),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('ROADSIDE ASSISTANCE',
            style: TextStyle(
                color: teal,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 2)),
        const SizedBox(height: 16),
        Text('Get back\non the road.',
            style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w900,
                fontSize: compact ? 39 : 57,
                height: 1.04,
                letterSpacing: -1.8)),
        const SizedBox(height: 18),
        const Text(
            'Find a nearby tow truck, mechanic or tyre technician. Share your location and approve the price before they set off.',
            style:
                TextStyle(fontSize: 17, color: Color(0xff465d65), height: 1.5)),
        const SizedBox(height: 24),
        SizedBox(
            height: 54,
            child: Stack(alignment: Alignment.center, children: [
              const Divider(thickness: 2, color: Color(0xffc9d9d5)),
              const Align(
                  alignment: Alignment.centerRight,
                  child:
                      Icon(Icons.location_on_rounded, color: teal, size: 36)),
              Padding(
                  padding: const EdgeInsets.only(right: 40),
                  child: TweenAnimationBuilder<double>(
                    duration: duration,
                    tween: Tween(begin: -1, end: 1),
                    curve: Curves.easeInOutCubic,
                    builder: (_, x, child) =>
                        Align(alignment: Alignment(x, 0), child: child),
                    child: Container(
                        padding: const EdgeInsets.all(9),
                        decoration: const BoxDecoration(
                            color: orange, shape: BoxShape.circle),
                        child: const Icon(Icons.local_shipping_rounded,
                            color: ink, size: 29)),
                  )),
            ])),
        const SizedBox(height: 24),
        SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Get started',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              onPressed: () => setState(() {
                started = true;
                signup = true;
              }),
            )),
        Center(
            child: TextButton(
                onPressed: () => setState(() {
                      started = true;
                      signup = false;
                    }),
                child: const Text('Already have an account? Sign in'))),
      ]),
    );
  }

  Widget login(bool setup) {
    final form = panel([
      heading(
        setup
            ? 'Complete your profile'
            : signup
                ? 'Create account'
                : 'Welcome back',
      ),
      if (signup || setup) ...[
        field(name, 'Full name'),
        DropdownButton<String>(
          value: role,
          items: [
            'Customer',
            'Provider',
          ].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
          onChanged: (r) => setState(() => role = r!),
        ),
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
    ]);
    return LayoutBuilder(builder: (context, constraints) {
      final compact = constraints.maxWidth < 800;
      final hero = ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: compact ? 195 : 595,
          child: Stack(fit: StackFit.expand, children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 1.13, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 2200),
              curve: Curves.easeOutCubic,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Image.asset('assets/road.png',
                  fit: BoxFit.cover, alignment: const Alignment(0, 0.35)),
            ),
            const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xd00a2334),
                Color(0x140a2334),
                Color(0x200a2334),
                Color(0xf5092232)
              ],
              stops: [0, .43, .65, 1],
            ))),
            Padding(
                padding: EdgeInsets.all(compact ? 20 : 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!compact)
                      Text('Roadside help,\nwherever you are.',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: compact ? 26 : 43,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                              height: 1.08)),
                    const Spacer(),
                    const Row(children: [
                      Icon(Icons.location_on_rounded, color: orange, size: 22),
                      SizedBox(width: 6),
                      Text('Sri Lanka',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ]),
                  ],
                )),
          ]),
        ),
      );
      final account = !started && !setup
          ? welcome(compact)
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: form),
              const SizedBox(height: 6),
              const Text('Explore services',
                  style: TextStyle(
                      color: ink, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final type in defaults)
                  ChoiceChip(
                    label: Text(type),
                    selected: service == type,
                    onSelected: (_) => setState(() => service = type),
                  ),
              ]),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: Text(
                    switch (service) {
                      'Towing' => 'Arrange a tow to your preferred garage.',
                      'Mobile mechanic' =>
                        'Get help diagnosing a breakdown at your vehicle.',
                      'Tyre repair' =>
                        'Find a technician to repair or replace a flat tyre.',
                      _ => 'Request a jump-start or battery check.',
                    },
                    key: ValueKey(service),
                    style: const TextStyle(color: ink, height: 1.5),
                  )),
            ]);
      final section = AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 360),
        child: KeyedSubtree(key: ValueKey(started || setup), child: account),
      );
      final content = compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [hero, const SizedBox(height: 16), section])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 6, child: hero),
              const SizedBox(width: 32),
              Expanded(flex: 5, child: section),
            ]);
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        child: content,
        builder: (_, value, child) => Opacity(
            opacity: value,
            child: Transform.translate(
                offset: Offset(0, (1 - value) * 18), child: child)),
      );
    });
  }

  Widget gps() => Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.my_location),
            label: const Text('Use my GPS location'),
            onPressed: () =>
                web.window.navigator.geolocation.getCurrentPosition(
              ((web.GeolocationPosition p) {
                if (mounted)
                  setState(
                    () =>
                        point = GeoPoint(p.coords.latitude, p.coords.longitude),
                  );
              }).toJS,
              ((web.GeolocationPositionError e) => message(
                    'Enable location access and try again.',
                  )).toJS,
            ),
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
        return Wrap(
          spacing: 8,
          children: [
            for (final type in choices)
              ChoiceChip(
                label: Text(type),
                selected: service == type,
                onSelected: (_) => setState(() => service = type),
              ),
          ],
        );
      });
  Widget search() => Column(
        children: [
          panel([
            heading('Find roadside assistance'),
            categories(),
            const SizedBox(height: 16),
            gps(),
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
                    for (final p in nearby)
                      panel([
                        heading(p['name']),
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
        heading('Profile'),
        Text(user['name']),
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
                    value: data['available'],
                    onChanged: (value) =>
                        run(() => doc.reference.update({'available': value})),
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
              heading('Requests and history'),
              if (jobs.isEmpty) const Text('No requests yet.'),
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
      heading('${data['service']} • $status'),
      Text('${data['vehicle']}  ·  ${data['issue']}'),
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
          if (provider &&
              ['Accepted', 'Approved', 'On the way'].contains(status))
            watch(
              job.reference.collection('private').doc('location').snapshots(),
              (location) {
                final GeoPoint target = location['point'];
                return OutlinedButton.icon(
                  icon: const Icon(Icons.directions),
                  label: const Text('Navigate in Google Maps'),
                  onPressed: () => web.window.open(
                    'https://www.google.com/maps/dir/?api=1&destination=${target.latitude},${target.longitude}',
                    '_blank',
                    'noopener',
                  ),
                );
              },
            ),
        ],
      ),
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
          provider ? 'Dashboard' : 'Find help',
          'Requests',
          'Profile',
          if (access.exists) 'Admin',
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              children: [
                for (int i = 0; i < tabs.length; i++)
                  ChoiceChip(
                    label: Text(tabs[i]),
                    selected: page == i,
                    onSelected: (_) => setState(() {
                      page = i;
                      point = null;
                      name.clear();
                      phone.clear();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            if (page == 2)
              profile(provider, doc.data()!)
            else if (page == 3 && access.exists)
              admin()
            else if (page == 1 || provider)
              jobs(provider)
            else
              search(),
          ],
        );
      });
    });
  }

  @override
  void dispose() {
    for (final c in [email, password, name, vehicle, phone, issue]) {
      c.dispose();
    }
    super.dispose();
  }
}

class Demo extends StatefulWidget {
  const Demo({super.key});
  @override
  State<Demo> createState() => _DemoState();
}

class _DemoState extends State<Demo> {
  int service = 0, stage = 0, rating = 0;
  static const providers = [
    'City Tow',
    'Roadside Garage',
    'Quick Tyres',
    'Battery Assist'
  ];
  static const prices = [4500, 2800, 1500, 2100];
  static const steps = [
    'Request assistance',
    'Approve quote',
    'Start journey',
    'Complete service'
  ];
  static const statuses = [
    'Available',
    'Quote received',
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
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      heading('Roadside assistance'),
                      const Text('Sample data · Colombo, Sri Lanka'),
                      const SizedBox(height: 18),
                      if (stage == 0)
                        Wrap(spacing: 8, children: [
                          for (int i = 0; i < defaults.length; i++)
                            ChoiceChip(
                                label: Text(defaults[i]),
                                selected: service == i,
                                onSelected: (_) => setState(() => service = i)),
                        ]),
                      const SizedBox(height: 18),
                      panel([
                        Row(children: [
                          const Icon(Icons.local_shipping_rounded,
                              color: teal, size: 34),
                          const SizedBox(width: 12),
                          Expanded(child: heading(providers[service])),
                        ]),
                        Text('${defaults[service]}  •  2.4 km away  •  ★ 4.8'),
                        const SizedBox(height: 20),
                        AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: Text(statuses[stage],
                                key: ValueKey(stage),
                                style: const TextStyle(
                                    color: teal,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700))),
                        if (stage > 0) ...[
                          const SizedBox(height: 12),
                          Text('Quotation · LKR ${prices[service]}'),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                              value: stage / 4,
                              color: teal,
                              backgroundColor: const Color(0xffe1eeeb)),
                        ],
                        const SizedBox(height: 22),
                        if (stage < 4)
                          FilledButton(
                              onPressed: () => setState(() => stage++),
                              child: Text(steps[stage]))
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
                      if (stage > 0)
                        TextButton(
                            onPressed: () => setState(() {
                                  stage = 0;
                                  rating = 0;
                                }),
                            child: const Text('Start another demo')),
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Back to sign in')),
                    ],
                  )),
            )),
      );
}
