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
const orange = Color(0xffffae49);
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
        scaffoldBackgroundColor: const Color(0xfff3f6f5),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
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
  final h =
      math.pow(math.sin((a.latitude - b.latitude) * rad / 2), 2) +
      math.cos(a.latitude * rad) *
          math.cos(b.latitude * rad) *
          math.pow(math.sin((a.longitude - b.longitude) * rad / 2), 2);
  return 12742 * math.asin(math.sqrt(h.clamp(0, 1)));
}

Widget panel(List<Widget> children) => Container(
  width: double.infinity,
  margin: const EdgeInsets.only(bottom: 16),
  padding: const EdgeInsets.all(22),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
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
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: TextField(
    controller: controller,
    obscureText: secret,
    maxLength: secret ? null : 200,
    decoration: InputDecoration(labelText: label, counterText: ''),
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
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -0.7),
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
          constraints: const BoxConstraints(maxWidth: 1000),
          child: project.isEmpty
              ? const Text('Firebase configuration required. See README.md.')
              : StreamBuilder<User?>(
                  stream: auth.authStateChanges(),
                  builder: (_, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting)
                      return const LinearProgressIndicator();
                    final user = snapshot.data;
                    return Workspace(key: ValueKey(user?.uid), uid: user?.uid);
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
      ],
      button(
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
                )).user!.uid;
          await records('users')
              .doc(id)
              .set({'name': name.text.trim(), 'role': role, 'enabled': true});
        },
      ),
      if (!setup)
        TextButton(
          onPressed: () => setState(() => signup = !signup),
          child: Text(
            signup ? 'Already registered? Sign in' : 'Create an account',
          ),
        ),
    ]);
    return Wrap(
      spacing: 30,
      runSpacing: 20,
      children: [
        Container(
          width: 500,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: ink,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.route, size: 54, color: orange),
              SizedBox(height: 30),
              Text(
                'Stranded on the road?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 15),
              Text(
                'Find nearby roadside assistance, review a quote and follow your request.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 18,
                  height: 1.6,
                ),
              ),
              SizedBox(height: 30),
              Text(
                'Towing   •   Repairs   •   Tyres   •   Batteries',
                style: TextStyle(color: orange),
              ),
            ],
          ),
        ),
        SizedBox(width: 430, child: form),
      ],
    );
  }

  Widget gps() => Wrap(
    spacing: 12,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      OutlinedButton.icon(
        icon: const Icon(Icons.my_location),
        label: const Text('Use my GPS location'),
        onPressed: () => web.window.navigator.geolocation.getCurrentPosition(
          ((web.GeolocationPosition p) {
            if (mounted)
              setState(
                () => point = GeoPoint(p.coords.latitude, p.coords.longitude),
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
    final choices = docs.isEmpty ? defaults : docs.map((d) => d.id).toList();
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
                      final saved = await records('vehicles').doc(uid).get();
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
              Text('${data['name']} • ${data['service']} • ${data['phone']}'),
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
          (a, b) => ((b['created'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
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
                      : (v) => run(() => d.reference.update({'enabled': v})),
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
