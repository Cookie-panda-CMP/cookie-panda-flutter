import 'package:cookie_panda/cookie_panda.dart';
import 'package:flutter/material.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cookie Panda example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6366F1)),
        useMaterial3: true,
      ),
      // The three lines that matter:
      home: CookiePandaScope(
        token: 'cp_test_token_local',
        apiBaseUrl: 'http://edge-go.cookie-panda.orb.local',
        child: const _Home(),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cookie Panda example')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This screen would be your app. The banner will overlay it on '
            'first launch (or after wiping app data). Pick Accept or Reject '
            'and the consent flows into your Cookie Panda dashboard.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
