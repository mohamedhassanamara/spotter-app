import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/spotter_import_service.dart';

/// The picked export's text, or null when the picker was closed. Tests replace it: the system picker can't be driven.
final spotterFileSourceProvider = Provider<Future<String?> Function()>((ref) => () async {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (files.isEmpty) return null;
      return utf8.decode(await files.first.readAsBytes(), allowMalformed: true);
    });

/// Brings the file from another Spotter in: choose it, see what is in it, confirm. Nothing is written before that.
class SpotterImportScreen extends ConsumerStatefulWidget {
  const SpotterImportScreen({super.key});

  @override
  ConsumerState<SpotterImportScreen> createState() => _SpotterImportScreenState();
}

class _SpotterImportScreenState extends ConsumerState<SpotterImportScreen> {
  Map<String, dynamic>? _doc;
  SpotterImportPreview? _preview;
  SpotterImportResult? _result;
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } on SpotterImportException catch (e) {
      _error = e.message;
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      _error = "That didn't work, and nothing was changed. The details are in Settings → Error log.";
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() => _run(() async {
        final text = await ref.read(spotterFileSourceProvider)();
        if (text == null) return;
        final doc = SpotterImportService.parse(text);
        _preview = await ref.read(spotterImportProvider).preview(doc);
        _doc = doc;
      });

  Future<void> _import() => _run(() async {
        _result = await ref.read(spotterImportProvider).import(_doc!, now: ref.read(clockProvider)());
        Haptics.success();
      });

  Future<void> _done() async {
    if (ref.read(currentSettingsProvider).onboarded) return context.pop();
    await ref.read(settingsControllerProvider).setOnboarded(true);
    if (mounted) context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = _preview, r = _result;
    final (String title, String text, List<(String, String)> facts, String action, VoidCallback? onTap) = switch ((r, p)) {
      (final r?, _) => (
          "It's all here.",
          r.everything ? 'Your training, your rank and your things came along.' : 'Your training was added to what was here.',
          [('Workouts', '${r.workouts}'), ('Sets', '${r.sets}'), ('Routines', '${r.routines}')],
          'Done',
          _done,
        ),
      (_, final p?) => (
          p.fresh == 0 && p.routines == 0 ? 'Nothing new in it.' : 'This is what I found.',
          [
            if (p.from != null && p.to != null) '${DateFormat.yMMMd().format(p.from!)} to ${DateFormat.yMMMd().format(p.to!)}.',
            if (p.known > 0) '${p.known} workouts are here already; I skip those.',
            'I make a backup before I start.',
          ].join(' '),
          [('Workouts', '${p.fresh}'), ('Sets', '${p.sets}'), ('Routines', '${p.routines}'), ('Weigh-ins', '${p.bodyweights}')],
          'Bring it in',
          p.fresh == 0 && p.routines == 0 ? null : _import,
        ),
      _ => (
          'Bring your training with you',
          'In the other Spotter: Settings, Export my data. Save the file, then choose it here.',
          const <(String, String)>[],
          'Choose the file',
          _pick,
        ),
    };
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
              Swap(
                id: r != null ? 2 : (p != null ? 1 : 0),
                duration: Motion.medium,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title, style: AppType.displayXL.copyWith(fontSize: 48, height: 0.98, color: t.text)),
                  const SizedBox(height: 12),
                  Text(text, style: AppType.body.copyWith(fontSize: 18, height: 1.35, color: t.textSecondary)),
                  const SizedBox(height: 28),
                  for (final (label, value) in facts)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
                      child: Row(children: [
                        Expanded(child: Text(label, style: AppType.title.copyWith(color: t.text))),
                        Text(value, style: AppType.number.copyWith(color: t.text)),
                      ]),
                    ),
                ]),
              ),
              Reveal(child: _error == null ? null : Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, key: const ValueKey('import-error'), style: AppType.body.copyWith(color: t.danger)))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              BigButton(key: const ValueKey('import-action'), label: action, busy: _busy, onPressed: onTap),
              if (p != null && r == null) SizedBox(height: 48, child: TextButton(onPressed: _busy ? null : _pick, child: const Text('Choose another file'))),
            ]),
          ),
        ]),
      ),
    );
  }
}
