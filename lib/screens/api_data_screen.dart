import 'dart:convert';

import 'package:flutter/material.dart';

import '../api/business_api.dart';

class ApiDataScreen extends StatefulWidget {
  const ApiDataScreen({
    super.key,
    required this.title,
    required this.api,
    required this.load,
  });
  final String title;
  final BusinessApi api;
  final Future<dynamic> Function(BusinessApi api) load;

  @override
  State<ApiDataScreen> createState() => _ApiDataScreenState();
}

class _ApiDataScreenState extends State<ApiDataScreen> {
  late Future<dynamic> _result;

  @override
  void initState() {
    super.initState();
    _result = widget.load(widget.api);
  }

  void _reload() => setState(() => _result = widget.load(widget.api));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0F172A),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 56, 22, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Data terbaru dari WashTrace API',
              style: TextStyle(color: Color(0xFFB4C0D2), fontSize: 13),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: FutureBuilder<dynamic>(
                future: _result,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _Message(
                      text: snapshot.error.toString(),
                      onRetry: _reload,
                    );
                  }
                  final value = const JsonEncoder.withIndent('  ')
                      .convert(snapshot.data);
                  return RefreshIndicator(
                    onRefresh: () async => _reload(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SelectableText(
                            value,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontFamily: 'monospace',
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.onRetry});
  final String text;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}
